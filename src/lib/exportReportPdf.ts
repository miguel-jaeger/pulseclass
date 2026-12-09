import { jsPDF } from 'jspdf'
import {
  KIND_META,
  formatDate,
  formatDateTime,
  reportTitle,
  type ReportContext,
  type ReportItem
} from './exportReport'

const PAGE_W = 210
const PAGE_H = 297
const MARGIN = 14
const CONTENT_W = PAGE_W - MARGIN * 2
const BOTTOM_LIMIT = PAGE_H - 20
const INK: [number, number, number] = [20, 29, 35]
const MUTED: [number, number, number] = [92, 64, 63]
const LINE: [number, number, number] = [230, 216, 215]

interface MeasuredItem {
  course: string
  session: string
  author: string
  bodyLines: string[]
  replyBlocks: { header: string; lines: string[] }[]
  height: number
}

function fitText(doc: jsPDF, text: string, maxWidth: number): string {
  const clean = (text || '').replace(/\s+/g, ' ').trim()
  if (doc.getTextWidth(clean) <= maxWidth) return clean
  let truncated = clean
  while (truncated.length > 1 && doc.getTextWidth(`${truncated}…`) > maxWidth) {
    truncated = truncated.slice(0, -1)
  }
  return `${truncated.trimEnd()}…`
}

export function downloadReportPdf(ctx: ReportContext): void {
  const meta = KIND_META[ctx.kind]
  const accent = meta.accent
  const generatedAt = ctx.generatedAt ?? new Date()
  const totalReplies = ctx.items.reduce((sum, item) => sum + item.replies.length, 0)
  const average = ctx.items.length
    ? ctx.items.reduce((sum, item) => sum + item.score, 0) / ctx.items.length
    : 0

  const doc = new jsPDF({ unit: 'mm', format: 'a4', orientation: 'portrait' })
  doc.setProperties({ title: `${reportTitle(ctx)} · PulseClass`, subject: 'Reporte de estadísticas', author: 'PulseClass' })

  const pad = 5
  const badgeD = 9.5
  const innerW = CONTENT_W - pad * 2

  const drawBrandHeader = () => {
    doc.setFillColor(158, 0, 31)
    doc.rect(0, 0, PAGE_W, 34, 'F')
    doc.setFillColor(200, 16, 46)
    doc.circle(PAGE_W - 18, 4, 22, 'F')
    doc.setTextColor(255, 255, 255)
    doc.setFont('helvetica', 'bold')
    doc.setFontSize(8.5)
    doc.text('PULSECLASS', MARGIN, 13)
    doc.setFontSize(19)
    doc.text(reportTitle(ctx), MARGIN, 23)
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(8.3)
    doc.text('Estadísticas de sesiones · Reporte generado automáticamente', MARGIN, 29.2)
  }

  drawBrandHeader()

  let y = 42
  const panelH = 25
  doc.setFillColor(247, 248, 250)
  doc.setDrawColor(...LINE)
  doc.setLineWidth(0.3)
  doc.roundedRect(MARGIN, y, CONTENT_W, panelH, 3, 3, 'FD')
  const colW = CONTENT_W / 2
  const filterRows: [string, string][] = [
    ['Período', `${formatDate(ctx.filters.dateStart)} — ${formatDate(ctx.filters.dateEnd)}`],
    ['Curso', ctx.filters.course],
    ['Responsable', ctx.filters.teacher],
    ['Generado', formatDateTime(generatedAt.toISOString())]
  ]
  filterRows.forEach(([label, value], index) => {
    const col = index % 2
    const row = Math.floor(index / 2)
    const x = MARGIN + 5 + col * colW
    const lineY = y + 7 + row * 9
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(6.8)
    doc.setTextColor(125, 112, 112)
    doc.text(label.toUpperCase(), x, lineY)
    doc.setFont('helvetica', 'bold')
    doc.setFontSize(8.2)
    doc.setTextColor(45, 42, 44)
    doc.text(fitText(doc, value, colW - 10), x, lineY + 4.2)
  })

  y += panelH + 7

  const chips: [string, string][] = [
    ['Registros', String(ctx.items.length)],
    ['Promedio', ctx.items.length ? average.toFixed(1) : '—'],
    ['Respuestas', String(totalReplies)]
  ]
  const chipW = (CONTENT_W - 8) / 3
  chips.forEach(([label, value], index) => {
    const x = MARGIN + index * (chipW + 4)
    doc.setFillColor(...meta.accentSoft)
    doc.roundedRect(x, y, chipW, 14, 2.5, 2.5, 'F')
    doc.setTextColor(...accent)
    doc.setFont('helvetica', 'bold')
    doc.setFontSize(12.5)
    doc.text(value, x + 4, y + 7.4)
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(7.2)
    doc.setTextColor(120, 104, 104)
    doc.text(label, x + 4, y + 11.4)
  })

  y += 22

  const measureItem = (item: ReportItem): MeasuredItem => {
    const textX = MARGIN + pad + badgeD + 4
    const headerW = PAGE_W - MARGIN - pad - textX

    doc.setFont('helvetica', 'bold')
    doc.setFontSize(10)
    const course = fitText(doc, item.courseName || 'Sin curso', headerW)

    doc.setFont('helvetica', 'normal')
    doc.setFontSize(8.2)
    const session = fitText(doc, `${item.sessionTitle || 'Sin sesión'} · ${formatDate(item.date)}`, headerW)
    const author = item.author ? fitText(doc, item.author, headerW) : ''

    doc.setFontSize(9.4)
    const bodyLines = (doc.splitTextToSize(item.text || '', innerW) as string[]).map(line => line.toString())

    const replyW = innerW - 12
    const replyBlocks = item.replies.map(reply => {
      doc.setFont('helvetica', 'normal')
      doc.setFontSize(8)
      const header = fitText(
        doc,
        reply.author
          ? `${reply.author} · ${formatDate(reply.createdAt)}`
          : `Respuesta · ${formatDate(reply.createdAt)}`,
        replyW
      )
      doc.setFontSize(8.8)
      const lines = (doc.splitTextToSize(reply.content || '', replyW) as string[]).map(line => line.toString())
      return { header, lines }
    })

    const authorH = author ? 4.6 : 0
    const bodyH = bodyLines.length * 4.5
    const repliesInnerH = replyBlocks.reduce((sum, block) => sum + 4.2 + block.lines.length * 4.1 + 2.4, 0)
    const repliesBlockH = replyBlocks.length ? 6 + repliesInnerH : 0
    const height = pad * 2 + badgeD + authorH + 3 + bodyH + repliesBlockH

    return { course, session, author, bodyLines, replyBlocks, height }
  }

  const drawItem = (item: ReportItem, measured: MeasuredItem, top: number) => {
    const contentLeft = MARGIN + pad
    const textX = contentLeft + badgeD + 4

    doc.setFillColor(255, 255, 255)
    doc.setDrawColor(...LINE)
    doc.setLineWidth(0.3)
    doc.roundedRect(MARGIN, top, CONTENT_W, measured.height, 3, 3, 'FD')

    doc.setFillColor(...accent)
    doc.roundedRect(MARGIN, top, 2.2, measured.height, 1.1, 1.1, 'F')

    const badgeCx = contentLeft + badgeD / 2
    const badgeCy = top + pad + badgeD / 2
    doc.circle(badgeCx, badgeCy, badgeD / 2, 'F')
    doc.setTextColor(255, 255, 255)
    doc.setFont('helvetica', 'bold')
    doc.setFontSize(9.5)
    doc.text(String(item.score), badgeCx, badgeCy + 1.2, { align: 'center' })

    doc.setTextColor(...INK)
    doc.setFont('helvetica', 'bold')
    doc.setFontSize(10)
    doc.text(measured.course, textX, top + pad + 4.2)

    doc.setFont('helvetica', 'normal')
    doc.setFontSize(8.2)
    doc.setTextColor(...MUTED)
    doc.text(measured.session, textX, top + pad + 8.2)

    if (measured.author) {
      doc.setFontSize(8)
      doc.setTextColor(118, 104, 104)
      doc.text(`Autor: ${measured.author}`, textX, top + pad + 12.2)
    }

    const bodyTop = top + pad + badgeD + (measured.author ? 4.6 : 0) + 3
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(9.4)
    doc.setTextColor(35, 40, 46)
    measured.bodyLines.forEach((line, index) => {
      doc.text(line, contentLeft, bodyTop + 3.4 + index * 4.5)
    })

    if (measured.replyBlocks.length > 0) {
      const replyTop = bodyTop + measured.bodyLines.length * 4.5 + 3
      const replyX = contentLeft + 2
      const replyBoxW = innerW - 4
      const replyBoxH = 6 + measured.replyBlocks.reduce((sum, block) => sum + 4.2 + block.lines.length * 4.1 + 2.4, 0)

      doc.setFillColor(248, 249, 251)
      doc.roundedRect(replyX, replyTop, replyBoxW, replyBoxH, 2, 2, 'F')
      doc.setDrawColor(...accent)
      doc.setLineWidth(0.7)
      doc.line(replyX + 3, replyTop + 3, replyX + 3, replyTop + replyBoxH - 3)

      let replyY = replyTop + 4.6
      measured.replyBlocks.forEach(block => {
        doc.setFont('helvetica', 'bold')
        doc.setFontSize(8)
        doc.setTextColor(...MUTED)
        doc.text(block.header, replyX + 7, replyY)
        replyY += 4.2
        doc.setFont('helvetica', 'normal')
        doc.setFontSize(8.8)
        doc.setTextColor(55, 60, 66)
        block.lines.forEach(line => {
          doc.text(line, replyX + 7, replyY)
          replyY += 4.1
        })
        replyY += 2.4
      })
    }

    y += measured.height + 6
  }

  const addCompactPage = () => {
    doc.addPage()
    doc.setFillColor(158, 0, 31)
    doc.rect(0, 0, PAGE_W, 16, 'F')
    doc.setFillColor(200, 16, 46)
    doc.circle(PAGE_W - 10, 0, 12, 'F')
    doc.setTextColor(255, 255, 255)
    doc.setFont('helvetica', 'bold')
    doc.setFontSize(8.5)
    doc.text('PULSECLASS', MARGIN, 7)
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(8)
    doc.text(reportTitle(ctx), MARGIN, 12)
    y = 26
  }

  if (ctx.items.length === 0) {
    doc.setFillColor(247, 248, 250)
    doc.setDrawColor(...LINE)
    doc.roundedRect(MARGIN, y, CONTENT_W, 24, 3, 3, 'FD')
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(9.5)
    doc.setTextColor(...MUTED)
    doc.text('No hay registros para los filtros seleccionados.', MARGIN + 5, y + 14)
  } else {
    ctx.items.forEach(item => {
      const measured = measureItem(item)
      if (y + measured.height > BOTTOM_LIMIT) addCompactPage()
      drawItem(item, measured, y)
    })
  }

  const pageCount = doc.getNumberOfPages()
  for (let page = 1; page <= pageCount; page++) {
    doc.setPage(page)
    doc.setDrawColor(...LINE)
    doc.setLineWidth(0.3)
    doc.line(MARGIN, PAGE_H - 13, PAGE_W - MARGIN, PAGE_H - 13)
    doc.setFont('helvetica', 'normal')
    doc.setFontSize(7.4)
    doc.setTextColor(140, 128, 128)
    doc.text(`PulseClass · ${reportTitle(ctx)}`, MARGIN, PAGE_H - 8.5)
    doc.text(`Página ${page} de ${pageCount}`, PAGE_W - MARGIN, PAGE_H - 8.5, { align: 'right' })
  }

  const stamp = generatedAt.toISOString().slice(0, 10)
  doc.save(`${meta.file}-pulseclass-${stamp}.pdf`)
}
