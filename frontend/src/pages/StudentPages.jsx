import { useCallback, useEffect, useState } from "react";
import { RefreshCw, Search, ShieldAlert, Trophy } from "lucide-react";
import { api } from "../api/client";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import StatusBadge from "../components/StatusBadge";
import StudentDetailDrawer from "../components/StudentDetailDrawer";

function formatDateTimeVi(iso) {
  if (!iso) return "";
  const dt = new Date(iso);
  if (Number.isNaN(dt.getTime())) return iso;
  return dt.toLocaleString("vi-VN", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

export function StudentHomePage({ user, weekId }) {
  const [profile, setProfile] = useState(null);
  const [penalties, setPenalties] = useState([]);
  const [violations, setViolations] = useState([]);

  useEffect(() => {
    if (!weekId || !user?.MaHV) return;
    const controller = new AbortController();
    api
      .getWeeklyProfile({ ma_tuan: weekId, ma_hv: user.MaHV }, controller.signal)
      .then(setProfile)
      .catch((err) => {
        if (err.name !== "AbortError") setProfile(null);
      });
    api
      .getPenalties(
        {
          ma_hv: user.MaHV,
          ma_tuan_hieu_luc: weekId,
          chi_lay_hieu_luc: true,
        },
        controller.signal
      )
      .then((list) => setPenalties(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setPenalties([]);
      });
    api
      .getPersonalViolations(
        { ma_tuan: weekId, ma_hv: user.MaHV },
        controller.signal
      )
      .then((list) => setViolations(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setViolations([]);
      });
    return () => controller.abort();
  }, [weekId, user?.MaHV]);

  const ratio = Math.min(100, Math.max(0, Number(profile?.TyLeSoVoiNguong || 0)));
  const rawRatio = Number(profile?.TyLeSoVoiNguong || 0);
  const badgeVariant = profile?.BiCam
    ? "red"
    : rawRatio >= 70
      ? "amber"
      : Number(profile?.TongDiemTruTuan || 0) > 0
        ? "yellow"
        : "green";

  const barColor =
    profile?.BiCam || rawRatio > 100
      ? "#C93535"
      : rawRatio >= 70
        ? "#D97706"
        : rawRatio > 0
          ? "#CA8A04"
          : "#109668";

  return (
    <div className="space-y-5">
      <section className="lg-content-card p-6">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="text-xs font-semibold tracking-wider text-[var(--text-muted)] uppercase">
              Trang chủ cá nhân • {profile?.TenTuan || "Tuần hiện tại"}
            </p>
            <h2 className="mt-1 text-2xl font-bold text-[var(--text-primary)]">
              {profile?.HoTen || user.HoTen}{" "}
              <span className="text-sm font-normal text-[var(--text-muted)] tabular-nums">
                • {user.MaHV}
              </span>
            </h2>
            <p className="mt-1 text-sm text-[var(--text-secondary)]">
              {profile?.CapBac || user.CapBac} •{" "}
              {profile?.TenDaiDoi || user.TenDaiDoi} •{" "}
              {profile?.TenLCN || user.TenLCN}
              {profile?.TenPhong ? ` • ${profile.TenPhong}` : ""}
            </p>
          </div>

          {profile && (
            <div className="flex flex-col items-end gap-1.5">
              <StatusBadge
                variant={badgeVariant}
                label={
                  profile.BiCam
                    ? "Nhãn Đỏ • Bị cấm tranh thủ"
                    : "Nhãn Xanh • Đủ điều kiện"
                }
              />
              <span className="text-xs text-[var(--text-muted)]">
                Quân số: <strong>{profile.TrangThai}</strong>
              </span>
            </div>
          )}
        </div>

        {profile && (
          <div className="mt-5 space-y-4">
            <div className="rounded-2xl border border-black/[0.07] bg-black/[0.02] p-4">
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                <span className="font-semibold text-[var(--text-secondary)]">
                  Điểm trừ quy đổi / Ngưỡng cấm Đại đội (Hệ số{" "}
                  {profile.HeSoNoiBoDaiDoi}x)
                </span>
                <span className="font-bold text-[var(--text-primary)] tabular-nums">
                  {profile.TongDiemTruTuan} / {profile.NguongDiemCamTranhThu}{" "}
                  điểm ({profile.TyLeSoVoiNguong}%)
                </span>
              </div>
              <div className="mt-2.5 h-3 w-full overflow-hidden rounded-full bg-black/[0.08]">
                <div
                  className="h-full rounded-full transition-all duration-500"
                  style={{ width: `${ratio}%`, backgroundColor: barColor }}
                />
              </div>
              <p className="mt-2.5 text-sm text-[var(--text-primary)]">
                <span className="text-xs font-semibold text-[var(--text-muted)] uppercase">
                  Lý do đánh giá:{" "}
                </span>
                <strong>{profile.LyDoCam || "Đủ điều kiện tranh thủ"}</strong>
              </p>
            </div>
          </div>
        )}
      </section>

      <div className="grid gap-5 lg:grid-cols-2">
        <section className="lg-content-card p-5">
          <div className="flex items-center gap-2">
            <ShieldAlert className="h-4.5 w-4.5 text-[#A82020]" />
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              Án phạt còn hiệu lực ({penalties.length})
            </h3>
          </div>
          {penalties.length === 0 ? (
            <p className="mt-3 text-sm text-[var(--text-muted)]">
              Hiện không có án phạt cấm tranh thủ nào đang hiệu lực.
            </p>
          ) : (
            <div className="mt-3 space-y-2">
              {penalties.map((ap, idx) => (
                <div
                  key={idx}
                  className="rounded-2xl border border-[var(--badge-red-border)] bg-[var(--badge-red-bg)] p-3.5 text-xs"
                >
                  <div className="font-bold text-[var(--badge-red-fg)]">
                    {ap.LyDo}
                  </div>
                  <div className="mt-1 text-[var(--text-secondary)]">
                    Hiệu lực: {ap.TenTuTuan} → {ap.TenDenTuan} ({ap.SoTuanCam}{" "}
                    tuần)
                  </div>
                  <div className="mt-0.5 text-[var(--text-muted)]">
                    Nguồn gốc: {ap.TenLoiGoc} • Người nhập: {ap.TenNguoiNhap}
                  </div>
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="lg-content-card p-5">
          <h3 className="text-base font-bold text-[var(--text-primary)]">
            Lỗi phát sinh trong tuần ({violations.length})
          </h3>
          {violations.length === 0 ? (
            <p className="mt-3 text-sm text-[var(--text-muted)]">
              Tuần này chưa phát sinh vi phạm nào.
            </p>
          ) : (
            <div className="mt-3 max-h-[300px] space-y-2 overflow-y-auto pr-1">
              {violations.map((vp, idx) => (
                <div
                  key={idx}
                  className="flex items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-3.5 py-2.5 text-xs"
                >
                  <div>
                    <div className="font-semibold text-[var(--text-primary)]">
                      {vp.TenLoi}
                    </div>
                    <div className="text-[var(--text-muted)]">
                      {formatDateTimeVi(vp.ThoiGianViPham)} • {vp.TenCapCham} •{" "}
                      {vp.TenNguoiGhiNhan}
                    </div>
                  </div>
                  <div className="text-right font-bold text-[#A82020] tabular-nums">
                    -{vp.DiemTruQuyDoi}đ
                  </div>
                </div>
              ))}
            </div>
          )}
        </section>
      </div>
    </div>
  );
}

export function StudentViolationsPage({ user, weekId }) {
  const [scope, setScope] = useState("week"); // 'week' | 'all'
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [rows, setRows] = useState([]);

  useEffect(() => {
    if (!user?.MaHV) return;
    const controller = new AbortController();
    api
      .getPersonalViolations(
        {
          ma_tuan: scope === "week" ? weekId : null,
          ma_hv: user.MaHV,
          tu_khoa: tuKhoa || null,
        },
        controller.signal
      )
      .then((list) => setRows(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setRows([]);
      });
    return () => controller.abort();
  }, [user?.MaHV, weekId, scope, tuKhoa]);

  return (
    <section className="lg-content-card p-5 sm:p-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-lg font-bold text-[var(--text-primary)]">
            Chi tiết lỗi cá nhân
          </h2>
          <p className="text-xs text-[var(--text-muted)]">
            Hiển thị đầy đủ điểm gốc, điểm quy đổi theo hệ số Đại đội và người ghi nhận.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="relative w-56">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Tìm tên lỗi, ghi chú..."
              className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
            />
          </div>
          <button
            type="button"
            onClick={() => setScope("week")}
            className={
              scope === "week" ? "btn-primary text-xs" : "btn-glass text-xs"
            }
          >
            Tuần đang chọn
          </button>
          <button
            type="button"
            onClick={() => setScope("all")}
            className={
              scope === "all" ? "btn-primary text-xs" : "btn-glass text-xs"
            }
          >
            Tất cả các tuần
          </button>
        </div>
      </div>

      <div className="mt-4 overflow-x-auto">
        {rows.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-black/10 py-10 text-center text-sm text-[var(--text-muted)]">
            Không có lỗi vi phạm nào trong phạm vi đã chọn.
          </div>
        ) : (
          <table className="w-full min-w-[820px] text-left text-xs">
            <thead>
              <tr className="border-b border-black/10 text-[var(--text-muted)]">
                <th className="py-2.5 pr-3">STT</th>
                <th className="py-2.5 pr-3">Thời gian</th>
                <th className="py-2.5 pr-3">Tuần</th>
                <th className="py-2.5 pr-3">Tên lỗi</th>
                <th className="py-2.5 pr-3">Cấp chấm</th>
                <th className="py-2.5 pr-3 text-right">Điểm gốc</th>
                <th className="py-2.5 pr-3 text-right">Điểm quy đổi</th>
                <th className="py-2.5 pr-3">Người ghi nhận</th>
                <th className="py-2.5">Ghi chú</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-black/[0.06]">
              {rows.map((vp, idx) => (
                <tr key={idx} className="hover:bg-black/[0.015]">
                  <td className="py-2.5 pr-3 text-[var(--text-muted)] tabular-nums">
                    {idx + 1}
                  </td>
                  <td className="py-2.5 pr-3 whitespace-nowrap text-[var(--text-secondary)] tabular-nums">
                    {formatDateTimeVi(vp.ThoiGianViPham)}
                  </td>
                  <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                    {vp.TenTuan}
                  </td>
                  <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                    {vp.TenLoi}
                    {vp.LaLoiLon && (
                      <span className="ml-2 status-badge status-badge--red">
                        Lỗi lớn
                      </span>
                    )}
                  </td>
                  <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                    {vp.TenCapCham}
                  </td>
                  <td className="py-2.5 pr-3 text-right text-[var(--text-secondary)] tabular-nums">
                    -{vp.DiemTruGoc}
                  </td>
                  <td className="py-2.5 pr-3 text-right font-bold text-[#A82020] tabular-nums">
                    -{vp.DiemTruQuyDoi}
                  </td>
                  <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                    {vp.TenNguoiGhiNhan}
                  </td>
                  <td className="py-2.5 text-[var(--text-muted)]">
                    {vp.GhiChu || "—"}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </section>
  );
}

export function ClassRankingView({
  weekId,
  maDaiDoi = null,
  canSync = false,
  toast,
  title = "Thống kê thi đua các Lớp trong Đại đội",
}) {
  const [rows, setRows] = useState([]);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [syncing, setSyncing] = useState(false);

  const loadRanking = useCallback(
    async (signal) => {
      if (!weekId) return;
      try {
        const list = await api.getClassRanking(
          { ma_tuan: weekId, ma_dai_doi: maDaiDoi, tu_khoa: tuKhoa || null },
          undefined,
          signal
        );
        setRows(list || []);
      } catch (err) {
        if (err.name !== "AbortError") setRows([]);
      }
    },
    [weekId, maDaiDoi, tuKhoa]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadRanking(controller.signal);
    return () => controller.abort();
  }, [loadRanking]);

  const handleSync = async () => {
    if (!weekId) return;
    setSyncing(true);
    try {
      const res = await api.syncStats(weekId);
      toast?.success(res.message);
      await loadRanking();
    } catch (err) {
      toast?.error(err.message);
    } finally {
      setSyncing(false);
    }
  };

  return (
    <section className="lg-content-card p-5 sm:p-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[var(--accent-soft)] text-[var(--accent)]">
            <Trophy className="h-4.5 w-4.5" />
          </span>
          <div>
            <h2 className="text-base font-bold text-[var(--text-primary)]">
              {title}
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              Xếp hạng theo điểm trung bình quy đổi nội bộ Đại đội (thấp nhất xếp hạng 1).
            </p>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="relative w-56">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Tìm tên lớp, Đại đội..."
              className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
            />
          </div>

          {canSync && (
            <button
              type="button"
              disabled={syncing}
              onClick={handleSync}
              className="btn-glass text-xs"
            >
              <RefreshCw
                className={`h-3.5 w-3.5 ${syncing ? "animate-spin" : ""}`}
              />
              <span>
                {syncing ? "Đang đồng bộ..." : "Đồng bộ thống kê tuần"}
              </span>
            </button>
          )}
        </div>
      </div>

      <div className="mt-4 overflow-x-auto">
        {rows.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-sm text-[var(--text-muted)]">
            Chưa có số liệu xếp hạng lớp phù hợp.
          </div>
        ) : (
          <table className="w-full min-w-[680px] text-left text-xs">
            <thead>
              <tr className="border-b border-black/10 text-[var(--text-muted)]">
                <th className="py-2.5 pr-3">Hạng ĐĐ</th>
                <th className="py-2.5 pr-3">Lớp chuyên ngành</th>
                <th className="py-2.5 pr-3">Đại đội</th>
                <th className="py-2.5 pr-3 text-right">Quân số</th>
                <th className="py-2.5 pr-3 text-right">Điểm ĐĐ</th>
                <th className="py-2.5 pr-3 text-right">Điểm TĐ (quy đổi)</th>
                <th className="py-2.5 pr-3 text-right">Tổng điểm trừ</th>
                <th className="py-2.5 text-right">Điểm TB</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-black/[0.06]">
              {rows.map((r, idx) => (
                <tr key={idx} className="hover:bg-black/[0.015]">
                  <td className="py-2.5 pr-3">
                    <span className="status-badge status-badge--green tabular-nums">
                      Hạng {r.XepHangTrongDaiDoi}
                    </span>
                  </td>
                  <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                    {r.TenLCN}
                  </td>
                  <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                    {r.TenDaiDoi}
                  </td>
                  <td className="py-2.5 pr-3 text-right tabular-nums">
                    {r.QuanSoThoiDiem}
                  </td>
                  <td className="py-2.5 pr-3 text-right tabular-nums">
                    {r.TongDiemTruCapDaiDoi}
                  </td>
                  <td className="py-2.5 pr-3 text-right tabular-nums">
                    {r.TongDiemTruCapTieuDoan}
                  </td>
                  <td className="py-2.5 pr-3 text-right font-semibold text-[#A82020] tabular-nums">
                    {r.TongDiemTru}
                  </td>
                  <td className="py-2.5 text-right font-bold text-[var(--text-primary)] tabular-nums">
                    {r.DiemTrungBinh}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </section>
  );
}

export function ClassViolationsMonitorPage({ user, weekId }) {
  const [rows, setRows] = useState([]);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [selectedHv, setSelectedHv] = useState(null);

  useEffect(() => {
    if (!weekId || !user?.MaLCN) return;
    const controller = new AbortController();
    api
      .getLeaveEvaluation(
        { ma_tuan: weekId, ma_lcn: user.MaLCN, tu_khoa: tuKhoa || null },
        controller.signal
      )
      .then((list) => setRows(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setRows([]);
      });
    return () => controller.abort();
  }, [weekId, user?.MaLCN, tuKhoa]);

  return (
    <>
      <section className="lg-content-card p-5 sm:p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-lg font-bold text-[var(--text-primary)]">
              Vi phạm thành viên lớp ({user?.TenLCN})
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              Tìm kiếm trực tiếp trên SQL Server; bấm vào từng học viên để mở ngăn chi tiết lỗi tuần và án phạt.
            </p>
          </div>
          <div className="relative w-full sm:w-72">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Tìm học viên trên SQL..."
              className="glass-input glass-input--with-icon"
            />
          </div>
        </div>

        <div className="mt-4 space-y-2">
          {rows.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
              Không có thành viên nào khớp từ khóa.
            </div>
          ) : (
            rows.map((hv) => (
              <button
                key={hv.MaHV}
                type="button"
                onClick={() => setSelectedHv(hv.MaHV)}
                className="flex w-full flex-wrap items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-4 py-3 text-left transition hover:border-[var(--accent-ring)] hover:bg-[#FAFDFB]"
              >
                <div>
                  <div className="text-sm font-semibold text-[var(--text-primary)]">
                    {hv.HoTen}
                    <span className="ml-1.5 text-xs font-normal text-[var(--text-muted)] tabular-nums">
                      • {hv.MaHV}
                    </span>
                  </div>
                  <div className="mt-0.5 text-xs text-[var(--text-muted)]">
                    {hv.SoLoiTrongTuan} lỗi • {hv.TongDiemTruTuan}/
                    {hv.NguongDiemCam} điểm • {hv.LyDoChiTiet}
                  </div>
                </div>
                <StatusBadge
                  variant={hv.BiCam ? "red" : "green"}
                  label={hv.NhanDanhGia}
                />
              </button>
            ))
          )}
        </div>
      </section>

      <StudentDetailDrawer
        maHv={selectedHv}
        maTuan={weekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}
