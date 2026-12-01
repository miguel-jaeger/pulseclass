---
description: Guía operativa reutilizable para desplegar, migrar y diagnosticar InsForge self-hosted (Railway/Docker) y para mover un frontend (Vercel) a un backend nuevo sin romper auth, edge functions, OAuth ni PostgREST
mode: all
---

# Agente de despliegue y diagnóstico de InsForge self-hosted

Esta guía es el complemento operativo de `migracion-insforge.md`. Aquella cubre **respaldar y
reconstruir** un proyecto InsForge; esta cubre **ponerlo a funcionar** en un InsForge
self-hosted (Railway o Docker) y **migrar el frontend** sin repetir los errores ya vistos.

Es reutilizable para cualquier proyecto. Cuando algo dependa del proyecto concreto, se indica
con placeholders (`<NUEVA_URL>`, `<ANON_KEY>`, `<IK_KEY>`, `<SLUG>`, `<PROYECTO>`).

---

## 1. Cuándo usar esta guía

- Vas a desplegar InsForge OSS en Railway, Docker Compose o un VPS.
- Migras un proyecto de InsForge Cloud a self-hosted.
- El frontend ya apunta al backend nuevo pero falla login, datos, OAuth o edge functions.
- Necesitas diagnosticar un `401`, `403`, `500`, `502`, CORS o "provider not configured".

Regla de oro: **no cambies nada en producción sin un plan de rollback**. Mantén el proyecto
Cloud viejo accesible hasta validar el nuevo de punta a punta.

---

## 2. Diferencias clave: Cloud vs self-hosted

| Tema | InsForge Cloud | InsForge self-hosted |
|---|---|---|
| OAuth (Google/GitHub) | Credencial compartida (`auth.oauth_configs.use_shared_key = true`) | **No existe**. Requiere Client ID/Secret propios |
| Edge functions | Deno Subhosting, ESM/TypeScript directamente | Runtime Deno que ejecuta el código con `new Function` → **CommonJS** (`module.exports`) |
| Admin del dashboard | Cuenta de InsForge Cloud | `ADMIN_EMAIL` / `ADMIN_PASSWORD` del contenedor (no son usuarios de la app) |
| PostgREST | Gestionado | Contenedor aparte con `PGRST_JWT_SECRET` propio |
| Secretos | Gestionados | `system.secrets` cifrados con `ENCRYPTION_KEY` |
| Schedules | Gestionados | `pg_cron` + schedules del backend |
| Storage | Gestionado | Volumen local o S3; puede faltar `storage.bucket_is_public` |
| SMTP | Gestionado | Variables `SMTP_*`; ojo con puertos bloqueados/IPv6 |

Consecuencia práctica: **una instancia self-hosted = un proyecto**. Para varios sitios
independientes hacen falta varias instancias (cada una con su Postgres, auth, storage,
funciones y secretos). No está pensada para multi-tenant por esquemas.

---

## 3. Checklist de migración Cloud → self-hosted

1. **Enlazar** el CLI a la instancia nueva (`insforge link --api-base-url ... --api-key ik_...`).
2. **Restaurar** esquema + datos de `public` y `auth` (ver §4).
3. **Restaurar** roles, grants, RLS, políticas, triggers y funciones.
4. **Copiar secretos** de aplicación (SMTP, Turnstile, etc.) **sin** tocar los reservados de la
   instancia (`API_KEY`, `ANON_KEY`, `JWT_*`, `INSFORGE_BASE_URL`).
5. **Alinear PostgREST** con `JWT_SECRET` (ver §5). Es el fallo más frecuente.
6. **Desplegar edge functions** en CommonJS (ver §6).
7. **Recrear schedules** de edge functions (si el proyecto usa tareas programadas).
8. **Configurar auth**: redirect URLs, SMTP, política de contraseñas.
9. **Configurar OAuth propio** (ver §8).
10. **Cambiar el frontend** (URL, anon key, CSP) y verificar el bundle (ver §7).
11. **Verificar** con el checklist de §12 antes de cortar el tráfico.
12. **Rollback listo**: el backend viejo sigue vivo; el CSP permite ambos hosts durante la transición.

---

## 4. Restauración de la base de datos

### 4.1 Lo que `db import` no hace bien

- Rechaza el esquema `auth` (`FORBIDDEN`).
- Falla con dumps completos por orden de dependencias (`INVALID_INPUT`).
- `db export` **omite primary keys** y parte triggers multi-evento en nombres duplicados.

Solución que funcionó: usar el endpoint SQL crudo
`POST /api/database/advance/rawsql` con `Authorization: Bearer <IK_KEY>` y ejecutar por fases.

### 4.2 Orden de restauración

```
1. tablas
2. funciones
3. índices
4. datos (COPY/INSERT)
5. primary keys / unique / check
6. foreign keys
7. RLS (ENABLE ROW LEVEL SECURITY)
8. políticas
9. triggers
```

El endpoint crudo **no es transaccional**: un error a mitad deja el esquema a medias. Ejecuta
por bloques pequeños y verifica conteos después de cada fase.

### 4.3 Auth (`auth.users`)

`db import` no acepta `auth`. Opciones:

- Extraer los bloques `COPY auth.users ...` / `auth.user_providers ...` del snapshot cloud y
  ejecutarlos por el endpoint crudo.
- O un `pg_dump --data-only --table=auth.users` contra el origen.

Verifica: número de usuarios, cuántos tienen `password` (bcrypt) y cuántos `user_providers`.

### 4.4 Verificación de la restauración

- Compara **conteos por tabla** contra el manifiesto del backup.
- Compara **grants**:

```sql
select c.relname,
       has_table_privilege('anon', c.oid, 'SELECT')          as anon_s,
       has_table_privilege('authenticated', c.oid, 'SELECT') as auth_s,
       has_table_privilege('project_admin', c.oid, 'SELECT') as admin_s
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by 1;
```

- Compara **políticas**:

```sql
select schemaname, tablename, policyname, roles::text, cmd, qual, with_check
from pg_policies
order by 1, 2, 3;
```

Diferencias típicas: faltan políticas de `storage.objects` porque la instancia nueva no tiene
`storage.bucket_is_public`. Si la app no usa storage de InsForge, no bloquea; si lo usa, hay que
restaurar también esa función y las 4 políticas `storage_objects_owner_*`.

---

## 5. PostgREST y `JWT_SECRET` (el fallo más común)

### 5.1 Síntoma

Cualquier consulta a `/api/database/records/*` responde:

```json
{"code":"PGRST301","details":null,"hint":null,"message":"JWSError JWSInvalidSignature"}
```

o un `401` genérico. Login y `/api/health` pueden funcionar; solo falla el acceso a datos.

### 5.2 Causa

- El backend firma los tokens que reenvía a PostgREST con **su** `JWT_SECRET` (env).
- PostgREST valida con **`PGRST_JWT_SECRET`** (env distinto).
- Si no coinciden → `JWSInvalidSignature`.
- PostgREST **exige ≥ 32 caracteres** para el secreto. Un valor corto (p. ej. `secret(32)`, que
  son 10 caracteres) se **ignora** y sigue con el anterior.

### 5.3 Diagnóstico rápido

1. Firma un HS256 con el `JWT_SECRET` del backend:

```js
// mint.mjs
import crypto from 'node:crypto'
const enc = (o) => Buffer.from(JSON.stringify(o)).toString('base64url')
const secret = process.argv[2]
const h = enc({ alg: 'HS256', typ: 'JWT' })
const b = enc({ role: 'anon', sub: '00000000-0000-0000-0000-000000000000', exp: Math.floor(Date.now()/1000)+600 })
const s = crypto.createHmac('sha256', secret).update(`${h}.${b}`).digest('base64url')
console.log(`${h}.${b}.${s}`)
```

2. Llama a `/api/database/records/profiles?select=id&limit=1` con ese token:
   - `AUTH_UNAUTHORIZED / Invalid token` → el backend no usa ese secreto (no ha redesplegado).
   - `PGRST301` → el backend lo acepta; PostgREST no (desajuste).
   - `200` → todo alineado.

3. Prueba la ruta pública con la anon key: si responde `200`, el circuito completo funciona.

### 5.4 Solución recomendada (Railway)

1. `insforge` → Variables → `JWT_SECRET` = secreto aleatorio de **64 caracteres**.
2. Revisa `ENCRYPTION_KEY`:
   - Si tiene valor propio, **no lo cambies**.
   - Si está vacío, equivale al `JWT_SECRET` viejo. Antes de rotar, fíjalo explícitamente al
     valor anterior; si no, los secretos cifrados dejan de descifrarse.
3. `postgrest` → `PGRST_JWT_SECRET` debe ser `${{insforge.JWT_SECRET}}`.
4. Redeploy de `insforge` y `postgrest`.
5. Verifica con §5.3.

> Cambiar `JWT_SECRET` invalida **sesiones** (refresh tokens), no contraseñas. Todos deben
> volver a iniciar sesión.

### 5.5 Solución sin acceso a Railway (configuración en base de datos)

PostgREST 12 permite `pgrst.jwt_secret` en base de datos y recarga en caliente. El guard del
endpoint crudo bloquea `ALTER ROLE`, así que se usa un bloque `DO` (solo con autorización de
DBA). **El secreto debe tener ≥ 32 caracteres** o PostgREST lo ignora.

```sql
DO $do$ BEGIN SET LOCAL ROLE postgres; EXECUTE 'ALTER ROLE postgres SET pgrst.jwt_secret = ''<SECRETO_32_O_MAS>'''; END $do$;
NOTIFY pgrst, 'reload config';
```

Verificar:

```sql
select r.rolname, s.setconfig
from pg_db_role_setting s
join pg_roles r on r.oid = s.setrole
where r.rolname = 'postgres';
```

Quitar el override (para volver al env):

```sql
DO $do$ BEGIN SET LOCAL ROLE postgres; EXECUTE 'ALTER ROLE postgres RESET pgrst.jwt_secret'; END $do$;
NOTIFY pgrst, 'reload config';
```

Notas:
- `SET LOCAL ROLE postgres` funciona porque `session_user` es `postgres`; el `current_user` de
  las consultas suele ser `project_admin`.
- Deja siempre el valor real, nunca uno de prueba (`AAAA...`), o el siguiente redeploy de
  PostgREST quedará pisado por el override.
- Requiere `PGRST_DB_CHANNEL_ENABLED=true` (la plantilla de Railway lo trae).

### 5.6 Probar PostgREST sin pasar por el gateway

Si necesitas saber qué secreto acepta PostgREST, despliega una función temporal que haga
`fetch('http://postgrest:3000/profiles?select=id&limit=1', { headers: { Authorization: 'Bearer <token>' } })`
y bórrala al terminar. El worker tiene red habilitada y alcanza `http://postgrest:3000` y
`http://postgrest.railway.internal:3000`.

---

## 6. Edge functions en self-hosted: CommonJS obligatorio

### 6.1 Síntoma

```
{"error":"Cannot use import statement outside a module"}
{"error":"Unexpected token 'export'"}
{"error":"Unexpected token ':'"}
```

El runtime self-hosted carga el código con `new Function(...)`, no como módulo ESM. El código
debe ser **CommonJS** y terminar en `module.exports = fn`.

### 6.2 Particularidades del worker

- Inyecta `createClient` (SDK) como parámetro libre.
- `Deno.env.get(k)` solo ve la tabla `system.secrets` (no el env real del contenedor).
- `Deno.run/spawn/Command` están bloqueados.
- El handler debe ser una función: `module.exports = async function (req) { ... }`.

### 6.3 Build reutilizable

El repo incluye `scripts/build-functions-cjs.mjs` (`npm run functions:build`). Hace:

- esbuild → `format=cjs`, `platform=neutral`, `target=es2022`.
- Alias de `npm:@insforge/sdk` a un shim que usa el `createClient` inyectado y replica
  `createAdminClient` (`accessToken = apiKey`, `isServerMode = true`).
- Banner `globalThis.__insforgeInjectedClient = createClient;` para capturar el inyectado.
- Entry wrapper `module.exports = mod.default || mod`.

Salida: `functions/.build/<slug>.js` (ignorada por git).

### 6.4 Desplegar

```bash
npm run functions:build
for s in $(ls functions/.build/*.js | xargs -n1 basename | sed 's/\.js$//'); do
  npx -y @insforge/cli functions deploy "$s" --file "functions/.build/$s.js"
done
```

Pruebas mínimas:

```bash
curl -s -X POST "<NUEVA_URL>/functions/suggest" -H 'Content-Type: application/json' -d '{}'
curl -s -X POST "<NUEVA_URL>/functions/auth-guard" -H 'Content-Type: application/json' -d '{}'
```

Esperado: JSON de la función (no errores de sintaxis). `auth-guard` con `{}` → `INVALID_INPUT`.

> El repo puede seguir guardando las funciones en ESM/TS para Cloud. El build CJS es solo para
> self-hosted. Si `backup:audit` compara el código desplegado con `functions/*.ts`, el bundle CJS
> aparecerá como diferencia esperada.

---

## 7. Migrar el frontend (Vercel) sin sorpresas

### 7.1 Variables de entorno

- Vite da prioridad a `process.env` sobre `.env.production`: **las variables del proyecto en
  Vercel pisan las del repo**.
- Si no puedes editar Vercel, usa **nombres nuevos** (p. ej. `VITE_INSFORGE_API_URL` y
  `VITE_INSFORGE_API_ANON_KEY`) y commitea `.env.production`; las variables viejas dejan de
  leerse.
- La anon key es pública (viaja en el bundle); el `ik_` y los secretos no.

### 7.2 Verificar que el deploy cambió de verdad

```bash
curl -s https://<FRONTEND>/ | grep -o '/assets/[^"]*\.js'
curl -s https://<FRONTEND>/assets/<HASH>.js | grep -o 'https://[^"]*'
```

Debe aparecer solo el host nuevo. Si sigue el viejo, Vercel no ha redesplegado o hay caché.

### 7.3 CSP (`vercel.json`)

Actualiza `connect-src`, `img-src` y `wss:` con el host nuevo. Durante la transición deja
**ambos** hosts para poder volver sin romper el sitio.

### 7.4 Caché

Sin service worker, un `Ctrl+Shift+R` basta. Si la app es PWA o tiene SW, fuerza actualización o
prueba en incógnito. Una sesión vieja produce `POST /api/auth/refresh 401`; es esperado tras
rotar el secreto: la app debe limpiar la sesión y pedir login.

### 7.5 Edge functions en el frontend

En Cloud las funciones viven en `<appkey>.function2.insforge.app/<slug>`. En self-hosted viven
en `<NUEVA_URL>/functions/<slug>`. Deriva la URL según el host:

```ts
export const functionsUrl = baseUrl.includes('.insforge.app')
  ? baseUrl.replace('.us-west.', '.function2.')
  : `${baseUrl}/functions`
```

---

## 8. OAuth propio en self-hosted

### 8.1 El problema

En Cloud, `auth.oauth_configs` tiene `use_shared_key = true`: InsForge presta su app OAuth. En
self-hosted esa credencial no existe y el endpoint responde:

```json
{"error":"AUTH_OAUTH_CONFIG_ERROR","message":"google OAuth is not properly configured..."}
```

### 8.2 Crear el cliente en Google Cloud

1. Proyecto en <https://console.cloud.google.com/>.
2. **Google Auth Platform** → consentimiento: app name, audience `External`, emails, test users
   (o publicar).
3. **Credentials** → Create credentials → OAuth client ID → **Web application**.
4. Authorized JavaScript origins: `https://<FRONTEND>`, `http://localhost:3000`.
5. Authorized redirect URI (exacto):
   `https://<NUEVA_URL>/api/auth/oauth/google/callback`
6. Copiar Client ID (`...apps.googleusercontent.com`) y Client Secret (`GOCSPX-...`).

### 8.3 Cargarlo

**Opción A — variables (persistente al reiniciar):**

```
GOOGLE_CLIENT_ID=...
GOOGLE_CLIENT_SECRET=...
```

En el servicio `insforge`, seguido de **Redeploy** (el seed lee esas variables al arrancar).

**Opción B — API admin (sin redeploy):**

```bash
curl -X POST "<NUEVA_URL>/api/auth/oauth/configs" \
  -H "Content-Type: application/json" \
  -H "apikey: <IK_KEY>" -H "Authorization: Bearer <IK_KEY>" \
  -d '{"provider":"google","clientId":"<ID>","clientSecret":"<SECRET>","scopes":["openid","email","profile"],"useSharedKey":false}'
```

Verificar:

```bash
curl "<NUEVA_URL>/api/auth/oauth/google?redirect_uri=https%3A%2F%2F<FRONTEND>&code_challenge=<43_CHARS>"
```

Debe devolver `authUrl` con `client_id` y `redirect_uri` correctos.

### 8.4 Errores típicos

- `redirect_uri_mismatch`: falta la URI exacta en Google Cloud (ojo: `/api/auth/oauth/google/callback`,
  no `/api/auth/v1/callback`).
- `Access blocked` / app no verificada: agrega el correo a *Test users* o publica la app.
- CORS en `/api/auth/oauth/google`: suele ser un `502` del backend (Railway no pone CORS en
  errores). Revisa `/api/health` primero.

---

## 9. Dashboard de InsForge vs panel de la app

Son dos cosas distintas:

| Panel | Credenciales |
|---|---|
| Dashboard de InsForge (`<NUEVA_URL>`) | `ADMIN_EMAIL` + `ADMIN_PASSWORD` del servicio `insforge` (env, hashes en memoria) |
| Panel de la app (`/admin`) | Usuarios de `auth.users` con `profiles.role = 'admin'` |

- El dashboard **no** valida contra `auth.users`; cambiar una contraseña de la app no cambia el
  acceso al dashboard.
- `is_project_admin` es para el dashboard/CLI; los admins de la app pueden tenerlo en `false`.
- Para cambiar el acceso al dashboard: edita `ADMIN_PASSWORD` en Railway y redespliega.

---

## 10. SMTP y correos

- `insforge config apply` hace una **conexión SMTP real** antes de aplicar; si falla, no aplica.
- En Railway es común `ENETUNREACH` al intentar IPv6 de Gmail (`smtp.gmail.com:465`). Prueba
  puerto 587 (STARTTLS) o un relay con IPv4 (Resend, Brevo, SendGrid).
- Sin SMTP, “olvidé mi contraseña” y la verificación por correo no envían nada. La app puede
  seguir funcionando con login por contraseña/OAuth.

---

## 11. Secretos y cifrado

- `ENCRYPTION_KEY` cifra `system.secrets` (API key, anon key, SMTP, Turnstile, JWT keypair).
- Si `ENCRYPTION_KEY` está vacío, el backend usa `JWT_SECRET`. **Rotar `JWT_SECRET` sin fijar
  antes `ENCRYPTION_KEY` deja los secretos ilegibles** y puede tumbar el arranque.
- No copies los secretos reservados de otra instancia (`API_KEY`, `ANON_KEY`, `JWT_*`,
  `INSFORGE_BASE_URL`): cada instancia genera los suyos.
- `JWT_PRIVATE_KEY`/`JWT_PUBLIC_KEY`/`JWT_KEY_ID` firman los access tokens (RS256). Si se
  pierden, los usuarios deben volver a iniciar sesión.

---

## 12. Checklist de verificación post-despliegue

```bash
# 1. Backend vivo
curl -s "<NUEVA_URL>/api/health"

# 2. PostgREST + gateway + RLS
curl -s "<NUEVA_URL>/api/database/records/profiles?select=id&limit=1" \
  -H "apikey: <ANON_KEY>" -H "Authorization: Bearer <ANON_KEY>"

# 3. Edge functions
curl -s -X POST "<NUEVA_URL>/functions/suggest" -H 'Content-Type: application/json' -d '{}'

# 4. Login (usuario de prueba)
curl -s -X POST "<NUEVA_URL>/api/auth/sessions" \
  -H "Content-Type: application/json" \
  -d '{"email":"<EMAIL_PRUEBA>","password":"<PASS_PRUEBA>"}'
```

Además:

- `auth.users` y `profiles` con los conteos esperados.
- `functions list` con todas las funciones `active`.
- `schedules list` con las tareas recreadas.
- `auth.oauth_configs` con el proveedor y `use_shared_key = false`.
- Bundle del frontend apuntando al host nuevo.
- Grants y políticas comparados con el origen.

---

## 13. Errores operativos del CLI (Windows)

- `npx.cmd` **rompe SQL multilínea**: el argumento se corta en el primer salto de línea. Usa SQL
  en una sola línea (o un archivo, si el comando lo soporta).
- El endpoint crudo bloquea: `ALTER ROLE`, `CREATE/ALTER/DROP ROLE`, `GRANT ROLE`,
  `ALTER DATABASE`, `SET/RESET ROLE`, `SET search_path`, `SET statement_timeout`,
  `set_config`, `BEGIN/COMMIT`. Los bloques `DO` no se inspeccionan por dentro: úsalos solo para
  diagnóstico autorizado, nunca como atajo rutinario.
- `db import` no acepta `auth`; el endpoint crudo no es transaccional.
- El CLI puede quedar enlazado al proyecto viejo: verifica `.insforge/project.json` antes de
  creer que una operación se aplicó en la instancia nueva.
- En PowerShell, pasa JSON a `curl.exe` con `--data-binary "@archivo.json"`; las comillas
  dobles inline se pierden.

---

## 14. Rollback

1. El proyecto Cloud viejo sigue existiendo: no lo borres hasta validar el nuevo.
2. Devuelve las variables del frontend a la URL/anon key viejas (o cambia `.env.production` y
   redespliega).
3. Deja el CSP con ambos hosts durante la transición; retira el viejo cuando el nuevo lleve días
   estable.
4. Si el backend nuevo se cae, `/api/health` da `502`: revisa los **Deploy Logs** de Railway
   antes de tocar la base. Un reinicio normal tarda 30–60 s.

---

## 15. Anexo: comandos y consultas útiles

```bash
# Enlazar
npx -y @insforge/cli link --api-base-url <NUEVA_URL> --api-key <IK_KEY>

# Estado
npx -y @insforge/cli metadata --json
npx -y @insforge/cli functions list --json
npx -y @insforge/cli schedules list --json
npx -y @insforge/cli secrets list
npx -y @insforge/cli diagnose --json

# Funciones
npx -y @insforge/cli functions deploy <SLUG> --file functions/.build/<SLUG>.js
npx -y @insforge/cli functions code <SLUG>

# Base de datos
npx -y @insforge/cli db query "select count(*) from public.ratings" --json
```

```sql
-- Conteos por tabla
select relname, n_live_tup
from pg_stat_user_tables
order by relname;

-- Roles y privilegios
select rolname, rolsuper, rolbypassrls from pg_roles order by rolname;

-- Usuarios con contraseña
select count(*) as total,
       count(*) filter (where password is not null) as con_password
from auth.users;
```

---

## 16. Lo que NO se debe hacer

- Rotar `JWT_SECRET` sin fijar `ENCRYPTION_KEY`.
- Desplegar funciones ESM/TS tal cual en self-hosted.
- Asumir que el OAuth compartido de Cloud funciona en self-hosted.
- Confiar en `.env.production` si Vercel tiene variables con el mismo nombre.
- Mezclar `main` antes de verificar login, datos, funciones y OAuth.
- Dejar en PostgREST un `pgrst.jwt_secret` de prueba.
- Borrar el proyecto Cloud antes de varios días de estabilidad del nuevo.
- Copiar secretos reservados entre instancias.

---

## 17. Anexo B: errores exactos, causa y solución

Tabla de referencia rápida. Busca el mensaje exacto en logs o en la consola del navegador.

| Error exacto | Causa | Solución |
|---|---|---|
| `PGRST301` + `JWSError JWSInvalidSignature` | `JWT_SECRET` del backend ≠ `PGRST_JWT_SECRET` de PostgREST | Igualar ambos con ≥32 caracteres. Redesplegar `insforge` y `postgrest`, o fijar `pgrst.jwt_secret` + `NOTIFY pgrst, 'reload config'` |
| `AUTH_UNAUTHORIZED` + `Invalid token` | El backend todavía usa el secreto viejo, o el token se firmó con otro | Redesplegar `insforge`; comprobar con un token firmado con el secreto actual |
| `Cannot use import statement outside a module` | Función ESM/TS desplegada en el runtime CJS de self-hosted | `npm run functions:build` y desplegar `functions/.build/<slug>.js` |
| `Unexpected token 'export'` | Igual que el anterior | Igual |
| `Unexpected token ':'` | Igual (TS en runtime CJS) | Igual |
| `AUTH_OAUTH_CONFIG_ERROR` / “google OAuth is not properly configured” | El proveedor OAuth no existe en self-hosted (no hay shared key) | Crear cliente propio y cargarlo por env o `POST /api/auth/oauth/configs` |
| CORS en `GET /api/auth/oauth/google` | El backend devolvió 502/error; Railway no añade CORS a sus errores | Revisar `/api/health`; esperar a que termine el redeploy |
| `502` + `Application failed to respond` | Servicio reiniciando o crash-loop | Esperar 30–60 s; si persiste, revisar Deploy Logs. Sospecha: `ENCRYPTION_KEY` cambió con `JWT_SECRET` |
| `Invalid credentials` en la app | Email/contraseña incorrectos | Comparar hash con el origen (`md5(password)`), probar usuario temporal, o resetear contraseña |
| `Invalid admin credentials` en el dashboard | Se están usando usuarios de la app en el dashboard | Usar `ADMIN_EMAIL` / `ADMIN_PASSWORD` del servicio `insforge` |
| `Managing database roles is not allowed` | El endpoint crudo bloquea `ALTER ROLE` | Solo diagnóstico: `DO` + `SET LOCAL ROLE postgres` + `EXECUTE`; nunca como rutina |
| `Query could not be parsed and was rejected` | SQL multilínea pasado por `npx.cmd` en Windows (se corta en el primer salto) | Enviar el SQL en una sola línea |
| `Changing SQL session configuration is not allowed` | Guard de texto detecta `set_config` | No usar `set_config`; usar el mecanismo soportado |
| `db import` → `FORBIDDEN` en `auth` | El import no acepta el esquema `auth` | Extraer `COPY auth.users` y aplicar por el endpoint crudo |
| `db import` → `INVALID_INPUT` con dump completo | Orden de dependencias | Restaurar por fases (§4.2) |
| `db export` sin primary keys / triggers duplicados | Limitación del export | Recuperar PKs y triggers del origen y recrearlos |
| `function storage.bucket_is_public(...) does not exist` | La instancia nueva no tiene esa función | Restaurar la función y las 4 políticas `storage_objects_owner_*` si se usa storage |
| SMTP: `connect ENETUNREACH ...:465` | Railway sin salida IPv6 hacia Gmail | Usar puerto 587 o un relay con IPv4 |
| El bundle sigue con la URL vieja | Variables de Vercel pisan `.env.production` | Usar nombres nuevos o editar las variables del proyecto; verificar el hash del asset |
| `POST /api/auth/refresh 401` tras migrar | Sesión vieja o `JWT_SECRET` rotado | Es esperado: la app debe limpiar la sesión y pedir login |
| `.insforge/project.json` apunta al proyecto viejo | El CLI quedó enlazado a Cloud | Revisar `oss_host` antes de creer que una operación se aplicó en la instancia nueva |
| Secretos de 1 carácter tras copiarlos | En PowerShell, indexar un escalar devuelve el primer carácter | Usar `@(...)[0]` y verificar `length` antes de guardar |

### Flujo de diagnóstico recomendado

1. `GET /api/health` → ¿200? Si no, es despliegue/reinicio, no datos.
2. `GET /api/database/records/<tabla>?select=id&limit=1` con la anon key:
   - 200 → gateway + PostgREST + RLS OK.
   - `PGRST301` → §5.
   - otro 401 → clave/token.
3. `POST /functions/suggest` → ¿JSON de la función? Si hay error de sintaxis, §6.
4. `POST /api/auth/sessions` con un usuario de prueba → ¿200? Si no, auth/credenciales.
5. `GET /api/auth/oauth/google?...` → ¿`authUrl`? Si no, §8.
6. Solo entonces revisar el frontend (bundle, CSP, sesión).
