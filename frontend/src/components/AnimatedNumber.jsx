import { useRef, useState } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";

gsap.registerPlugin(useGSAP);

/**
 * Hiển thị con số KPI chạy đếm mượt (roll-up) bằng GSAP khi dữ liệu tải mới.
 */
export default function AnimatedNumber({
  value = 0,
  decimals = 0,
  suffix = "",
  className = "",
}) {
  const numericTarget = Number(value);
  const safeTarget = Number.isFinite(numericTarget) ? numericTarget : 0;
  const [display, setDisplay] = useState(safeTarget);
  const currentRef = useRef(safeTarget);

  useGSAP(
    () => {
      const prefersReduced = window.matchMedia(
        "(prefers-reduced-motion: reduce)"
      ).matches;
      if (prefersReduced) {
        currentRef.current = safeTarget;
        setDisplay(safeTarget);
        return;
      }

      const proxy = { val: currentRef.current };
      gsap.to(proxy, {
        val: safeTarget,
        duration: 0.55,
        ease: "power2.out",
        onUpdate: () => {
          currentRef.current = proxy.val;
          setDisplay(proxy.val);
        },
        onComplete: () => {
          currentRef.current = safeTarget;
          setDisplay(safeTarget);
        },
      });
    },
    { dependencies: [safeTarget] }
  );

  const formatted =
    decimals > 0
      ? Number(display).toFixed(decimals)
      : Math.round(display).toLocaleString("vi-VN");

  return (
    <span className={`tabular-nums ${className}`}>
      {formatted}
      {suffix}
    </span>
  );
}
