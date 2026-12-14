import { useEffect } from "react";

/**
 * Cập nhật biến CSS --mx / --my theo con trỏ bằng requestAnimationFrame
 * để tạo hiệu ứng ánh sáng gương chạy trên kính mà không gây re-render React.
 */
export function usePointerSheen(ref, { enabled = true } = {}) {
  useEffect(() => {
    const el = ref?.current;
    if (!el || !enabled) return;

    const canHover = window.matchMedia("(hover: hover) and (pointer: fine)").matches;
    if (!canHover) return;

    let rafId = 0;
    let nextX = 50;
    let nextY = 50;

    const flush = () => {
      rafId = 0;
      el.style.setProperty("--mx", `${nextX.toFixed(1)}%`);
      el.style.setProperty("--my", `${nextY.toFixed(1)}%`);
    };

    const onPointerMove = (e) => {
      const rect = el.getBoundingClientRect();
      if (!rect.width || !rect.height) return;
      nextX = Math.max(0, Math.min(100, ((e.clientX - rect.left) / rect.width) * 100));
      nextY = Math.max(0, Math.min(100, ((e.clientY - rect.top) / rect.height) * 100));
      if (!rafId) {
        rafId = window.requestAnimationFrame(flush);
      }
    };

    const onPointerLeave = () => {
      nextX = 50;
      nextY = 18;
      if (!rafId) {
        rafId = window.requestAnimationFrame(flush);
      }
    };

    el.addEventListener("pointermove", onPointerMove, { passive: true });
    el.addEventListener("pointerleave", onPointerLeave);
    return () => {
      if (rafId) window.cancelAnimationFrame(rafId);
      el.removeEventListener("pointermove", onPointerMove);
      el.removeEventListener("pointerleave", onPointerLeave);
    };
  }, [ref, enabled]);
}
