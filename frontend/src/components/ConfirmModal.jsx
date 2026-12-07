import { AlertTriangle, ShieldAlert } from "lucide-react";
import GlassModal from "./GlassModal";

/**
 * Hộp thoại xác nhận kính lỏng liệt kê rõ danh sách đối tượng sắp thao tác
 * cho các lệnh hàng loạt nhạy cảm (Án phạt, Cấm ĐĐ, Khóa/Reset TK, Xóa nhiều lỗi).
 */
export default function ConfirmModal({
  open,
  onClose,
  onConfirm,
  title = "Xác nhận thao tác hàng loạt",
  description,
  targets = [],
  confirmLabel = "Xác nhận thực hiện",
  cancelLabel = "Hủy bỏ",
  tone = "primary",
  loading = false,
  children,
}) {
  const isDanger = tone === "danger";

  return (
    <GlassModal
      open={open}
      onClose={loading ? undefined : onClose}
      title={title}
      subtitle={description}
      maxWidth="max-w-xl"
      footer={
        <>
          <button
            type="button"
            className="btn-glass"
            onClick={onClose}
            disabled={loading}
          >
            {cancelLabel}
          </button>
          <button
            type="button"
            className={isDanger ? "btn-danger" : "btn-primary"}
            onClick={onConfirm}
            disabled={loading}
          >
            {loading ? "Đang xử lý..." : confirmLabel}
          </button>
        </>
      }
    >
      <div className="space-y-3">
        <div
          className={`flex items-start gap-2.5 rounded-2xl border px-3.5 py-2.5 text-xs leading-relaxed ${
            isDanger
              ? "border-[var(--badge-red-border)] bg-[var(--badge-red-bg)] text-[var(--badge-red-fg)]"
              : "border-[var(--badge-amber-border)] bg-[var(--badge-amber-bg)] text-[var(--badge-amber-fg)]"
          }`}
        >
          {isDanger ? (
            <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0" />
          ) : (
            <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
          )}
          <span>
            Thao tác được thực thi theo nguyên tắc toàn vẹn giao dịch: nếu bất kỳ
            mục nào không hợp lệ, toàn bộ lô sẽ được hoàn nguyên nguyên trạng.
          </span>
        </div>

        {children}

        {targets.length > 0 && (
          <div>
            <div className="mb-1.5 flex items-center justify-between text-xs font-semibold text-[var(--text-secondary)]">
              <span>Danh sách đối tượng áp dụng</span>
              <span className="tabular-nums">{targets.length} mục</span>
            </div>
            <ul className="max-h-56 space-y-1.5 overflow-y-auto rounded-2xl border border-black/10 bg-white/75 p-2.5">
              {targets.map((item, index) => (
                <li
                  key={item.id ?? index}
                  className="flex items-center justify-between gap-3 rounded-xl bg-white/90 px-3 py-2 text-sm shadow-xs"
                >
                  <span className="font-medium text-[var(--text-primary)]">
                    {item.title}
                  </span>
                  {item.subtitle && (
                    <span className="text-xs text-[var(--text-muted)]">
                      {item.subtitle}
                    </span>
                  )}
                </li>
              ))}
            </ul>
          </div>
        )}
      </div>
    </GlassModal>
  );
}
