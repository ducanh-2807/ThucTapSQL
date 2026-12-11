import { useCallback } from "react";
import { Calendar } from "lucide-react";
import { api } from "../api/client";
import SqlMultiFilterPopover from "./SqlMultiFilterPopover";

/**
 * Dropdown chọn 1 tuần (dùng cho Trang chủ HV, Xếp hạng ĐĐ/Lớp, Cảnh báo, Đánh giá, Cấu hình lệnh cấm tuần).
 */
export function SingleWeekSelect({
  weeks = [],
  value,
  onChange,
  disabled = false,
  className = "",
}) {
  return (
    <select
      value={value ?? ""}
      disabled={disabled}
      onChange={(e) => onChange?.(e.target.value ? Number(e.target.value) : null)}
      className={`glass-input min-h-[36px] w-auto py-1 text-xs ${className}`}
    >
      {weeks.map((w) => (
        <option key={w.MaTuan} value={w.MaTuan}>
          {w.TenTuan}
          {w.LaTuanHienTai ? " (Hiện tại)" : w.DaQua ? " (Đã qua)" : ""}
          {w.LoaiTuan === "CamTranhThu" ? " • Cấm toàn TĐ" : ""}
        </option>
      ))}
    </select>
  );
}

/**
 * Popover tích chọn 1 hoặc nhiều tuần (hoặc Bỏ chọn = Tất cả tuần) — gọi SQL @TuKhoa & gửi ds_ma_tuan xuống SQL Server.
 */
export function MultiWeekFilter({
  selectedWeekIds = [],
  currentWeekId = null,
  onChange,
}) {
  const fetchWeekOptions = useCallback(async (tuKhoa, signal) => {
    const rows = await api.getWeeks(
      { tu_khoa: tuKhoa || undefined },
      signal
    );
    return rows.map((w) => ({
      value: w.MaTuan,
      label: w.TenTuan,
      subtitle: w.LoaiTuan === "CamTranhThu" ? "Cấm toàn Tiểu đoàn" : undefined,
      badge: w.LaTuanHienTai ? "Hiện tại" : w.DaQua ? "Đã qua" : null,
      badgeTone: w.LaTuanHienTai ? "accent" : "neutral",
    }));
  }, []);

  return (
    <SqlMultiFilterPopover
      label="Tuần"
      emptyLabel="Tất cả tuần"
      icon={Calendar}
      selectedIds={selectedWeekIds}
      onApply={(ids) => onChange?.(ids)}
      fetchOptions={fetchWeekOptions}
      searchPlaceholder="Tìm tên tuần..."
      quickPreset={
        currentWeekId
          ? { label: "Chỉ tuần hiện tại", ids: [currentWeekId] }
          : null
      }
    />
  );
}
