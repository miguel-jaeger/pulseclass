export type ReportKind = 'comment' | 'suggestion'

export interface ReportReply {
  author?: string
  content: string
  createdAt: string
}

export interface ReportItem {
  id: string
  courseName: string
  sessionTitle: string
  date: string
  score: number
  text: string
  author?: string
  createdAt: string
  replies: ReportReply[]
}

export interface ReportFilters {
  dateStart: string
  dateEnd: string
  course: string
  teacher: string
}

export interface ReportContext {
  kind: ReportKind
  items: ReportItem[]
  filters: ReportFilters
  single?: boolean
  generatedAt?: Date
}

export interface KindMeta {
  title: string
  single: string
  file: string
  accent: [number, number, number]
  accentSoft: [number, number, number]
  accentHex: string
  accentSoftHex: string
}

export const KIND_META: Record<ReportKind, KindMeta> = {
  comment: {
    title: 'Comentarios de clase',
    single: 'Comentario de clase',
    file: 'comentarios',
    accent: [158, 0, 31],
    accentSoft: [253, 241, 242],
    accentHex: '#9e001f',
    accentSoftHex: '#fdf1f2'
  },
  suggestion: {
    title: 'Sugerencias de clase',
    single: 'Sugerencia de clase',
    file: 'sugerencias',
    accent: [98, 101, 102],
    accentSoft: [243, 244, 245],
    accentHex: '#626566',
    accentSoftHex: '#f3f4f5'
  }
}

function parseDate(value: string): Date {
  if (value.length === 10) return new Date(`${value}T12:00:00`)
  return new Date(value)
}

export function formatDate(value?: string): string {
  if (!value) return '—'
  const date = parseDate(value)
  if (Number.isNaN(date.getTime())) return value
  return date.toLocaleDateString('es-PE', { day: '2-digit', month: '2-digit', year: 'numeric' })
}

export function formatDateTime(value: string): string {
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return ''
  const day = date.toLocaleDateString('es-PE', { day: '2-digit', month: '2-digit', year: 'numeric' })
  const time = date.toLocaleTimeString('es-PE', { hour: '2-digit', minute: '2-digit' })
  return `${day} · ${time}`
}

export function reportTitle(ctx: ReportContext): string {
  const meta = KIND_META[ctx.kind]
  return ctx.single ? meta.single : meta.title
}

function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, char => {
    switch (char) {
      case '&': return '&amp;'
      case '<': return '&lt;'
      case '>': return '&gt;'
      case '"': return '&quot;'
      default: return '&#39;'
    }
  })
}

function buildPrintHtml(ctx: ReportContext): string {
  const meta = KIND_META[ctx.kind]
  const generatedAt = ctx.generatedAt ?? new Date()
  const totalReplies = ctx.items.reduce((sum, item) => sum + item.replies.length, 0)
  const average = ctx.items.length
    ? ctx.items.reduce((sum, item) => sum + item.score, 0) / ctx.items.length
    : 0
  const title = reportTitle(ctx)

  const itemsHtml = ctx.items.length === 0
    ? '<div class="empty">No hay registros para los filtros seleccionados.</div>'
    : ctx.items.map(item => {
      const repliesHtml = item.replies.length > 0
        ? `<div class="replies">${item.replies.map(reply => `
            <div class="reply">
              <div class="reply-head">
                ${reply.author ? `<span class="reply-author">${escapeHtml(reply.author)}</span>` : '<span class="reply-author">Respuesta</span>'}
                <span class="reply-date">${escapeHtml(formatDate(reply.createdAt))}</span>
              </div>
              <p class="reply-text">${escapeHtml(reply.content)}</p>
            </div>`).join('')}
          </div>`
        : ''

      return `
        <article class="item">
          <div class="head">
            <span class="score">${item.score}</span>
            <div class="head-text">
              <p class="course">${escapeHtml(item.courseName || 'Sin curso')}</p>
              <p class="session">${escapeHtml(item.sessionTitle || 'Sin sesión')} · ${escapeHtml(formatDate(item.date))}</p>
              ${item.author ? `<p class="author">Autor: ${escapeHtml(item.author)}</p>` : ''}
            </div>
          </div>
          <p class="body">${escapeHtml(item.text)}</p>
          ${repliesHtml}
        </article>`
    }).join('')

  return `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8" />
<title>${escapeHtml(title)} · PulseClass</title>
<style>
  @page { size: A4; margin: 12mm; }
  * { box-sizing: border-box; }
  html, body { margin: 0; padding: 0; }
  body {
    font-family: "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
    color: #141d23;
    background: #ffffff;
    -webkit-print-color-adjust: exact;
    print-color-adjust: exact;
    font-size: 12px;
    line-height: 1.5;
  }
  .brand {
    position: relative;
    overflow: hidden;
    background: #9e001f;
    color: #ffffff;
    border-radius: 12px;
    padding: 22px 26px;
  }
  .brand::before {
    content: "";
    position: absolute;
    width: 180px;
    height: 180px;
    border-radius: 50%;
    background: rgba(255, 255, 255, 0.08);
    top: -90px;
    right: -40px;
  }
  .brand::after {
    content: "";
    position: absolute;
    width: 130px;
    height: 130px;
    border-radius: 50%;
    background: rgba(255, 255, 255, 0.06);
    bottom: -80px;
    right: 90px;
  }
  .brand-label { font-size: 10px; letter-spacing: 0.18em; font-weight: 700; opacity: 0.85; margin: 0 0 6px; }
  .brand h1 { font-size: 24px; line-height: 1.15; margin: 0 0 6px; font-weight: 700; }
  .brand p { margin: 0; font-size: 11px; opacity: 0.85; }
  .meta {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 10px 24px;
    border: 1px solid #e6d8d7;
    background: #f7f8fa;
    border-radius: 10px;
    padding: 14px 18px;
    margin-top: 16px;
  }
  .meta-label { font-size: 9px; letter-spacing: 0.08em; text-transform: uppercase; color: #7d7070; font-weight: 600; margin: 0 0 2px; }
  .meta-value { font-size: 11.5px; font-weight: 600; color: #2d2a2c; margin: 0; word-break: break-word; }
  .stats { display: flex; gap: 10px; margin: 14px 0 18px; }
  .stat { flex: 1; background: ${meta.accentSoftHex}; border-radius: 10px; padding: 10px 14px; }
  .stat-value { font-size: 20px; font-weight: 700; color: ${meta.accentHex}; line-height: 1.1; }
  .stat-label { font-size: 9.5px; color: #786868; margin-top: 2px; }
  .item {
    border: 1px solid #e6d8d7;
    border-left: 4px solid ${meta.accentHex};
    border-radius: 10px;
    padding: 14px 16px;
    margin-bottom: 12px;
    background: #ffffff;
    break-inside: avoid;
    page-break-inside: avoid;
  }
  .head { display: flex; align-items: flex-start; gap: 12px; }
  .score {
    flex: 0 0 auto;
    width: 34px;
    height: 34px;
    border-radius: 50%;
    background: ${meta.accentHex};
    color: #ffffff;
    font-weight: 700;
    font-size: 14px;
    display: flex;
    align-items: center;
    justify-content: center;
  }
  .head-text { min-width: 0; }
  .course { margin: 0; font-size: 13px; font-weight: 700; color: #9e001f; }
  .session { margin: 1px 0 0; font-size: 10.5px; color: #5c403f; }
  .author { margin: 3px 0 0; font-size: 10px; color: #786868; }
  .body { margin: 10px 0 0; font-size: 12.5px; color: #23282e; white-space: pre-wrap; word-break: break-word; }
  .replies {
    margin-top: 12px;
    padding: 10px 12px 10px 16px;
    border-left: 3px solid ${meta.accentHex};
    background: #f8f9fb;
    border-radius: 8px;
  }
  .reply + .reply { margin-top: 9px; padding-top: 9px; border-top: 1px dashed #ded6d6; }
  .reply-head { display: flex; align-items: baseline; justify-content: space-between; gap: 8px; }
  .reply-author { font-size: 10.5px; font-weight: 700; color: #5c403f; }
  .reply-date { font-size: 9.5px; color: #8a7c7c; }
  .reply-text { margin: 3px 0 0; font-size: 11.5px; color: #3a4046; white-space: pre-wrap; word-break: break-word; }
  .empty { border: 1px dashed #d9cfcf; border-radius: 10px; padding: 24px; text-align: center; color: #786868; font-size: 12px; }
  .report-footer { margin-top: 18px; padding-top: 8px; border-top: 1px solid #e6d8d7; color: #8a7c7c; font-size: 9.5px; display: flex; justify-content: space-between; }
</style>
</head>
<body>
  <header class="brand">
    <p class="brand-label">PULSECLASS</p>
    <h1>${escapeHtml(title)}</h1>
    <p>Estadísticas de sesiones · Reporte generado automáticamente</p>
  </header>

  <section class="meta">
    <div><p class="meta-label">Período</p><p class="meta-value">${escapeHtml(formatDate(ctx.filters.dateStart))} — ${escapeHtml(formatDate(ctx.filters.dateEnd))}</p></div>
    <div><p class="meta-label">Curso</p><p class="meta-value">${escapeHtml(ctx.filters.course)}</p></div>
    <div><p class="meta-label">Responsable</p><p class="meta-value">${escapeHtml(ctx.filters.teacher)}</p></div>
    <div><p class="meta-label">Generado</p><p class="meta-value">${escapeHtml(formatDateTime(generatedAt.toISOString()))}</p></div>
  </section>

  <section class="stats">
    <div class="stat"><div class="stat-value">${ctx.items.length}</div><div class="stat-label">Registros</div></div>
    <div class="stat"><div class="stat-value">${ctx.items.length ? average.toFixed(1) : '—'}</div><div class="stat-label">Promedio</div></div>
    <div class="stat"><div class="stat-value">${totalReplies}</div><div class="stat-label">Respuestas</div></div>
  </section>

  <main>${itemsHtml}</main>

  <footer class="report-footer">
    <span>PulseClass · ${escapeHtml(title)}</span>
    <span>${escapeHtml(formatDateTime(generatedAt.toISOString()))}</span>
  </footer>
</body>
</html>`
}

export function printReport(ctx: ReportContext): boolean {
  const win = window.open('', '_blank')
  if (!win) return false

  win.document.open()
  win.document.write(buildPrintHtml(ctx))
  win.document.close()
  win.focus()

  window.setTimeout(() => {
    try {
      win.print()
    } catch {
      win.close()
    }
  }, 450)

  return true
}
