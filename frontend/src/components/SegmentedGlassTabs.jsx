import { useId, useLayoutEffect, useRef } from "react";
import gsap from "gsap";
import { Flip } from "gsap/Flip";

gsap.registerPlugin(Flip);

/**
 * Thanh Segmented Tabs chuẩn Apple Liquid Glass với GSAP Flip Pill mượt mà.
 */
export default function SegmentedGlassTabs({
  tabs = [],
  activeId,
  onChange,
  variant = "glass-dark", // "glass-dark" (emerald pill) | "light" (white elevated pill)
  className = "",
}) {
  const groupId = useId().replace(/:/g, "");
  const containerRef = useRef(null);
  const flipStateRef = useRef(null);

  useLayoutEffect(() => {
    if (!flipStateRef.current || !containerRef.current) return;
    const state = flipStateRef.current;
    flipStateRef.current = null;

    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const activePill = containerRef.current.querySelector(
      `[data-flip-id="seg-pill-${groupId}"]`
    );
    if (!activePill) return;

    Flip.from(state, {
      targets: activePill,
      duration: 0.45,
      ease: "power3.out",
      scale: true,
      simple: true,
      prune: true,
    });
  }, [activeId, groupId]);

  const handleSelect = (id) => {
    if (id === activeId) return;
    const curPill = containerRef.current?.querySelector(
      `[data-flip-id="seg-pill-${groupId}"]`
    );
    if (curPill) {
      flipStateRef.current = Flip.getState(curPill);
    }
    onChange?.(id);
  };

  return (
    <div
      ref={containerRef}
      role="tablist"
      className={`inline-flex flex-wrap items-center gap-1 rounded-full border border-white/85 bg-[rgba(15,48,36,0.055)] p-1 shadow-[inset_0_1px_2px_rgba(15,48,36,0.07)] backdrop-blur-md ${className}`}
    >
      {tabs.map((tab) => {
        const Icon = tab.icon;
        const active = tab.id === activeId;
        const isDanger = tab.tone === "danger";

        let pillStyle =
          "bg-gradient-to-br from-[#21684D] via-[#174936] to-[#11382A] shadow-[0_8px_20px_-6px_rgba(23,73,54,0.48),inset_0_1.5px_1px_rgba(255,255,255,0.34)]";
        if (isDanger) {
          pillStyle =
            "bg-gradient-to-br from-[#D93E3E] to-[#B42323] shadow-[0_8px_20px_-6px_rgba(168,32,32,0.46),inset_0_1.5px_1px_rgba(255,255,255,0.28)]";
        } else if (variant === "light") {
          pillStyle =
            "bg-white shadow-[0_6px_16px_-6px_rgba(15,48,36,0.18),inset_0_1px_0_rgba(255,255,255,1)] border border-black/[0.05]";
        }

        const textCls = active
          ? variant === "light" && !isDanger
            ? "text-[var(--text-primary)]"
            : "text-white"
          : "text-[var(--text-secondary)] hover:text-[var(--text-primary)]";

        return (
          <button
            key={tab.id}
            type="button"
            role="tab"
            aria-selected={active}
            onClick={() => handleSelect(tab.id)}
            className={`relative inline-flex min-h-[32px] cursor-pointer items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-semibold transition-colors duration-150 ${textCls}`}
          >
            {active && (
              <span
                data-flip-id={`seg-pill-${groupId}`}
                aria-hidden="true"
                className={`absolute inset-0 z-0 rounded-full ${pillStyle}`}
              />
            )}
            <span className="relative z-10 inline-flex items-center gap-1.5 whitespace-nowrap">
              {Icon && <Icon className="h-3.5 w-3.5 shrink-0" />}
              <span>{tab.label}</span>
            </span>
          </button>
        );
      })}
    </div>
  );
}
