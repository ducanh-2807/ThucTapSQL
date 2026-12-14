import { useEffect, useMemo, useState } from "react";
import {
  Calendar,
  ChevronLeft,
  ChevronRight,
  Lock,
  Search,
  Trash2,
  UserPlus,
} from "lucide-react";

const DAY_LABELS = [
  "Thứ 2",
  "Thứ 3",
  "Thứ 4",
  "Thứ 5",
  "Thứ 6",
  "Thứ 7",
  "Chủ Nhật",
];

function parseIsoDate(str) {
  if (!str) return new Date();
  const [y, m, d] = str.split("-").map(Number);
  return new Date(y, (m || 1) - 1, d || 1);
}

function toIsoDate(dt) {
  const y = dt.getFullYear();
  const m = String(dt.getMonth() + 1).padStart(2, "0");
  const d = String(dt.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

function formatShortVi(dt) {
  const d = String(dt.getDate()).padStart(2, "0");
  const m = String(dt.getMonth() + 1).padStart(2, "0");
  return `${d}/${m}`;
}

function getMondayOf(dt) {
  const copy = new Date(dt.getFullYear(), dt.getMonth(), dt.getDate());
  const day = copy.getDay();
  const diff = day === 0 ? -6 : 1 - day;
  copy.setDate(copy.getDate() + diff);
  return copy;
}

/**
 * Lịch trực ban khung 7 ngày (Thứ 2 -> Chủ Nhật) với tìm kiếm nhân sự 100% Server-Side.
 */
export default function WeeklyScheduleGrid({
  referenceToday,
  weekStart,
  onChangeWeekStart,
  schedules = [],
  scheduleSearch = "",
  onScheduleSearchChange,
  scheduleFilterSlot = null,
  candidates = [],
  candidateSearch = "",
  onCandidateSearchChange,
  candidateFilterSlot = null,
  loadingCandidates = false,
  highlightPersonId = null,
  canEdit = false,
  capTruc = "DaiDoi",
  onAssign,
  onClear,
  saving = false,
}) {
  const [activeDate, setActiveDate] = useState(null);
  const [inputScheduleSearch, setInputScheduleSearch] = useState(scheduleSearch);
  const [inputSearch, setInputSearch] = useState(candidateSearch);

  useEffect(() => {
    setInputScheduleSearch(scheduleSearch);
  }, [scheduleSearch]);

  useEffect(() => {
    if (!onScheduleSearchChange) return;
    const timer = window.setTimeout(() => {
      if (inputScheduleSearch !== scheduleSearch) {
        onScheduleSearchChange(inputScheduleSearch);
      }
    }, 280);
    return () => window.clearTimeout(timer);
  }, [inputScheduleSearch, scheduleSearch, onScheduleSearchChange]);

  useEffect(() => {
    setInputSearch(candidateSearch);
  }, [candidateSearch]);

  useEffect(() => {
    if (!onCandidateSearchChange) return;
    const timer = window.setTimeout(() => {
      if (inputSearch !== candidateSearch) {
        onCandidateSearchChange(inputSearch);
      }
    }, 280);
    return () => window.clearTimeout(timer);
  }, [inputSearch, candidateSearch, onCandidateSearchChange]);

  const mondayDate = useMemo(() => {
    if (weekStart) return parseIsoDate(weekStart);
    return getMondayOf(parseIsoDate(referenceToday));
  }, [weekStart, referenceToday]);

  const weekDays = useMemo(() => {
    return Array.from({ length: 7 }, (_, i) => {
      const dt = new Date(
        mondayDate.getFullYear(),
        mondayDate.getMonth(),
        mondayDate.getDate() + i
      );
      return {
        label: DAY_LABELS[i],
        iso: toIsoDate(dt),
        short: formatShortVi(dt),
      };
    });
  }, [mondayDate]);

  const scheduleByDate = useMemo(() => {
    const map = new Map();
    schedules.forEach((row) => {
      if (row.NgayTruc) map.set(row.NgayTruc.slice(0, 10), row);
    });
    return map;
  }, [schedules]);

  const shiftWeek = (deltaDays) => {
    const next = new Date(
      mondayDate.getFullYear(),
      mondayDate.getMonth(),
      mondayDate.getDate() + deltaDays
    );
    setActiveDate(null);
    onChangeWeekStart?.(toIsoDate(next));
  };

  const activeEntry = activeDate ? scheduleByDate.get(activeDate) : null;

  return (
    <div className="grid gap-4 xl:grid-cols-[minmax(0,1fr)_340px]">
      {/* Khung lịch 7 ngày */}
      <section className="lg-content-card p-4 sm:p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2.5">
            <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[var(--accent-soft)] text-[var(--accent)]">
              <Calendar className="h-4.5 w-4.5" />
            </span>
            <div>
              <h3 className="text-base font-bold text-[var(--text-primary)]">
                Lịch trực ban{" "}
                {capTruc === "TieuDoan" ? "cấp Tiểu đoàn" : "cấp Đại đội"}
              </h3>
              <p className="text-xs text-[var(--text-muted)] tabular-nums">
                Tuần {weekDays[0].short} – {weekDays[6].short}
              </p>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {scheduleFilterSlot}
            {onScheduleSearchChange && (
              <div className="relative w-52">
                <Search
                  aria-hidden="true"
                  className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                />
                <input
                  type="text"
                  value={inputScheduleSearch}
                  onChange={(e) => setInputScheduleSearch(e.target.value)}
                  placeholder="Tìm ca trực trên SQL..."
                  className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
                />
              </div>
            )}
            <button
              type="button"
              onClick={() => shiftWeek(-7)}
              className="btn-glass text-xs"
            >
              <ChevronLeft className="h-3.5 w-3.5" />
              <span>Tuần trước</span>
            </button>
            <button
              type="button"
              onClick={() => shiftWeek(7)}
              className="btn-glass text-xs"
            >
              <span>Tuần sau</span>
              <ChevronRight className="h-3.5 w-3.5" />
            </button>
          </div>
        </div>

        <div className="mt-4 grid gap-2.5 sm:grid-cols-2 lg:grid-cols-4 xl:grid-cols-7">
          {weekDays.map((day) => {
            const entry = scheduleByDate.get(day.iso);
            const isToday =
              entry?.LaHomNay || (referenceToday && day.iso === referenceToday);
            const isMine =
              Boolean(highlightPersonId) &&
              entry &&
              (entry.MaHV === highlightPersonId ||
                entry.MaCB === highlightPersonId);
            const isEditable =
              canEdit &&
              (entry
                ? Boolean(entry.CoTheChinhSua)
                : !referenceToday || day.iso >= referenceToday);
            const isSelected = activeDate === day.iso;

            return (
              <button
                key={day.iso}
                type="button"
                disabled={!isEditable}
                onClick={() => isEditable && setActiveDate(day.iso)}
                className={`flex min-h-[148px] flex-col justify-between rounded-2xl border p-3 text-left transition-all duration-200 ${
                  isSelected
                    ? "border-[var(--accent)] bg-[var(--accent-soft)] ring-2 ring-[var(--accent-ring)] shadow-[0_10px_24px_-10px_rgba(23,73,54,0.25)]"
                    : isToday || isMine
                      ? "border-[var(--duty-border)] bg-[linear-gradient(155deg,rgba(126,232,208,0.20),rgba(255,255,255,0.88))] shadow-[0_10px_28px_-10px_rgba(16,165,115,0.32),inset_0_1px_0_rgba(255,255,255,0.94)] hover:-translate-y-0.5"
                      : isEditable
                        ? "cursor-pointer border-black/[0.08] bg-white/95 shadow-[inset_0_1px_0_rgba(255,255,255,0.95)] hover:-translate-y-0.5 hover:border-[var(--accent-ring)] hover:bg-white hover:shadow-[0_10px_24px_-12px_rgba(15,48,36,0.18)]"
                        : "cursor-not-allowed border-black/[0.06] bg-black/[0.025] opacity-75"
                }`}
              >
                <div>
                  <div className="flex items-center justify-between gap-1">
                    <span className="text-xs font-bold text-[var(--text-primary)]">
                      {day.label}
                    </span>
                    {!isEditable && (
                      <Lock className="h-3.5 w-3.5 text-[var(--text-muted)]" />
                    )}
                  </div>
                  <div className="mt-0.5 flex flex-wrap items-center gap-1">
                    <span className="text-xs font-medium text-[var(--text-muted)] tabular-nums">
                      {day.short}
                    </span>
                    {isToday && (
                      <span className="rounded-full bg-[var(--accent)] px-1.5 py-0.5 text-[10px] font-bold text-white">
                        Hôm nay
                      </span>
                    )}
                    {isMine && (
                      <span className="rounded-full bg-[#0B6B49] px-1.5 py-0.5 text-[10px] font-bold text-white">
                        Ca của bạn
                      </span>
                    )}
                  </div>
                </div>

                <div className="mt-3">
                  {entry ? (
                    <>
                      <div className="text-[13px] leading-snug font-semibold text-[var(--text-primary)]">
                        {entry.TenNguoiTruc}
                      </div>
                      <div className="mt-0.5 text-[11px] text-[var(--text-secondary)]">
                        {entry.DonViNguoiTruc}
                      </div>
                      {entry.MaHV && (
                        <div className="mt-0.5 text-[10.5px] text-[var(--text-muted)] tabular-nums">
                          {entry.MaHV}
                        </div>
                      )}
                    </>
                  ) : (
                    <div className="text-xs italic text-[var(--text-muted)]">
                      {isEditable ? "Chưa phân công" : "Trống"}
                    </div>
                  )}
                </div>
              </button>
            );
          })}
        </div>
      </section>

      {/* Khung chọn nhanh 01 người trực bên cạnh (Server-side search) */}
      <aside className="lg-content-card flex flex-col p-4 sm:p-5">
        <div className="flex items-center justify-between gap-2">
          <div>
            <h4 className="text-sm font-bold text-[var(--text-primary)]">
              {activeDate
                ? `Phân công ngày ${formatShortVi(parseIsoDate(activeDate))}`
                : "Chọn 1 ngày để điều chỉnh"}
            </h4>
            <p className="mt-0.5 text-xs text-[var(--text-muted)]">
              {canEdit
                ? "Bấm vào ngày từ hôm nay trở đi để gán hoặc đổi người trực."
                : "Chế độ chỉ xem theo phân quyền hiện tại."}
            </p>
          </div>
          {activeDate && activeEntry && canEdit && (
            <button
              type="button"
              disabled={saving}
              onClick={() => onClear?.(activeDate)}
              title="Xóa ca trực ngày này"
              className="btn-glass px-2.5 text-xs text-[#A82020]"
            >
              <Trash2 className="h-3.5 w-3.5" />
            </button>
          )}
        </div>

        {activeDate && canEdit ? (
          <>
            {candidateFilterSlot && (
              <div className="mt-3 flex flex-wrap items-center gap-1.5">
                {candidateFilterSlot}
              </div>
            )}
            <div className="relative mt-3">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={inputSearch}
                onChange={(e) => setInputSearch(e.target.value)}
                placeholder="Tìm nhanh người trực trên máy chủ..."
                className="glass-input glass-input--with-icon"
              />
            </div>

            <div className="mt-3 max-h-[300px] space-y-1.5 overflow-y-auto pr-1">
              {loadingCandidates ? (
                <div className="rounded-xl border border-dashed border-black/10 py-6 text-center text-xs text-[var(--text-muted)]">
                  Đang tìm kiếm trên SQL Server...
                </div>
              ) : candidates.length === 0 ? (
                <div className="rounded-xl border border-dashed border-black/10 py-6 text-center text-xs text-[var(--text-muted)]">
                  Không tìm thấy nhân sự phù hợp.
                </div>
              ) : (
                candidates.map((person) => {
                  const id = person.MaHV || person.MaCB;
                  const isAssigned =
                    activeEntry &&
                    (activeEntry.MaHV === id || activeEntry.MaCB === id);
                  const absent =
                    capTruc === "DaiDoi" &&
                    person.TrangThai &&
                    person.TrangThai !== "Có mặt";

                  return (
                    <button
                      key={id}
                      type="button"
                      disabled={saving || absent}
                      onClick={() => onAssign?.(activeDate, person)}
                      className={`flex w-full items-center justify-between gap-2 rounded-xl border px-3 py-2 text-left transition ${
                        absent
                          ? "cursor-not-allowed border-black/5 bg-black/[0.025] opacity-60"
                          : isAssigned
                            ? "border-[var(--accent)] bg-[var(--accent-soft)]"
                            : "border-black/[0.07] bg-white hover:border-[var(--accent-ring)]"
                      }`}
                    >
                      <div className="min-w-0">
                        <div className="truncate text-xs font-semibold text-[var(--text-primary)]">
                          {person.CapBac ? `${person.CapBac} ` : ""}
                          {person.HoTen}
                          {person.MaHV && (
                            <span className="ml-1.5 font-normal text-[var(--text-muted)] tabular-nums">
                              • {person.MaHV}
                            </span>
                          )}
                        </div>
                        <div className="truncate text-[11px] text-[var(--text-muted)]">
                          {person.TenLCN ||
                            person.TenDonVi ||
                            person.ChucVu ||
                            ""}
                          {absent ? ` • Đang ${person.TrangThai}` : ""}
                        </div>
                      </div>

                      <UserPlus className="h-3.5 w-3.5 shrink-0 text-[var(--accent)]" />
                    </button>
                  );
                })
              )}
            </div>
          </>
        ) : (
          <div className="mt-6 flex flex-1 items-center justify-center rounded-2xl border border-dashed border-black/10 bg-black/[0.015] p-6 text-center text-xs leading-relaxed text-[var(--text-muted)]">
            {canEdit
              ? "Các ngày quá khứ được khóa tự động để bảo toàn vết kiểm toán kíp trực."
              : "Chỉ Chỉ huy Đại đội (lịch ĐĐ) hoặc Trợ lý Tiểu đoàn (lịch TĐ) mới có quyền điều chỉnh."}
          </div>
        )}
      </aside>
    </div>
  );
}
