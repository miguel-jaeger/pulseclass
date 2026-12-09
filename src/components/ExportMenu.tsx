import { useEffect, useRef, useState } from 'react'

interface ExportMenuProps {
  onExportPdf: () => void
  onPrint: () => void
  label?: string
  title?: string
  variant?: 'icon' | 'button'
  disabled?: boolean
  className?: string
}

const MENU_WIDTH = 176
const MENU_HEIGHT = 92

export function ExportMenu({
  onExportPdf,
  onPrint,
  label = 'Exportar',
  title = 'Exportar o imprimir',
  variant = 'icon',
  disabled = false,
  className = ''
}: ExportMenuProps) {
  const wrapperRef = useRef<HTMLDivElement>(null)
  const buttonRef = useRef<HTMLButtonElement>(null)
  const [open, setOpen] = useState(false)
  const [position, setPosition] = useState({ top: 0, left: 0 })

  useEffect(() => {
    if (!open) return

    const handleMouseDown = (event: MouseEvent) => {
      if (wrapperRef.current && !wrapperRef.current.contains(event.target as Node)) setOpen(false)
    }
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setOpen(false)
    }
    const close = () => setOpen(false)

    document.addEventListener('mousedown', handleMouseDown)
    document.addEventListener('keydown', handleKeyDown)
    window.addEventListener('resize', close)
    window.addEventListener('scroll', close, true)

    return () => {
      document.removeEventListener('mousedown', handleMouseDown)
      document.removeEventListener('keydown', handleKeyDown)
      window.removeEventListener('resize', close)
      window.removeEventListener('scroll', close, true)
    }
  }, [open])

  const toggle = () => {
    if (disabled) return
    if (open) {
      setOpen(false)
      return
    }
    const rect = buttonRef.current?.getBoundingClientRect()
    if (!rect) return
    const left = Math.max(8, Math.min(rect.right - MENU_WIDTH, window.innerWidth - MENU_WIDTH - 8))
    const top = rect.bottom + 6 + MENU_HEIGHT > window.innerHeight
      ? Math.max(8, rect.top - MENU_HEIGHT - 6)
      : rect.bottom + 6
    setPosition({ top, left })
    setOpen(true)
  }

  const run = (action: () => void) => {
    setOpen(false)
    action()
  }

  return (
    <div ref={wrapperRef} className={`relative ${className}`}>
      <button
        ref={buttonRef}
        type="button"
        onClick={toggle}
        disabled={disabled}
        title={title}
        aria-haspopup="menu"
        aria-expanded={open}
        className={
          variant === 'icon'
            ? 'w-8 h-8 flex items-center justify-center rounded-full text-on-surface-variant hover:bg-secondary-container hover:text-primary transition-colors disabled:opacity-40 disabled:cursor-not-allowed'
            : 'flex items-center gap-xs px-md py-2 rounded-xl border border-outline-variant bg-surface font-body-sm text-body-sm text-on-surface-variant hover:bg-secondary-container hover:text-primary transition-colors disabled:opacity-40 disabled:cursor-not-allowed'
        }
      >
        <span className="material-symbols-outlined text-base">download</span>
        {variant === 'button' && <span>{label}</span>}
      </button>

      {open && (
        <div
          role="menu"
          className="fixed z-[60] rounded-xl border border-outline-variant bg-surface-container-high shadow-lg overflow-hidden"
          style={{ top: position.top, left: position.left, width: MENU_WIDTH }}
        >
          <button
            role="menuitem"
            onClick={() => run(onExportPdf)}
            className="w-full flex items-center gap-sm px-md py-2 font-body-sm text-body-sm text-on-surface hover:bg-secondary-container transition-colors"
          >
            <span className="material-symbols-outlined text-lg text-primary">picture_as_pdf</span>
            Descargar PDF
          </button>
          <button
            role="menuitem"
            onClick={() => run(onPrint)}
            className="w-full flex items-center gap-sm px-md py-2 font-body-sm text-body-sm text-on-surface hover:bg-secondary-container transition-colors border-t border-outline-variant"
          >
            <span className="material-symbols-outlined text-lg text-primary">print</span>
            Imprimir
          </button>
        </div>
      )}
    </div>
  )
}
