import { useRef } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { AlertCircle, CheckCircle2, Info, X } from "lucide-react";
import { useToast, useToastState } from "../context/ToastContext";

gsap.registerPlugin(useGSAP);

function ToastItem({ toast, onDismiss }) {
  const itemRef = useRef(null);

  useGSAP(
    () => {
      if (!itemRef.current) return;
      if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

      gsap.fromTo(
        itemRef.current,
        { autoAlpha: 0, x: 28, scale: 0.94 },
        {
          autoAlpha: 1,
          x: 0,
          scale: 1,
          duration: 0.25,
          ease: "back.out(1.5)",
          clearProps: "transform",
        }
      );
    },
    { scope: itemRef }
  );

  const iconMap = {
    success: <CheckCircle2 className="h-4.5 w-4.5 shrink-0 text-[#075E40]" />,
    error: <AlertCircle className="h-4.5 w-4.5 shrink-0 text-[#991B1B]" />,
    info: <Info className="h-4.5 w-4.5 shrink-0 text-[var(--accent)]" />,
  };

  const accentBorder =
    toast.type === "error"
      ? "border-l-4 border-l-[#C93535]"
      : toast.type === "info"
        ? "border-l-4 border-l-[var(--accent)]"
        : "border-l-4 border-l-[#109668]";

  return (
    <div
      ref={itemRef}
      role="status"
      className={`lg-surface--elevated pointer-events-auto relative flex max-w-md items-start gap-3 overflow-hidden rounded-2xl px-4 py-3 text-sm text-[var(--text-primary)] ${accentBorder}`}
    >
      <div className="wc-hairline" />
      <div className="relative z-[5] mt-0.5">
        {iconMap[toast.type] || iconMap.info}
      </div>
      <p className="relative z-[5] flex-1 leading-snug font-medium">
        {toast.message}
      </p>
      <button
        type="button"
        onClick={() => onDismiss(toast.id)}
        aria-label="Đóng thông báo"
        className="relative z-[5] cursor-pointer rounded-full p-1 text-[var(--text-muted)] transition hover:bg-black/5 hover:text-[var(--text-primary)]"
      >
        <X className="h-3.5 w-3.5" />
      </button>
    </div>
  );
}

export default function ToastContainer() {
  const toasts = useToastState();
  const { dismissToast } = useToast();

  if (toasts.length === 0) return null;

  return (
    <div
      aria-live="polite"
      className="pointer-events-none fixed right-5 bottom-5 z-[60] flex flex-col gap-2.5"
    >
      {toasts.map((toast) => (
        <ToastItem key={toast.id} toast={toast} onDismiss={dismissToast} />
      ))}
    </div>
  );
}
