import { useRef } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";

gsap.registerPlugin(useGSAP);

/**
 * Nền Apple Wallpaper Mesh sáng rực có chiều sâu (#EDF5F2)
 * với 5 dải ánh sáng hữu cơ no màu chuyển động GPU-accelerated (transform only)
 * cùng lớp film grain siêu mịn chống vỡ dải màu trên máy chiếu.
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
          xPercent: idx % 2 === 0 ? 10 : -9,
          yPercent: idx % 2 === 0 ? -8 : 9,
          scale: idx % 2 === 0 ? 1.08 : 0.93,
          rotation: idx % 2 === 0 ? 7 : -7,
          duration: 15 + idx * 3.2,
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
      {/* 1. Ngọc lam sáng (#7EE8D0 / #5FD4BE) - góc trên trái */}
      <div
        className="lg-ambient-ribbon absolute -top-36 -left-28 h-[560px] w-[660px] rounded-full opacity-55"
        style={{
          background:
            "radial-gradient(circle at 42% 44%, #7EE8D0 0%, rgba(95, 212, 190, 0.42) 48%, transparent 76%)",
          filter: "blur(56px)",
          willChange: "transform",
        }}
      />

      {/* 2. Lục bảo tinh khiết (#34A87E / #4CC49A) - sườn phải */}
      <div
        className="lg-ambient-ribbon absolute top-[12%] -right-28 h-[580px] w-[620px] rounded-full opacity-45"
        style={{
          background:
            "radial-gradient(circle at 52% 45%, #34A87E 0%, rgba(76, 196, 154, 0.36) 52%, transparent 76%)",
          filter: "blur(62px)",
          willChange: "transform",
        }}
      />

      {/* 3. Xanh băng pha sương (#A9E2F5 / #CFEBF7) - đỉnh giữa */}
      <div
        className="lg-ambient-ribbon absolute -top-24 left-[36%] h-[440px] w-[580px] rounded-full opacity-65"
        style={{
          background:
            "radial-gradient(circle at 50% 45%, #A9E2F5 0%, rgba(207, 235, 247, 0.5) 54%, transparent 78%)",
          filter: "blur(52px)",
          willChange: "transform",
        }}
      />

      {/* 4. Vệt nắng vàng ngà ấm (#F6DFB0) - góc dưới trái */}
      <div
        className="lg-ambient-ribbon absolute -bottom-36 left-[10%] h-[500px] w-[680px] rounded-full opacity-75"
        style={{
          background:
            "radial-gradient(circle at 50% 50%, #F6DFB0 0%, rgba(246, 223, 176, 0.42) 52%, transparent 78%)",
          filter: "blur(56px)",
          willChange: "transform",
        }}
      />

      {/* 5. Ngọc lam pha băng (#5FD4BE -> #CFEBF7) - góc dưới phải */}
      <div
        className="lg-ambient-ribbon absolute -bottom-28 right-[6%] h-[460px] w-[540px] rounded-full opacity-50"
        style={{
          background:
            "radial-gradient(circle at 50% 50%, #5FD4BE 0%, rgba(169, 226, 245, 0.36) 54%, transparent 80%)",
          filter: "blur(54px)",
          willChange: "transform",
        }}
      />

      {/* Lớp film grain siêu nhẹ (~0.02) chống color banding trên máy chiếu */}
      <svg
        className="absolute inset-0 h-full w-full opacity-[0.022] mix-blend-multiply"
        xmlns="http://www.w3.org/2000/svg"
      >
        <filter id="qlrl-mesh-grain">
          <feTurbulence
            type="fractalNoise"
            baseFrequency="0.78"
            numOctaves="2"
            stitchTiles="stitch"
          />
        </filter>
        <rect width="100%" height="100%" filter="url(#qlrl-mesh-grain)" />
      </svg>
    </div>
  );
}
