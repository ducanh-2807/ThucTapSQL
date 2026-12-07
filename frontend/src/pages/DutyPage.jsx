import { useState } from "react";
import { AlertTriangle, BarChart3, ClipboardCheck } from "lucide-react";
import ViolationRecorderPanel from "../components/ViolationRecorderPanel";
import {
  CompanyRankingView,
  WarningsListView,
} from "../components/StatsViews";
import { ClassRankingView } from "./StudentPages";

/**
 * Tab Trực ban động (tự bật đúng ngày kíp trực cho HV trực ĐĐ & Cán bộ trực TĐ):
 * - Tab 1: Ghi nhận, Sửa, Xóa lỗi trong kíp trực (Cá nhân + Phòng + Nhật ký kíp trực hôm nay)
 * - Tab 2: Thống kê lỗi (Đại đội hoặc Tiểu đoàn)
 * - Tab 3: Bảng cảnh báo 04 mức (Đỏ / Cam / Vàng / Xanh)
 */
export default function DutyPage({ user, weekId, toast }) {
  const [subTab, setSubTab] = useState("record");
  const isBattalionDuty = user.CapTrucBanHomNay === "TieuDoan";
  const capCham = isBattalionDuty ? "TieuDoan" : "DaiDoi";
  const scopeDaiDoi = isBattalionDuty ? null : user.MaDaiDoi;

  return (
    <div className="space-y-4">
      <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4 sm:p-5">
        <div>
          <span className="status-badge status-badge--green">
            {isBattalionDuty
              ? `Kíp trực ban Tiểu đoàn • ${user.NgayLamViec}`
              : `Kíp trực ban ${user.TenDaiDoi} • ${user.NgayLamViec}`}
          </span>
          <h2 className="mt-2 text-lg font-bold text-[var(--text-primary)]">
            Nghiệp vụ Trực ban trong ngày
          </h2>
        </div>

        <div className="flex flex-wrap gap-2">
          <button
            type="button"
            onClick={() => setSubTab("record")}
            className={subTab === "record" ? "btn-primary text-xs" : "btn-glass text-xs"}
          >
            <ClipboardCheck className="h-3.5 w-3.5" />
            <span>Ghi nhận &amp; Nhật ký kíp trực</span>
          </button>
          <button
            type="button"
            onClick={() => setSubTab("stats")}
            className={subTab === "stats" ? "btn-primary text-xs" : "btn-glass text-xs"}
          >
            <BarChart3 className="h-3.5 w-3.5" />
            <span>Thống kê lỗi</span>
          </button>
          <button
            type="button"
            onClick={() => setSubTab("warnings")}
            className={subTab === "warnings" ? "btn-primary text-xs" : "btn-glass text-xs"}
          >
            <AlertTriangle className="h-3.5 w-3.5" />
            <span>Cảnh báo 04 mức</span>
          </button>
        </div>
      </section>

      {subTab === "record" && (
        <ViolationRecorderPanel
          user={user}
          weekId={weekId}
          toast={toast}
          capCham={capCham}
          maDaiDoiScope={scopeDaiDoi}
          allowCreate
          onlyMyTodayLog
          asDuty
        />
      )}

      {subTab === "stats" && (
        <div className="space-y-5">
          {isBattalionDuty ? (
            <>
              <CompanyRankingView
                weekId={weekId}
                canSync={user.VaiTroThucTe === "TroLyTieuDoan"}
                toast={toast}
              />
              <ClassRankingView
                weekId={weekId}
                title="Thống kê thi đua các Lớp toàn Tiểu đoàn"
              />
            </>
          ) : (
            <ClassRankingView
              weekId={weekId}
              maDaiDoi={user.MaDaiDoi}
              title={`Thống kê thi đua các Lớp (${user.TenDaiDoi})`}
            />
          )}
        </div>
      )}

      {subTab === "warnings" && (
        <WarningsListView
          weekId={weekId}
          maDaiDoi={scopeDaiDoi}
          title={
            isBattalionDuty
              ? "Bảng cảnh báo 04 mức toàn Tiểu đoàn"
              : `Bảng cảnh báo 04 mức (${user.TenDaiDoi})`
          }
        />
      )}
    </div>
  );
}
