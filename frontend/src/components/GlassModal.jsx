import { useEffect, useRef } from "react";
import gsap from "gsap";
import { X } from "lucide-react";

export default function GlassModal({
  open,
  onClose,
  title,
  subtitle,
  maxWidth = "max-w-lg",
  children,
  footer,
}) {
  const panelRef = useRef(null);

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (e) => {
      if (e.key === "Escape") onClose?.();
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [open, onClose]);

  useEffect(() => {
    if (!open || !panelRef.current) return;
    const prefersReduced = window.matchMedia(
      "(prefers-reduced-motion: reduce)"
    ).matches;
    if (prefersReduced) return;

    gsap.fromTo(
      panelRef.current,
      { autoAlpha: 0, scale: 0.96, y: 10 },
      {
        autoAlpha: 1,
        scale: 1,
        y: 0,
        duration: 0.28,
        ease: "power3.out",
      }
    );
  }, [open]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      style={{ backgroundColor: "rgba(19, 34, 28, 0.26)" }}
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) onClose?.();
      }}
    >
      <div
        ref={panelRef}
        role="dialog"
        aria-modal="true"
        className={`lg-surface--elevated relative w-full ${maxWidth} overflow-hidden rounded-[28px] p-6 text-[var(--text-primary)]`}
      >
        <div className="wc-hairline" />

        <div className="relative z-[5] flex items-start justify-between gap-4">
          <div>
            <h3 className="text-lg font-bold tracking-tight text-[var(--text-primary)]">
              {title}
            </h3>
            {subtitle && (
              <p className="mt-1 text-sm text-[var(--text-secondary)]">
                {subtitle}
              </p>
            )}
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Đóng hộp thoại"
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-black/10 bg-white/75 text-[var(--text-secondary)] transition hover:bg-white hover:text-[var(--text-primary)]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="relative z-[5] mt-4">{children}</div>

        {footer && (
          <div className="relative z-[5] mt-6 flex flex-wrap items-center justify-end gap-2.5 border-t border-black/10 pt-4">
            {footer}
          </div>
        )}
      </div>
    </div>
  );
}
