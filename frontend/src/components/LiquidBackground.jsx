import { useRef } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";

gsap.registerPlugin(useGSAP);

/**
 * Nền sáng có chiều sâu (#F3F6F4) với các dải sáng hữu cơ trôi chậm
 * giúp bề mặt Liquid Glass khúc xạ tự nhiên và giữ chữ tương phản cao.
 */
export default function LiquidBackground() {
  const containerRef = useRef(null);

  useGSAP(
    () => {
      const prefersReduced = window.matchMedia(
        "(prefers-reduced-motion: reduce)"
      ).matches;
      if (prefersReduced) return;

      const ribbons = gsap.utils.toArray(".lg-ambient-ribbon");
      const tweens = ribbons.map((el, idx) =>
        gsap.to(el, {
          xPercent: idx % 2 === 0 ? 9 : -8,
          yPercent: idx % 2 === 0 ? -7 : 8,
          scale: idx % 2 === 0 ? 1.07 : 0.94,
          rotation: idx % 2 === 0 ? 6 : -6,
          duration: 14 + idx * 3.5,
          ease: "sine.inOut",
          repeat: -1,
          yoyo: true,
        })
      );

      const onVisibilityChange = () => {
        tweens.forEach((tw) => {
          if (document.hidden) tw.pause();
          else tw.resume();
        });
      };
      document.addEventListener("visibilitychange", onVisibilityChange);
      return () => {
        document.removeEventListener("visibilitychange", onVisibilityChange);
      };
    },
    { scope: containerRef }
  );

  return (
    <div
      ref={containerRef}
      aria-hidden="true"
      className="pointer-events-none fixed inset-0 overflow-hidden"
      style={{ zIndex: 0, backgroundColor: "var(--bg-canvas)" }}
    >
      {/* Dải xanh ngọc sương (#D4EDE3) - góc trên trái */}
      <div
        className="lg-ambient-ribbon absolute -top-32 -left-24 h-[520px] w-[620px] rounded-full opacity-90"
        style={{
          background:
            "radial-gradient(circle at 40% 45%, #D4EDE3 0%, rgba(212, 237, 227, 0.48) 52%, transparent 76%)",
          filter: "blur(46px)",
          willChange: "transform",
        }}
      />

      {/* Dải xanh lục trầm pha loãng (#C8DFD4) - giữa phải */}
      <div
        className="lg-ambient-ribbon absolute top-[18%] -right-28 h-[560px] w-[580px] rounded-full opacity-85"
        style={{
          background:
            "radial-gradient(circle at 55% 45%, #C8DFD4 0%, rgba(200, 223, 212, 0.45) 54%, transparent 76%)",
          filter: "blur(52px)",
          willChange: "transform",
        }}
      />

      {/* Dải ánh vàng cát ấm (#EFE6D0) - góc dưới trái */}
      <div
        className="lg-ambient-ribbon absolute -bottom-36 left-[14%] h-[480px] w-[660px] rounded-full opacity-95"
        style={{
          background:
            "radial-gradient(circle at 50% 50%, #EFE6D0 0%, rgba(239, 230, 208, 0.46) 55%, transparent 78%)",
          filter: "blur(50px)",
          willChange: "transform",
        }}
      />

      {/* Dải ánh sáng ngọc dịu (#DFF1EA) - góc dưới phải */}
      <div
        className="lg-ambient-ribbon absolute -bottom-24 right-[10%] h-[400px] w-[480px] rounded-full opacity-75"
        style={{
          background:
            "radial-gradient(circle at 50% 50%, #D4EDE3 0%, rgba(212, 237, 227, 0.25) 58%, transparent 80%)",
          filter: "blur(48px)",
          willChange: "transform",
        }}
      />
    </div>
  );
}
