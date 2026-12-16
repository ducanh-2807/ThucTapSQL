import ViolationRecorderPanel from "../components/ViolationRecorderPanel";

/**
 * Tab Trực ban động (tự bật đúng ngày kíp trực cho HV trực ĐĐ & Cán bộ trực TĐ):
 * - Chỉ giữ duy nhất luồng Ghi nhận & Nhật ký kíp trực (Chấm cá nhân, Chấm nội vụ phòng và Nhật ký trong ngày).
 */
export default function DutyPage({ user, toast }) {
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
            Nghiệp vụ Trực ban trong ngày — Ghi nhận &amp; Nhật ký kíp trực
          </h2>
        </div>
      </section>

      <ViolationRecorderPanel
        user={user}
        toast={toast}
        capCham={capCham}
        maDaiDoiScope={scopeDaiDoi}
        allowCreate
        onlyMyTodayLog
        asDuty
      />
    </div>
  );
}
