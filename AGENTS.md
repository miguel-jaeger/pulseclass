# AGENTS.md

<!-- INSFORGE:START -->
## InsForge backend

This project uses [InsForge](https://insforge.dev): an all-in-one, open-source Postgres-based backend (BaaS) that gives this app a database, authentication, file storage, edge functions, realtime, an AI model gateway, and payments through one platform.

- **Project:** **Pulse Class** (API base `https://insforge-production-20289b8e.up.railway.app`)
- **Skills:** these InsForge skills are installed for supported coding agents. Reach for them before implementing any InsForge feature instead of guessing the API:
  - `insforge`: app code with the `@insforge/sdk` client (database CRUD, auth, storage, edge functions, realtime, AI, email, and Stripe payments).
  - `insforge-cli`: backend and infrastructure via the `insforge` CLI (projects, SQL, migrations, RLS policies, storage buckets, functions, secrets, payment setup, schedules, deploys).
  - `insforge-debug`: diagnosing failures (SDK/HTTP errors, RLS denials, auth and OAuth issues) and running security or performance audits.
  - `insforge-integrations`: wiring external auth providers (Clerk, Auth0, WorkOS, Better Auth, etc.) for JWT-based RLS, or the OKX x402 payment facilitator.
  - `find-skills`: discovering additional skills on demand.
- **Credentials:** app code reads keys from `.env.local`; the CLI reads `.insforge/project.json`. Never hardcode or commit keys.

Key patterns:

- Database inserts take an array: `insert([{ ... }])`.
- Reference users with `auth.users(id)`; use `auth.uid()` in RLS policies.
- For storage uploads, persist both the returned `url` and `key`.
<!-- INSFORGE:END -->

## Project Overview

**PulseClass** es una aplicación web educativa para gestionar sesiones de clase, cursos, miembros, calificaciones y sugerencias. Construida con React + TypeScript + Vite + Tailwind CSS v4 + InsForge.

## Git y despliegue

- **Nunca** hacer commits ni cambios directos en `main`.
- Todo el trabajo (features, fixes, docs) se hace en `dev` y se pushea a `origin/dev`.
- Para desplegar, `dev` se mezcla a `main` (merge, no rebase) y se pushea `main`; Vercel despliega automáticamente desde `main`.
- Antes de empezar cualquier tarea: `git checkout dev` y `git pull origin dev`.
- Si `main` ya avanzó, sincronizar `dev` con `main` antes de trabajar para no perder cambios ni generar conflictos.

## Tech Stack

- **Frontend:** React 19, TypeScript, Vite, React Router v7
- **Styling:** Tailwind CSS v4 (configuración en `src/index.css` via `@theme`, NO hay `tailwind.config.js`)
- **Backend:** InsForge (Postgres, Auth, Edge Functions, Storage)
- **Icons:** Material Symbols Outlined (clase `material-symbols-outlined`)
- **Auth:** InsForge Auth con perfiles en tabla `profiles`

## Project Structure

```
src/
├── App.tsx                    # Router, providers (Auth → Impersonation → Theme → Routes)
├── main.tsx                   # Entry point
├── index.css                  # Tailwind v4 config: @theme tokens + .dark overrides
├── components/
│   ├── ImpersonationBanner.tsx  # Banner fijo cuando se impersona un rol
│   ├── Layout.tsx               # Sidebar, top bar, bottom nav móvil, nav items
│   └── Pagination.tsx           # Componente paginación reutilizable
├── hooks/
│   ├── useAuth.tsx              # Auth context, profile, role
│   ├── useImpersonation.tsx     # Contexto "Ver como" (override de rol)
│   ├── useRatingVotes.ts        # Hook para votos de calificación
│   └── useTheme.tsx             # Tema dark/light, persiste en DB
├── lib/
│   └── insforge.ts              # Cliente InsForge SDK
└── pages/
    ├── AdminPage.tsx            # Gestión usuarios + "Ver como" dropdown
    ├── CoursesPage.tsx          # Lista de cursos
    ├── CourseMembersPage.tsx    # Miembros de un curso
    ├── DashboardPage.tsx        # Dashboard principal
    ├── ForgotPasswordPage.tsx   # Recuperar contraseña
    ├── HelpAdminPage.tsx        # Ayuda para admins
    ├── HelpPage.tsx             # Ayuda general
    ├── LoginPage.tsx            # Login
    ├── ProfilePage.tsx          # Perfil + toggle tema
    ├── RateSessionPage.tsx      # Calificar sesión (incluye campo sugerencia)
    ├── SessionDetailPage.tsx    # Detalle de sesión (tabs: info, ratings, suggestions)
    ├── SessionsPage.tsx         # Lista de sesiones
    ├── StatisticsPage.tsx       # Estadísticas (tabs incluye sugerencias)
    ├── StatisticsPage.tsx       # Estadísticas con tab de sugerencias
    └── SuggestionsPage.tsx      # CRUD completo de sugerencias
functions/
└── suggest.ts                  # Edge function: create/update/delete suggestions
migrations/                     # 29 archivos SQL de migraciones
```

## Design System (Material Design 3)

### Colores — Tokens en `src/index.css`

Todos los colores se definen como CSS custom properties dentro de `@theme { }` (Tailwind v4) y se sobreescriben en `.dark { }`.

**Tokens principales:**
| Token | Light | Dark | Uso |
|-------|-------|------|-----|
| `primary` | `#9e001f` | `#ffb3b1` | Botones principales, links |
| `brand` | `#9e001f` | `#9e001f` | Logo PulseClass (siempre modo claro, NO se sobreescribe en `.dark`) |
| `on-primary` | `#ffffff` | `#5a0010` | Texto sobre primary |
| `surface` | `#f6faff` | `#141d23` | Fondo principal |
| `on-surface` | `#141d23` | `#e1e2e3` | Texto principal |
| `surface-container` | `#e6eff8` | `#1e272e` | Cards, contenedores |
| `surface-container-high` | `#e0e9f2` | `#1e272e` | Dropdowns, modales |
| `error` | `#ba1a1a` | `#ffb4ab` | Errores |
| `error-container` | `#ffdad6` | `#93000a` | Fondos de error |
| `success` | `#2e7d32` | `#81c784` | Éxito |
| `success-container` | `#c8e6c9` | `#1b5e20` | Fondos de éxito (toasts) |
| `tertiary-container` | `#626566` | `#474746` | Botones secundarios |
| `secondary-container` | `#e2dfde` | `#474746` | Hover states |

**Spacing:** `xs(0.25rem)`, `sm(0.5rem)`, `md(1rem)`, `lg(1.5rem)`, `xl(2rem)`, `2xl(3rem)`
**Border radius:** `sm(0.125rem)`, `lg(0.5rem)`, `xl(0.75rem)`, `2xl(1rem)`, `full(9999px)`

### Convenciones de clases Tailwind

- **Colores:** Siempre usar tokens del tema (`text-on-surface`, `bg-surface-container`, etc.) NUNCA colores hardcoded
- **Tipografía:** Usar `font-headline-lg`, `font-body-md`, `font-label-md` etc. (definidos en @theme)
- **Espaciado:** Usar tokens de spacing (`gap-sm`, `p-md`, `mb-xl`)
- **Responsive:** Prefijo `md:` para desktop. Mobile-first design
- **Iconos:** `<span className="material-symbols-outlined">nombre_icono</span>`
- **Hover states:** `hover:opacity-90`, `hover:bg-secondary-container`, `transition-colors`

### Patrón de Toast (notificaciones)

No hay componente compartido. Cada página implementa su propio toast inline:

```tsx
const [toast, setToast] = useState<{ message: string; type: 'success' | 'error' } | null>(null)
const showToast = (message: string, type: 'success' | 'error' = 'success') => {
  setToast({ message, type })
  setTimeout(() => setToast(null), 4000)
}

// UI:
{toast && (
  <div className={`fixed bottom-20 md:bottom-lg left-1/2 -translate-x-1/2 z-50 ... ${
    toast.type === 'success' ? 'bg-success-container text-on-success-container' : 'bg-error-container text-on-error-container'
  }`}>
    {toast.message}
  </div>
)}
```

Archivos con toast: `SuggestionsPage`, `AdminPage`, `StatisticsPage`, `SessionsPage`, `SessionDetailPage`, `HelpPage`, `LoginPage`, `HelpAdminPage`.

### Patrón "Ver como" (impersonación de rol)

- **Hook:** `useImpersonation()` en `src/hooks/useImpersonation.tsx`
- **Estados:** `impersonatedRole`, `startImpersonation(role)`, `stopImpersonation()`, `isImpersonating`
- **Cada página calcula:** `const effectiveRole = isImpersonating && impersonatedRole ? impersonatedRole : profile?.role`
- **UI dropdown:** En `AdminPage.tsx` — botón "Ver como" con dropdown click-based (`showVerComo` + `useRef` + `mousedown` outside), NO `group-hover` (roto en mobile)
- **Banner:** `ImpersonationBanner.tsx` — `flex-col md:flex-row` (apilado en mobile, fila en desktop), oculta nav items admin
- **Provider:** `ImpersonationProvider` envuelve las rutas en `App.tsx`

### Patrón de Header responsivo (todas las páginas con botón Crear)

- **Clase header:** `flex flex-col md:flex-row md:justify-between md:items-end gap-md`
- **Título:** `text-primary font-bold` (rojo/negrita para identificar sección) + `font-headline-lg-mobile md:font-headline-lg`
- **Descripción:** `min-w-0` (ocupa todo el ancho en mobile por `stretch` por defecto) + `text-on-surface-variant`
- **Botones:** `self-end md:self-auto shrink-0` — alineados a la derecha en mobile, tamaño natural (no `w-full`)
- **Desktop (`md:`):** título a la izquierda, botones a la derecha alineados al fondo
- **Páginas afectadas:** `AdminPage`, `SuggestionsPage`, `CoursesPage`, `SessionsPage`, `HelpAdminPage` + todos los `h1` de sección son `text-primary font-bold`

### Patrón de Navegación (Layout)

- **Desktop Sidebar:** `isActive(path)` — `'/'` exacto, `'/courses'` incluye `'/sessions/*'`, resto `startsWith`
- **Mobile BottomNav:** sin labels, solo iconos con pill `bg-primary-container text-on-primary-container` cuando activo + `FILL 1`, inactivo `text-on-surface-variant`
- **Admin submenu mobile:** `mobileAdminOpen` + `adminSubItems` (`/admin`, `/admin/videos`)

### Patrón de permisos

```tsx
const isAdmin = effectiveRole === 'admin'
const canEditSuggestion = (userId: string) => {
  if (isAdmin) return true
  if (effectiveRole === 'teacher') { /* verificar cursos compartidos */ }
  return false
}
```

### Patrón de privacidad de autores (mostrar/ocultar)

Depende del **rol de quien visualiza** (`effectiveRole`) y del **rol del autor** (`authorRole`), para comentarios y sugerencias. Solo se muestra el **nombre** del autor (nunca el correo).

- **Autor que NO es estudiante** (teacher/coordinator/admin): su nombre se muestra **siempre** (para cualquier visor).
- **Autor estudiante:** nombre **oculto por defecto** (ojito cerrado, `visibility_off`); solo `admin/coordinator/teacher` pueden revelarlo con el ojito. El `student` **nunca** ve el nombre ni el ojito.

- **Estado local por página:** `const [revealedAuthors, setRevealedAuthors] = useState<Set<string>>(new Set())` — IDs de autores estudiantes que el staff reveló.
- **Helpers:** `toggleAuthor(id)` agrega/quita el ID del set; `isStaffAuthor(role)` = `!!role && role !== 'student'`; `canSeeAuthor(id, role)` = `isStaffAuthor(role) || (effectiveRole !== 'student' && revealedAuthors.has(id))`.
- **Visibilidad del ojito:** `effectiveRole !== 'student'` (el ojito solo afecta a autores estudiantes).
- **Regla de render:** `canSeeAuthor(item.id, authorRole) ? formatDisplayName(name) : ''` (sin correo). La fecha va arriba y el nombre debajo.
- **Botón ojito:** un botón por tarjeta, junto a Editar/Eliminar.
  - Oculto (clic muestra): icono `visibility_off`.
  - Visible (clic oculta): icono `visibility` + color `text-primary`.
  - `title` = "Mostrar datos del autor" / "Ocultar datos del autor".
  - `SessionDetailPage` → comentarios y sugerencias; el mismo estado del padre aplica a las respuestas.
  - `SuggestionsPage` → tarjeta de sugerencia (el estado por `id` también controla el modal de detalle).
  - `StatisticsPage` → tabs Comentarios/Sugerencias (autor y respuestas; la tarjeta muestra el ojito junto a Editar/Eliminar y, al lado de la puntuación, la fecha corta de la sesión). Encima de la fecha se muestra el nombre del curso al que pertenece el comentario/sugerencia.
- **Datos:** los perfiles se traen con `select('user_id, name, email, role')` y se mapean por `user_id`/`student_id`; las respuestas usan `user_name` + `user_email` + `user_role`. Para sugerencias: `select('*, profiles(name, email, role)')`.
- **Alcance:** `SessionDetailPage.tsx` (comentarios y sugerencias + respuestas), `SuggestionsPage.tsx` (tarjetas y modal de detalle) y `StatisticsPage.tsx` (tabs Comentarios/Sugerencias: autor + respuestas).


## Backups y migración

- **Salva completa diaria** en `backup/` (GitHub Actions, 02:00 Perú):
  `npm run backup` descarga el snapshot cloud, lo rota, exporta datos + esquema, copia las
  edge functions desplegadas y verifica conteos de filas.
- **Copia de emergencia de las funciones desplegadas**: `backup/functions/*.ts` (versionado).
  `npm run backup:audit` la regenera y compara con `functions/` del repo; si difieren, falla.
- **Esquema sin datos**: `backup/schema/schema-latest.sql` (versionado).
- **Datos**: `backup/dumps/*.sql` y `backup/cloud/*.sql.gz` (ignorados en git: contienen datos
  personales y hashes de contraseñas).
- **Guía de migración reutilizable para cualquier proyecto InsForge**:
  `.opencode/agents/migracion-insforge.md` (agente `migracion-insforge`). Léela completa
  antes de tocar backups cloud, storage o auth.
- **Guía de despliegue y diagnóstico self-hosted**:
  `.opencode/agents/despliegue-insforge-selfhosted.md` (agente
  `despliegue-insforge-selfhosted`). Cubre PostgREST/`JWT_SECRET`, edge functions en CommonJS,
  OAuth propio, Vercel/CSP y verificación post-migración.
- Scripts: `backup/scripts/{backup,audit,manage}.mjs`. Detalle de uso en `backup/README.md`.
- El secreto `INSFORGE_USER_API_KEY` del repositorio es obligatorio para el workflow diario.
  Se crea en el dashboard (Profile → API Keys, empieza con `uak_`) y se carga con
  `backup/scripts/set-ci-secret.ps1`; pasos exactos en `backup/README.md`.

## Backend (InsForge)

### Edge Functions
- `functions/suggest.ts` — CRUD de sugerencias (`create`, `update`, `delete`)
- `functions/auth-guard.ts` — login/registro con verificación Turnstile (`signIn`, `signUp`)
- Acceso vía `insforge.functions.invoke('suggest', { body: { action, ... } })`

### Seguridad (Cloudflare)

- Guía completa en `CLOUDFLARE.md`
- `VITE_TURNSTILE_SITE_KEY` (frontend) + secreto `TURNSTILE_SECRET_KEY` (InsForge) activan Turnstile
- Sin `VITE_TURNSTILE_SITE_KEY` la app usa el login directo del SDK
- Headers de seguridad (CSP, HSTS, etc.) definidos en `vercel.json`

### Tablas principales
- `profiles` — id, user_id, name, email, role (admin/teacher/student), theme
- `courses` — id, name, teacher_id
- `course_members` — id, course_id, user_id
- `sessions` — id, course_id, title, description, date
- `ratings` — id, session_id, user_id, score, comment
- `suggestions` — id, user_id, text, status (recibida/aprobada/implementada/rechazada), deleted_at (papelera)
- `rating_votes` — id, rating_id, user_id, vote

### RLS Policies
- Admin: acceso total
- Teacher: puede ver/editar cursos asignados y sugerencias de estudiantes en sus cursos
- Student: solo ve sus propios datos y sugerencias

## Convenciones de Código

- **Idioma:** UI en español, código en inglés
- **Componentes:** Functional components con hooks
- **Estado:** `useState` para estado local, context para global (auth, theme, impersonation)
- **Navegación:** `useNavigate()` de React Router
- **No agregar comentarios** a menos que se pida explícitamente
- **Mobile-first:** siempre diseñar para móvil primero, `md:` para desktop
- **Admin page:** `pb-28 md:pb-0` para compensar bottom nav en móvil
