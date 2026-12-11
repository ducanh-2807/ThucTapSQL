import { useCallback } from "react";
import { Building2, DoorOpen, GraduationCap, RotateCcw } from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import SqlMultiFilterPopover from "./SqlMultiFilterPopover";

/**
 * Cụm bộ lọc phân tầng Đại đội -> Lớp -> Phòng dùng 100% SQL Server:
 * - Tự động ẩn/hiện đúng cấp theo VaiTroThucTe (+ ngữ cảnh Trực ban).
 * - Đổi Đại đội -> tự reset Lớp & Phòng. Đổi Lớp -> tự reset Phòng.
 * - Khi mở Lớp hoặc Phòng, truyền danh sách cấp cha đã Áp dụng lên SQL Server.
 */
export default function CascadingUnitFilters({
  daiDoiIds = [],
  lcnIds = [],
  phongIds = [],
  onChangeFilters,
  onResetAll,
  hasExtraFilters = false,
  showCompany = true,
  showClass = true,
  showRoom = true,
  asDuty = false,
  showResetButton = true,
}) {
  const { user } = useAuth();
  const role = user?.VaiTroThucTe;
  const dutyCap = user?.CapTrucBanHomNay;

  const isBattalionScope =
    (asDuty && dutyCap === "TieuDoan") ||
    role === "ThuTruongTieuDoan" ||
    role === "TroLyTieuDoan";
  const isCompanyScope =
    !isBattalionScope &&
    ((asDuty && dutyCap === "DaiDoi") || role === "ChiHuyDaiDoi");
  const isClassScope = !isBattalionScope && !isCompanyScope && role === "LopTruong";

  const canShowCompany = showCompany && isBattalionScope;
  const canShowClass = showClass && (isBattalionScope || isCompanyScope);
  const canShowRoom = showRoom && (isBattalionScope || isCompanyScope || isClassScope);

  const daiDoiKey = daiDoiIds.join(",");
  const lcnKey = lcnIds.join(",");

  const fetchCompanies = useCallback(
    async (tuKhoa, signal) => {
      const rows = await api.getCompanies(
        { tu_khoa: tuKhoa || undefined, as_duty: asDuty ? 1 : undefined },
        signal
      );
      return rows.map((c) => ({
        value: c.MaDaiDoi,
        label: c.TenDaiDoi,
        badge: c.BiCam ? "Đang cấm" : null,
        badgeTone: c.BiCam ? "red" : "neutral",
      }));
    },
    [asDuty]
  );

  const fetchClasses = useCallback(
    async (tuKhoa, signal) => {
      const rows = await api.getClasses(
        {
          ds_ma_dai_doi: daiDoiKey || undefined,
          tu_khoa: tuKhoa || undefined,
          as_duty: asDuty ? 1 : undefined,
        },
        signal
      );
      return rows.map((cls) => ({
        value: cls.MaLCN,
        label: cls.TenLCN,
        subtitle: cls.TenDaiDoi || undefined,
      }));
    },
    [daiDoiKey, asDuty]
  );

  const fetchRooms = useCallback(
    async (tuKhoa, signal) => {
      const rows = await api.getRooms(
        {
          ds_ma_dai_doi: daiDoiKey || undefined,
          ds_ma_lcn: lcnKey || undefined,
          tu_khoa: tuKhoa || undefined,
          as_duty: asDuty ? 1 : undefined,
        },
        signal
      );
      return rows.map((room) => ({
        value: room.MaPhong,
        label: room.TenPhong,
        subtitle: room.LaPhongGhep
          ? `${room.TenDaiDoi || ""} • Phòng ghép`
          : room.TenDaiDoi || undefined,
      }));
    },
    [daiDoiKey, lcnKey, asDuty]
  );

  const handleApplyCompanies = (nextCompanies) => {
    onChangeFilters?.({
      daiDoiIds: nextCompanies,
      lcnIds: [],
      phongIds: [],
    });
  };

  const handleApplyClasses = (nextClasses) => {
    onChangeFilters?.({
      daiDoiIds,
      lcnIds: nextClasses,
      phongIds: [],
    });
  };

  const handleApplyRooms = (nextRooms) => {
    onChangeFilters?.({
      daiDoiIds,
      lcnIds,
      phongIds: nextRooms,
    });
  };

  const hasUnitSelection =
    (canShowCompany && daiDoiIds.length > 0) ||
    (canShowClass && lcnIds.length > 0) ||
    (canShowRoom && phongIds.length > 0);
  const canReset = hasUnitSelection || hasExtraFilters;

  if (!canShowCompany && !canShowClass && !canShowRoom && !canReset) {
    return null;
  }

  return (
    <div className="flex flex-wrap items-center gap-2">
      {canShowCompany && (
        <SqlMultiFilterPopover
          label="Đại đội"
          icon={Building2}
          selectedIds={daiDoiIds}
          onApply={handleApplyCompanies}
          fetchOptions={fetchCompanies}
          searchPlaceholder="Tìm tên Đại đội..."
        />
      )}

      {canShowClass && (
        <SqlMultiFilterPopover
          label="Lớp"
          icon={GraduationCap}
          selectedIds={lcnIds}
          onApply={handleApplyClasses}
          fetchOptions={fetchClasses}
          searchPlaceholder="Tìm tên lớp chuyên ngành..."
        />
      )}

      {canShowRoom && (
        <SqlMultiFilterPopover
          label="Phòng"
          icon={DoorOpen}
          selectedIds={phongIds}
          onApply={handleApplyRooms}
          fetchOptions={fetchRooms}
          searchPlaceholder="Tìm phòng hoặc tên học viên..."
        />
      )}

      {showResetButton && canReset && typeof onResetAll === "function" && (
        <button
          type="button"
          onClick={onResetAll}
          className="inline-flex min-h-[36px] items-center gap-1.5 rounded-full border border-black/10 bg-white/70 px-3 py-1.5 text-xs font-medium text-[var(--text-secondary)] transition hover:border-[var(--badge-red-border)] hover:bg-[var(--badge-red-bg)] hover:text-[var(--badge-red-fg)]"
        >
          <RotateCcw className="h-3.5 w-3.5" />
          <span>Xóa tất cả bộ lọc</span>
        </button>
      )}
    </div>
  );
}
