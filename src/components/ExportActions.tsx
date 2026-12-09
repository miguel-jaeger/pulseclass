interface ExportActionsProps {
  onExportPdf: () => void
  onPrint: () => void
  variant?: 'icon' | 'button'
  disabled?: boolean
  className?: string
}

export function ExportActions({
  onExportPdf,
  onPrint,
  variant = 'icon',
  disabled = false,
  className = ''
}: ExportActionsProps) {
  if (variant === 'button') {
    return (
      <div className={`flex items-center gap-sm ${className}`}>
        <button
          type="button"
          onClick={onExportPdf}
          disabled={disabled}
          title="Descargar PDF"
          className="flex items-center gap-xs px-md py-2 rounded-xl border border-outline-variant bg-surface font-body-sm text-body-sm text-on-surface-variant hover:bg-secondary-container hover:text-primary transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <span className="material-symbols-outlined text-base">download</span>
          <span>PDF</span>
        </button>
        <button
          type="button"
          onClick={onPrint}
          disabled={disabled}
          title="Imprimir"
          className="flex items-center gap-xs px-md py-2 rounded-xl border border-outline-variant bg-surface font-body-sm text-body-sm text-on-surface-variant hover:bg-secondary-container hover:text-primary transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <span className="material-symbols-outlined text-base">print</span>
          <span>Imprimir</span>
        </button>
      </div>
    )
  }

  return (
    <div className={`flex items-center gap-sm ${className}`}>
      <button
        type="button"
        onClick={onExportPdf}
        disabled={disabled}
        title="Descargar PDF"
        aria-label="Descargar PDF"
        className="w-8 h-8 flex items-center justify-center rounded-full text-on-surface-variant hover:bg-secondary-container hover:text-primary transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
      >
        <span className="material-symbols-outlined text-base">download</span>
      </button>
      <button
        type="button"
        onClick={onPrint}
        disabled={disabled}
        title="Imprimir"
        aria-label="Imprimir"
        className="w-8 h-8 flex items-center justify-center rounded-full text-on-surface-variant hover:bg-secondary-container hover:text-primary transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
      >
        <span className="material-symbols-outlined text-base">print</span>
      </button>
    </div>
  )
}
