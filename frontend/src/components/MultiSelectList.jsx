import { useEffect, useMemo, useRef, useState } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { Check, Lock, Search } from "lucide-react";

gsap.registerPlugin(useGSAP);

/**
 * Danh sách tích chọn nhiều 100% Server-Side Search/Filter:
 * - Không tự dùng items.filter() ở JavaScript
 * - Ô tìm kiếm truyền controlled searchValue/onSearchChange kèm debounce 280ms
 * - Giữ nguyên các selectedIds đã chọn trước đó khi đổi từ khóa/bộ lọc
 * - Nút "Chọn tất cả đang hiển thị" chỉ cộng thêm các mục khả dụng đang trả về từ SQL
 */
export default function MultiSelectList({
  title,
  subtitle,
  items = [],
  selectedIds = [],
  onChangeSelection,
  onToggleItem,
  onSelectVisibleItems,
  getKey = (item) => item.id,
  isDisabled = () => false,
  getDisabledReason = () => "Không đủ thẩm quyền thao tác",
  searchValue = "",
  onSearchChange,
  loading = false,
  filterControls = null,
  renderItem,
  searchPlaceholder = "Tìm trên máy chủ theo tên, mã, lớp...",
  emptyText = "Không có dữ liệu phù hợp.",
  headerActions = null,
  maxHeightClass = "max-h-[430px]",
}) {
  const [inputValue, setInputValue] = useState(searchValue);
  const listRef = useRef(null);

  useEffect(() => {
    setInputValue(searchValue);
  }, [searchValue]);

  useEffect(() => {
    if (!onSearchChange) return;
    const timer = window.setTimeout(() => {
      if (inputValue !== searchValue) {
        onSearchChange(inputValue);
      }
    }, 280);
    return () => window.clearTimeout(timer);
  }, [inputValue, searchValue, onSearchChange]);

  const selectedSet = useMemo(() => new Set(selectedIds), [selectedIds]);

  const selectableKeys = useMemo(() => {
    const keys = [];
    for (const item of items) {
      if (!isDisabled(item)) {
        keys.push(getKey(item));
      }
    }
    return keys;
  }, [items, isDisabled, getKey]);

  useGSAP(
    () => {
      const prefersReduced = window.matchMedia(
        "(prefers-reduced-motion: reduce)"
      ).matches;
      if (prefersReduced || !listRef.current) return;

      const rows = listRef.current.querySelectorAll(".ms-row");
      if (rows.length === 0) return;

      gsap.fromTo(
        rows,
        { autoAlpha: 0, y: 8 },
        {
          autoAlpha: 1,
          y: 0,
          duration: 0.24,
          stagger: Math.min(0.025, 0.4 / Math.max(rows.length, 1)),
          ease: "power2.out",
          clearProps: "transform",
        }
      );
    },
    { scope: listRef, dependencies: [items] }
  );

  const animateBounce = (rowEl) => {
    const prefersReduced = window.matchMedia(
      "(prefers-reduced-motion: reduce)"
    ).matches;
    if (prefersReduced || !rowEl) return;

    gsap.fromTo(
      rowEl,
      { scale: 0.985 },
      {
        scale: 1,
        duration: 0.26,
        ease: "back.out(2.2)",
        clearProps: "transform",
      }
    );
  };

  const toggleItem = (item, e) => {
    if (isDisabled(item)) return;
    const key = getKey(item);
    const next = new Set(selectedSet);
    const willSelect = !next.has(key);
    if (willSelect) next.add(key);
    else next.delete(key);

    if (e?.currentTarget) {
      animateBounce(e.currentTarget);
    }
    onToggleItem?.(item, willSelect);
    onChangeSelection(Array.from(next));
  };

  const handleSelectAllVisible = () => {
    const next = new Set(selectedSet);
    const addedItems = [];
    for (const item of items) {
      if (!isDisabled(item)) {
        const key = getKey(item);
        if (!next.has(key)) {
          next.add(key);
          addedItems.push(item);
        }
      }
    }
    if (addedItems.length > 0) {
      onSelectVisibleItems?.(addedItems);
    }
    onChangeSelection(Array.from(next));
  };

  const handleClearVisibleOrAll = () => {
    if (!searchValue.trim()) {
      onChangeSelection([]);
      return;
    }
    const visibleSet = new Set(selectableKeys);
    onChangeSelection(selectedIds.filter((id) => !visibleSet.has(id)));
  };

  return (
    <section className="lg-content-card flex flex-col overflow-hidden p-4 sm:p-5">
      {/* Header & Inline Actions */}
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              {title}
            </h3>
            <span className="rounded-full bg-[var(--accent-soft)] px-2.5 py-0.5 text-xs font-semibold text-[var(--accent)] tabular-nums">
              Đã chọn {selectedIds.length}
            </span>
            {selectedIds.length > 0 && (
              <button
                type="button"
                onClick={() => onChangeSelection([])}
                className="text-xs font-medium text-[var(--text-muted)] underline hover:text-[#A82020]"
              >
                Xóa hết chọn
              </button>
            )}
          </div>
          {subtitle && (
            <p className="mt-0.5 text-xs text-[var(--text-muted)]">
              {subtitle}
            </p>
          )}
        </div>

        {headerActions && (
          <div className="flex flex-wrap items-center gap-2">
            {headerActions}
          </div>
        )}
      </div>

      {/* Server-Side Search & Filter Controls */}
      <div className="mt-3.5 flex flex-wrap items-center gap-2">
        {onSearchChange && (
          <div className="relative min-w-[200px] flex-1">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={inputValue}
              onChange={(e) => setInputValue(e.target.value)}
              placeholder={searchPlaceholder}
              className="glass-input glass-input--with-icon"
            />
          </div>
        )}

        {filterControls}

        <button
          type="button"
          onClick={handleSelectAllVisible}
          disabled={selectableKeys.length === 0}
          className="btn-glass text-xs"
        >
          Chọn tất cả đang hiển thị ({selectableKeys.length})
        </button>

        <button
          type="button"
          onClick={handleClearVisibleOrAll}
          disabled={selectedIds.length === 0}
          className="btn-glass text-xs"
        >
          {searchValue.trim() ? "Bỏ chọn đang hiện" : "Bỏ chọn"}
        </button>
      </div>

      {/* Scrollable Items */}
      <div
        ref={listRef}
        className={`mt-3 space-y-1.5 overflow-y-auto pr-1 ${maxHeightClass}`}
      >
        {loading ? (
          <div className="rounded-2xl border border-dashed border-black/10 bg-black/[0.015] py-8 text-center text-xs text-[var(--text-muted)]">
            Đang truy vấn dữ liệu từ SQL Server...
          </div>
        ) : items.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-black/10 bg-black/[0.015] py-8 text-center text-sm text-[var(--text-muted)]">
            {emptyText}
          </div>
        ) : (
          items.map((item) => {
            const key = getKey(item);
            const checked = selectedSet.has(key);
            const disabled = isDisabled(item);
            const reason = disabled ? getDisabledReason(item) : "";

            return (
              <div
                key={key}
                role="checkbox"
                aria-checked={checked}
                aria-disabled={disabled}
                tabIndex={disabled ? -1 : 0}
                title={disabled ? reason : undefined}
                onClick={(e) => toggleItem(item, e)}
                onKeyDown={(e) => {
                  if (e.key === " " || e.key === "Enter") {
                    e.preventDefault();
                    toggleItem(item, e);
                  }
                }}
                className={`ms-row flex items-center gap-3 rounded-2xl border px-3.5 py-2.5 transition-colors duration-150 ${
                  disabled
                    ? "cursor-not-allowed border-black/5 bg-black/[0.025] opacity-65"
                    : checked
                      ? "cursor-pointer border-[var(--accent-ring)] bg-[var(--accent-soft)]"
                      : "cursor-pointer border-black/[0.07] bg-white hover:border-[var(--accent-ring)] hover:bg-[#FAFDFB]"
                }`}
              >
                <span
                  className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-md border transition ${
                    disabled
                      ? "border-black/15 bg-black/5 text-[var(--text-muted)]"
                      : checked
                        ? "border-[var(--accent)] bg-[var(--accent)] text-white"
                        : "border-black/20 bg-white"
                  }`}
                >
                  {disabled ? (
                    <Lock className="h-3 w-3" />
                  ) : checked ? (
                    <Check className="h-3.5 w-3.5 stroke-[2.6]" />
                  ) : null}
                </span>

                <div className="min-w-0 flex-1">
                  {renderItem ? (
                    renderItem(item, { checked, disabled, reason })
                  ) : (
                    <div className="text-sm font-medium text-[var(--text-primary)]">
                      {String(key)}
                    </div>
                  )}
                </div>
              </div>
            );
          })
        )}
      </div>
    </section>
  );
}
