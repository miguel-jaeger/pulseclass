# Backup y continuidad — PulseClass

Esta carpeta concentra todo lo necesario para **recuperar el sistema completo** si InsForge
se pausa, cambia de condiciones o hay que migrar a otra plataforma:

| Ruta | Qué guarda | ¿Va a git? |
|------|-----------|-----------|
| `backup/functions/` | Código exacto de las 9 edge functions **desplegadas** + `manifest.json` con hashes | Sí |
| `backup/schema/schema-latest.sql` | Esquema completo sin datos: tablas, RLS, políticas, funciones, triggers, vistas, secuencias | Sí |
| `backup/dumps/db-*.sql` | Datos completos del esquema `public` (4264 filas al 2026-11-24) | **No** (contiene datos personales) |
| `backup/cloud/*.sql.gz` | `pg_dump` del snapshot de InsForge, incluye `auth.users` y metadatos de storage | **No** |
| `backup/dumps/manifest.json` | Historial de salvas con hashes y verificaciones | **No** |
| `backup/reports/` | Reportes de auditoría (funciones desplegadas vs repo) | Sí |

> La guía completa de migración (sirve para **cualquier** proyecto InsForge, no solo este)
> está en [`.opencode/agents/migracion-insforge.md`](../.opencode/agents/migracion-insforge.md).

## Comandos

```bash
npm run backup          # salva completa: snapshot cloud + datos + esquema + funciones
npm run backup:audit    # copia las funciones desplegadas y compara con functions/
npm run backup:list     # lista salvas locales, snapshots descargados y backups en InsForge
npm run backup:verify   # verifica sha256 + contenido de la última salva
npm run backup:prune    # borra salvas locales antiguas (default: conserva 14)

# Restaurar (destructivo: sobrescribe la base del proyecto enlazado)
node backup/scripts/manage.mjs restore backup/dumps/db-2026-11-24_0611.sql --yes
node backup/scripts/manage.mjs restore backup/dumps/db-2026-11-24_0611.sql --truncate --yes

# Backups cloud de InsForge (cuota manual del plan Free: 1)
node backup/scripts/manage.mjs cloud list
node backup/scripts/manage.mjs cloud download
node backup/scripts/manage.mjs cloud restore <id> --yes
```

## Cómo funciona la salva diaria

GitHub Actions (`.github/workflows/daily-db-backup.yml`) ejecuta `npm run backup` todos los
días a las 02:00 de Perú:

1. Descarga el snapshot cloud existente a `backup/cloud/` (es el único artefacto que trae
   `auth.users`, es decir, las cuentas y contraseñas).
2. Lo borra del cloud y crea uno nuevo del día (el plan Free solo permite 1 backup cloud).
3. Exporta datos + esquema + funciones/vistas/secuencias con `insforge db export`, con
   `--row-limit 10000` y **verificación de conteos** contra la base.
4. Regenera `backup/schema/schema-latest.sql` (versionado, sin datos).
5. Copia el código desplegado de cada edge function a `backup/functions/`.
6. Publica todo como artefacto del workflow (retención 90 días), que es la copia que
   sobrevive si se pierde el acceso a InsForge y al equipo local.

### Configuración del secreto de CI (una sola vez)

El workflow necesita una **user API key** (`uak_...`) de InsForge. No sirve el token de
sesión del CLI: caduca en 1 hora y no tiene permiso para gestionar claves.

1. Crear la credencial en el dashboard:
   <https://insforge.dev/dashboard/settings/api-keys> → **Create API Key**
   - Nombre sugerido: `github-actions-backup`
   - Expiración: **sin expiración** (o 90 días y renovarla antes)
   - Copiar el valor en el momento: solo se muestra una vez.

2. Guardarla en el repositorio (pide el valor oculto y no queda en el historial):

```powershell
./backup/scripts/set-ci-secret.ps1
```

   O manualmente:

```powershell
gh secret set INSFORGE_USER_API_KEY --repo miguel-jaeger/pulseclass
```

   En Linux/macOS o GitHub Actions:

```bash
gh secret set INSFORGE_USER_API_KEY --repo <owner>/<repo>
```

3. Verificar y lanzar una ejecución de prueba:

```powershell
gh secret list --repo miguel-jaeger/pulseclass
gh workflow run daily-db-backup.yml --repo miguel-jaeger/pulseclass
gh run list --workflow daily-db-backup.yml --repo miguel-jaeger/pulseclass --limit 3
gh run watch --repo miguel-jaeger/pulseclass
```

Sin ese secreto el workflow falla a propósito: una salva que no corre es peor que un error
visible.

**Rotación**: crear una clave nueva en el dashboard, actualizar el secreto y borrar la
anterior desde el mismo panel. La clave también se puede usar en local sin tocar tu sesión:

```powershell
$env:INSFORGE_ACCESS_TOKEN = "uak_..."
npm run backup:list
Remove-Item Env:\INSFORGE_ACCESS_TOKEN
```

## Límites conocidos

- **Plan Free**: 1 backup cloud manual. Por eso se rota: se descarga antes de borrar y se
  conservan 14 días en `backup/cloud/` y `backup/dumps/`.
- `db export` solo cubre el esquema `public`; no incluye `auth.users` ni objetos internos de
  InsForge. Para un respaldo 100% completo sirve el snapshot cloud (`.sql.gz`).
- `db export --row-limit` acepta como máximo 10000 filas por tabla. Si una tabla lo supera,
  la salva termina con aviso y código de salida 1.
- `storage`: el proyecto no tiene buckets creados al 2026-11-24. Si se crean, se descargan
  aparte con `insforge storage` (ver la guía de migración, Fase 3).

## Restaurar en el mismo proyecto

1. `npm run backup:list` y elegir la salva.
2. `npm run backup:verify backup/dumps/<archivo>`.
3. `node backup/scripts/manage.mjs restore <archivo> --yes`.
4. Verificar conteos:

```bash
npx -y @insforge/cli db query "select (select count(*) from profiles) as perfiles, (select count(*) from ratings) as ratings, (select count(*) from courses) as cursos"
```

Para recrear el proyecto desde cero hay dos caminos documentados en
[`restaurar.md`](../restaurar.md) y en la guía de migración (Fase 7).
