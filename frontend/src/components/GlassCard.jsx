import { useEffect, useRef } from "react";
import gsap from "gsap";
import { usePointerSheen } from "../hooks/usePointerSheen";

/**
 * Thẻ kính Apple Liquid Glass đa tầng với specular rim 1px,
 * ánh sáng gương bám theo con trỏ (--mx/--my) và tùy chọn tilt 3D nhẹ (±3deg).
 * Không bọc liquid-glass-react lên container chiều cao động để tránh lệch pill.
 */
export default function GlassCard({
  className = "",
  children,
  padding = "p-6 sm:p-8",
  sheen = true,
  tilt3d = false,
}) {
  const cardRef = useRef(null);
  usePointerSheen(cardRef, { enabled: sheen });

  useEffect(() => {
    const el = cardRef.current;
    if (!el || !tilt3d) return;

    const ok = window.matchMedia(
      "(hover: hover) and (pointer: fine) and (prefers-reduced-motion: no-preference)"
    ).matches;
    if (!ok) return;

    const rx = gsap.quickTo(el, "rotationX", {
      duration: 0.35,
      ease: "power2.out",
    });
    const ry = gsap.quickTo(el, "rotationY", {
      duration: 0.35,
      ease: "power2.out",
    });
    gsap.set(el, { transformPerspective: 1000, transformOrigin: "center" });

    const onMove = (e) => {
      const rect = el.getBoundingClientRect();
      if (!rect.width || !rect.height) return;
      const nx = (e.clientX - rect.left) / rect.width - 0.5;
      const ny = (e.clientY - rect.top) / rect.height - 0.5;
      ry(nx * 5); // tối đa ±2.5deg
      rx(-ny * 5);
    };

    const onLeave = () => {
      rx(0);
      ry(0);
    };

    el.addEventListener("pointermove", onMove, { passive: true });
    el.addEventListener("pointerleave", onLeave);
    return () => {
      el.removeEventListener("pointermove", onMove);
      el.removeEventListener("pointerleave", onLeave);
    };
  }, [tilt3d]);

  return (
    <section
      ref={cardRef}
      className={`lg-card-clean lg-sheen overflow-hidden rounded-[28px] text-[var(--text-primary)] ${padding} ${className}`}
    >
      <div className="wc-hairline" />
      <div className="relative z-[5]">{children}</div>
    </section>
  );
}
