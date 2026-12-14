import { useEffect, useRef } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { X } from "lucide-react";

gsap.registerPlugin(useGSAP);

export default function GlassModal({
  open,
  onClose,
  title,
  subtitle,
  maxWidth = "max-w-lg",
  children,
  footer,
}) {
  const overlayRef = useRef(null);
  const panelRef = useRef(null);

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (e) => {
      if (e.key === "Escape") onClose?.();
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [open, onClose]);

  useGSAP(
    () => {
      if (!open || !overlayRef.current || !panelRef.current) return;
      if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

      gsap.fromTo(
        overlayRef.current,
        { autoAlpha: 0 },
        { autoAlpha: 1, duration: 0.24, ease: "power2.out" }
      );
      gsap.fromTo(
        panelRef.current,
        { autoAlpha: 0, scale: 0.92, y: 12 },
        {
          autoAlpha: 1,
          scale: 1,
          y: 0,
          duration: 0.34,
          ease: "back.out(1.4)",
          clearProps: "transform",
        }
      );
    },
    { dependencies: [open], scope: overlayRef }
  );

  if (!open) return null;

  return (
    <div
      ref={overlayRef}
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      style={{
        backgroundColor: "rgba(13, 31, 24, 0.24)",
        WebkitBackdropFilter: "blur(8px)",
        backdropFilter: "blur(8px)",
      }}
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
            className="flex h-9 w-9 shrink-0 cursor-pointer items-center justify-center rounded-full border border-white/90 bg-white/80 text-[var(--text-secondary)] shadow-xs transition hover:bg-white hover:text-[var(--text-primary)] active:scale-95"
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
