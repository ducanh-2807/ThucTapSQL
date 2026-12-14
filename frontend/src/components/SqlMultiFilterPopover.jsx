import { useCallback, useEffect, useId, useLayoutEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { Check, ChevronDown, Loader2, Search, X } from "lucide-react";

gsap.registerPlugin(useGSAP);

const POPOVER_EVENT = "qlrl:open-filter-popover";

/**
 * Component lọc đa chọn xổ dạng viên thuốc Light Liquid Glass:
 * - Tải & tìm kiếm 100% qua API SQL Server (debounce 250ms + AbortController).
 * - Chỉ mở 1 popover tại một thời điểm; đóng khi bấm ngoài hoặc ESC.
 * - Giữ lựa chọn tạm (draftIds) khi gõ tìm kiếm SQL; chỉ commit khi bấm "Áp dụng".
 */
export default function SqlMultiFilterPopover({
  label,
  emptyLabel = null,
  icon: Icon = null,
  selectedIds = [],
  onApply,
  fetchOptions,
  searchPlaceholder = "Tìm kiếm...",
  quickPreset = null,
  disabled = false,
  align = "left",
}) {
  const instanceId = useId();
  const triggerRef = useRef(null);
  const panelRef = useRef(null);
  const searchInputRef = useRef(null);

  const [open, setOpen] = useState(false);
  const [search, setSearch] = useState("");
  const [debouncedSearch, setDebouncedSearch] = useState("");
  const [options, setOptions] = useState([]);
  const [loading, setLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState("");
  const [draftIds, setDraftIds] = useState([]);
  const [panelPos, setPanelPos] = useState({
    top: 0,
    bottom: undefined,
    left: 12,
    width: 320,
    maxHeight: 340,
  });

  // Đóng mọi popover khác khi 1 popover được mở
  useEffect(() => {
    const onOtherOpen = (event) => {
      if (event.detail !== instanceId) {
        setOpen(false);
      }
    };
    window.addEventListener(POPOVER_EVENT, onOtherOpen);
    return () => window.removeEventListener(POPOVER_EVENT, onOtherOpen);
  }, [instanceId]);

  // Debounce từ khóa tìm kiếm 250ms trước khi gọi SQL Server
  useEffect(() => {
    if (!open) return;
    const timer = window.setTimeout(() => {
      setDebouncedSearch(search.trim());
    }, 250);
    return () => window.clearTimeout(timer);
  }, [open, search]);

  // Tính tọa độ Portal bám sát nút bấm (cách 8px) và tự đóng nếu nút cuộn khuất khung nhìn
  const computePosition = useCallback(() => {
    if (!triggerRef.current) return null;
    const rect = triggerRef.current.getBoundingClientRect();
    if (
      (rect.width === 0 && rect.height === 0) ||
      rect.bottom <= 0 ||
      rect.top >= window.innerHeight ||
      rect.right <= 0 ||
      rect.left >= window.innerWidth
    ) {
      return { outOfView: true };
    }

    const popoverWidth = Math.max(
      Math.min(310, window.innerWidth - 24),
      Math.min(320, window.innerWidth - 24)
    );
    const rawLeft = align === "right" ? rect.right - popoverWidth : rect.left;
    const left = Math.max(
      12,
      Math.min(rawLeft, window.innerWidth - popoverWidth - 12)
    );

    const spaceBelow = window.innerHeight - rect.bottom;
    const spaceAbove = rect.top;

    if (spaceBelow >= 260 || spaceBelow >= spaceAbove) {
      return {
        outOfView: false,
        top: rect.bottom + 8,
        bottom: undefined,
        left,
        width: popoverWidth,
        maxHeight: Math.max(180, Math.min(340, spaceBelow - 16)),
      };
    }

    return {
      outOfView: false,
      top: undefined,
      bottom: window.innerHeight - rect.top + 8,
      left,
      width: popoverWidth,
      maxHeight: Math.max(160, Math.min(340, spaceAbove - 90)),
    };
  }, [align]);

  const updatePosition = useCallback(() => {
    const next = computePosition();
    if (!next) return;
    if (next.outOfView) {
      setOpen(false);
      return;
    }
    setPanelPos(next);
  }, [computePosition]);

  useLayoutEffect(() => {
    if (!open) return;
    updatePosition();
    window.addEventListener("resize", updatePosition);
    window.addEventListener("scroll", updatePosition, true);
    return () => {
      window.removeEventListener("resize", updatePosition);
      window.removeEventListener("scroll", updatePosition, true);
    };
  }, [open, updatePosition]);

  // Hiệu ứng mở khung mượt 0.18s trên portal (không ảnh hưởng tọa độ neo top/bottom/left)
  useGSAP(
    () => {
      if (!open || !panelRef.current) return;
      if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

      const fromY = panelPos.top !== undefined ? -6 : 6;
      gsap.fromTo(
        panelRef.current,
        { autoAlpha: 0, y: fromY, scale: 0.97 },
        {
          autoAlpha: 1,
          y: 0,
          scale: 1,
          duration: 0.18,
          ease: "power2.out",
          clearProps: "transform",
        }
      );
    },
    { dependencies: [open] }
  );

  // Đóng khi bấm bên ngoài hoặc nhấn ESC
  useEffect(() => {
    if (!open) return;
    const onPointerDown = (event) => {
      if (triggerRef.current?.contains(event.target)) return;
      if (panelRef.current?.contains(event.target)) return;
      setOpen(false);
    };
    const onKeyDown = (event) => {
      if (event.key === "Escape") {
        setOpen(false);
      }
    };
    window.addEventListener("mousedown", onPointerDown);
    window.addEventListener("keydown", onKeyDown);
    return () => {
      window.removeEventListener("mousedown", onPointerDown);
      window.removeEventListener("keydown", onKeyDown);
    };
  }, [open]);

  // Gọi API SQL Server khi popover mở hoặc debouncedSearch / fetchOptions thay đổi
  useEffect(() => {
    if (!open || typeof fetchOptions !== "function") return;
    const controller = new AbortController();
    let active = true;
    setLoading(true);
    setErrorMsg("");

    fetchOptions(debouncedSearch, controller.signal)
      .then((rows) => {
        if (!active) return;
        setOptions(Array.isArray(rows) ? rows : []);
      })
      .catch((err) => {
        if (!active || err?.name === "AbortError") return;
        setOptions([]);
        setErrorMsg(err?.message || "Không tải được danh sách lọc.");
      })
      .finally(() => {
        if (active) setLoading(false);
      });

    return () => {
      active = false;
      controller.abort();
    };
  }, [open, debouncedSearch, fetchOptions]);

  const handleToggleOpen = () => {
    if (disabled) return;
    if (!open) {
      const initialPos = computePosition();
      if (initialPos && !initialPos.outOfView) {
        setPanelPos(initialPos);
      }
      window.dispatchEvent(new CustomEvent(POPOVER_EVENT, { detail: instanceId }));
      setDraftIds(Array.isArray(selectedIds) ? [...selectedIds] : []);
      setSearch("");
      setDebouncedSearch("");
      setOpen(true);
      window.requestAnimationFrame(() => {
        searchInputRef.current?.focus();
      });
    } else {
      setOpen(false);
    }
  };

  const toggleDraftId = (val) => {
    if (draftIds.includes(val)) {
      setDraftIds(draftIds.filter((id) => id !== val));
    } else {
      setDraftIds([...draftIds, val]);
    }
  };

  const selectAllVisible = () => {
    const merged = new Set(draftIds);
    for (const opt of options) {
      if (!opt.disabled) {
        merged.add(opt.value);
      }
    }
    setDraftIds(Array.from(merged));
  };

  const handleApply = () => {
    setOpen(false);
    onApply?.([...draftIds]);
  };

  const count = Array.isArray(selectedIds) ? selectedIds.length : 0;
  const hasSelection = count > 0;
  const triggerText = hasSelection
    ? `${label} (${count})`
    : emptyLabel || label;

  return (
    <>
      <button
        ref={triggerRef}
        type="button"
        disabled={disabled}
        onClick={handleToggleOpen}
        aria-expanded={open}
        className={`inline-flex min-h-[36px] items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-medium transition ${
          hasSelection
            ? "border-[#1E4D3B] bg-[rgba(30,77,59,0.11)] font-semibold text-[#1E4D3B] shadow-[0_6px_16px_-8px_rgba(30,77,59,0.35)]"
            : "border-white/85 bg-white/75 text-[var(--text-primary)] shadow-[0_4px_14px_-8px_rgba(19,34,28,0.18)] hover:bg-white/95"
        } ${open ? "ring-2 ring-[var(--accent-ring)]" : ""} disabled:cursor-not-allowed disabled:opacity-50`}
      >
        {Icon && (
          <Icon
            className={`h-3.5 w-3.5 shrink-0 ${
              hasSelection ? "text-[#1E4D3B]" : "text-[var(--text-muted)]"
            }`}
          />
        )}
        <span className="max-w-[180px] truncate">{triggerText}</span>
        <ChevronDown
          className={`h-3.5 w-3.5 shrink-0 transition-transform duration-150 ${
            open ? "rotate-180" : ""
          } ${hasSelection ? "text-[#1E4D3B]" : "text-[var(--text-muted)]"}`}
        />
      </button>

      {open &&
        createPortal(
          <div
            ref={panelRef}
            style={{
              position: "fixed",
              left: `${panelPos.left}px`,
              width: `${panelPos.width}px`,
              maxHeight: `${panelPos.maxHeight}px`,
              zIndex: 9999,
              display: "flex",
              flexDirection: "column",
              ...(panelPos.top !== undefined
                ? { top: `${panelPos.top}px` }
                : { bottom: `${panelPos.bottom}px` }),
            }}
            className="lg-surface--elevated overflow-hidden rounded-2xl p-2.5 text-[var(--text-primary)]"
          >
            <div className="wc-hairline" />
            {/* Ô tìm kiếm SQL Server (icon trái đúng chuẩn padding-left: 44px) */}
            <div className="relative z-[5] shrink-0">
              <Search className="pointer-events-none absolute left-[14px] top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]" />
              <input
                ref={searchInputRef}
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder={searchPlaceholder}
                className="glass-input glass-input--with-icon min-h-[36px] py-1.5 pr-8 text-xs"
              />
              {search && (
                <button
                  type="button"
                  onClick={() => setSearch("")}
                  title="Xóa từ khóa"
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded-full p-0.5 text-[var(--text-muted)] hover:bg-black/5 hover:text-[var(--text-primary)]"
                >
                  <X className="h-3.5 w-3.5" />
                </button>
              )}
            </div>

            {quickPreset && Array.isArray(quickPreset.ids) && quickPreset.ids.length > 0 && (
              <div className="relative z-[5] mt-2 flex shrink-0 items-center justify-between gap-2 px-0.5">
                <button
                  type="button"
                  onClick={() => setDraftIds([...quickPreset.ids])}
                  className="rounded-full bg-[var(--accent-soft)] px-2.5 py-1 text-[11px] font-semibold text-[#174936] transition hover:opacity-90"
                >
                  {quickPreset.label}
                </button>
                <span className="text-[11px] text-[var(--text-muted)] tabular-nums">
                  Đang tick: {draftIds.length}
                </span>
              </div>
            )}

            {/* Danh sách lựa chọn từ SQL Server */}
            <div className="relative z-[5] mt-2 min-h-0 flex-1 space-y-1 overflow-y-auto pr-1">
              {loading && (
                <div className="flex items-center justify-center gap-2 py-6 text-xs text-[var(--text-muted)]">
                  <Loader2 className="h-3.5 w-3.5 animate-spin text-[var(--accent)]" />
                  <span>Đang truy vấn...</span>
                </div>
              )}

              {!loading && errorMsg && (
                <div className="rounded-xl bg-[var(--badge-red-bg)] px-3 py-2.5 text-center text-xs text-[var(--badge-red-fg)]">
                  {errorMsg}
                </div>
              )}

              {!loading && !errorMsg && options.length === 0 && (
                <div className="py-6 text-center text-xs text-[var(--text-muted)]">
                  Không có dữ liệu phù hợp.
                </div>
              )}

              {!loading &&
                !errorMsg &&
                options.map((opt) => {
                  const checked = draftIds.includes(opt.value);
                  return (
                    <button
                      key={opt.value}
                      type="button"
                      disabled={Boolean(opt.disabled)}
                      onClick={() => toggleDraftId(opt.value)}
                      className={`flex w-full items-center justify-between gap-2 rounded-xl px-2.5 py-2 text-left text-xs transition ${
                        checked
                          ? "bg-[rgba(30,77,59,0.1)] font-semibold text-[#13221C]"
                          : "hover:bg-black/[0.04]"
                      } disabled:cursor-not-allowed disabled:opacity-45`}
                    >
                      <div className="flex min-w-0 items-center gap-2.5">
                        <span
                          className={`flex h-4 w-4 shrink-0 items-center justify-center rounded border transition ${
                            checked
                              ? "border-[#1E4D3B] bg-[#1E4D3B] text-white"
                              : "border-black/25 bg-white"
                          }`}
                        >
                          {checked && <Check className="h-3 w-3" />}
                        </span>
                        <div className="min-w-0">
                          <div className="truncate text-[var(--text-primary)]">
                            {opt.label}
                          </div>
                          {opt.subtitle && (
                            <div className="truncate text-[11px] font-normal text-[var(--text-muted)]">
                              {opt.subtitle}
                            </div>
                          )}
                        </div>
                      </div>
                      {opt.badge && (
                        <span
                          className={`shrink-0 rounded-full px-2 py-0.5 text-[10px] font-semibold ${
                            opt.badgeTone === "accent"
                              ? "bg-[#1E4D3B] text-white"
                              : opt.badgeTone === "red"
                                ? "bg-[var(--badge-red-bg)] text-[var(--badge-red-fg)]"
                                : "bg-black/[0.06] text-[var(--text-muted)]"
                          }`}
                        >
                          {opt.badge}
                        </span>
                      )}
                    </button>
                  );
                })}
            </div>

            {/* Chân popover: 1 hàng gọn — Bỏ chọn / Chọn tất cả / Áp dụng */}
            <div className="relative z-[5] mt-2.5 flex shrink-0 flex-nowrap items-center justify-between gap-2 border-t border-black/[0.07] pt-2.5">
              <div className="flex min-w-0 items-center gap-1 whitespace-nowrap">
                <button
                  type="button"
                  onClick={() => setDraftIds([])}
                  className="shrink-0 whitespace-nowrap rounded-full px-2 py-1 text-[11px] font-medium text-[var(--text-secondary)] transition hover:bg-black/[0.05]"
                >
                  Bỏ chọn
                </button>
                <button
                  type="button"
                  disabled={loading || options.length === 0}
                  onClick={selectAllVisible}
                  className="shrink-0 whitespace-nowrap rounded-full px-2 py-1 text-[11px] font-medium text-[#1E4D3B] transition hover:bg-[var(--accent-soft)] disabled:opacity-45"
                >
                  Chọn tất cả
                </button>
              </div>
              <button
                type="button"
                onClick={handleApply}
                className="btn-primary min-h-[30px] shrink-0 whitespace-nowrap px-3.5 py-1 text-xs"
              >
                Áp dụng{draftIds.length > 0 ? ` (${draftIds.length})` : ""}
              </button>
            </div>
          </div>,
          document.body
        )}
    </>
  );
}
