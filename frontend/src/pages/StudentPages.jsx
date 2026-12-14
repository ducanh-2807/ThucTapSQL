import { useCallback, useEffect, useRef, useState } from "react";
import { RefreshCw, RotateCcw, Search, ShieldAlert, Trophy } from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import AnimatedNumber from "../components/AnimatedNumber";
import CascadingUnitFilters from "../components/CascadingUnitFilters";
import StatusBadge from "../components/StatusBadge";
import StudentDetailDrawer from "../components/StudentDetailDrawer";
import { MultiWeekFilter, SingleWeekSelect } from "../components/WeekFilters";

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

export function StudentHomePage({ user }) {
  const { weeks, currentWeekId } = useAuth();
  const [selectedWeekId, setSelectedWeekId] = useState(currentWeekId);
  const [profile, setProfile] = useState(null);
  const [penalties, setPenalties] = useState([]);
  const [violations, setViolations] = useState([]);

  useEffect(() => {
    if (!selectedWeekId && currentWeekId) {
      setSelectedWeekId(currentWeekId);
    }
  }, [selectedWeekId, currentWeekId]);

  const maHv = user?.MaHV || null;

  useEffect(() => {
    if (!selectedWeekId || !maHv) return;
    const controller = new AbortController();
    api
      .getWeeklyProfile(
        { ma_tuan: selectedWeekId, ma_hv: maHv },
        controller.signal
      )
      .then(setProfile)
      .catch((err) => {
        if (err.name !== "AbortError") setProfile(null);
      });
    api
      .getPenalties(
        {
          ma_hv: maHv,
          ma_tuan_hieu_luc: selectedWeekId,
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
        { ma_tuan: selectedWeekId, ma_hv: maHv },
        controller.signal
      )
      .then((list) => setViolations(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setViolations([]);
      });
    return () => controller.abort();
  }, [selectedWeekId, maHv]);

  const ratio = Math.min(
    100,
    Math.max(0, Number(profile?.TyLeSoVoiNguong || 0))
  );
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
              Trang chủ cá nhân • {profile?.TenTuan || "Tuần công tác"}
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

          <div className="flex flex-wrap items-center gap-3">
            <SingleWeekSelect
              weeks={weeks}
              value={selectedWeekId}
              onChange={setSelectedWeekId}
            />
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
        </div>

        {profile && (
          <div className="mt-5 space-y-4">
            <div className="kpi-tile p-4">
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                <span className="font-semibold text-[var(--text-secondary)]">
                  Điểm trừ quy đổi / Ngưỡng cấm Đại đội (Hệ số{" "}
                  {profile.HeSoNoiBoDaiDoi}x)
                </span>
                <span className="font-bold text-[var(--text-primary)] tabular-nums">
                  <AnimatedNumber value={profile.TongDiemTruTuan} decimals={1} />{" "}
                  / {profile.NguongDiemCamTranhThu} điểm (
                  <AnimatedNumber
                    value={profile.TyLeSoVoiNguong}
                    decimals={1}
                    suffix="%"
                  />
                  )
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
              Hiện không có án phạt cấm tranh thủ nào đang hiệu lực trong tuần này.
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

export function StudentViolationsPage({ user }) {
  const { currentWeekId } = useAuth();
  const [selectedWeekIds, setSelectedWeekIds] = useState(() =>
    currentWeekId ? [currentWeekId] : []
  );
  const initializedRef = useRef(Boolean(currentWeekId));
  const [capCham, setCapCham] = useState("");
  const [nhomLoi, setNhomLoi] = useState("");
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [rows, setRows] = useState([]);

  useEffect(() => {
    if (!initializedRef.current && currentWeekId) {
      initializedRef.current = true;
      setSelectedWeekIds([currentWeekId]);
    }
  }, [currentWeekId]);

  const maHv = user?.MaHV || null;
  const dsMaTuanKey = selectedWeekIds.join(",");

  useEffect(() => {
    if (!maHv || !initializedRef.current) return;
    const controller = new AbortController();
    api
      .getMyViolations(
        {
          ds_ma_tuan: dsMaTuanKey || null,
          cap_cham: capCham || null,
          nhom_loi: nhomLoi || null,
          tu_khoa: tuKhoa || null,
        },
        controller.signal
      )
      .then((list) => setRows(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setRows([]);
      });
    return () => controller.abort();
  }, [maHv, dsMaTuanKey, capCham, nhomLoi, tuKhoa]);

  const isDefaultWeeks =
    currentWeekId &&
    selectedWeekIds.length === 1 &&
    selectedWeekIds[0] === currentWeekId;
  const hasActiveFilters =
    Boolean(capCham || nhomLoi || searchInput) || !isDefaultWeeks;

  return (
    <section className="lg-content-card p-5 sm:p-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-lg font-bold text-[var(--text-primary)]">
            Chi tiết lỗi cá nhân
          </h2>
          <p className="text-xs text-[var(--text-muted)]">
            Chọn 1 hoặc nhiều tuần (hoặc Tất cả tuần), lọc cấp chấm / nhóm lỗi và tìm kiếm trên SQL Server.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <MultiWeekFilter
            selectedWeekIds={selectedWeekIds}
            currentWeekId={currentWeekId}
            onChange={setSelectedWeekIds}
          />
          <select
            value={capCham}
            onChange={(e) => setCapCham(e.target.value)}
            className="glass-input min-h-[36px] w-auto py-1 text-xs"
          >
            <option value="">Tất cả cấp chấm</option>
            <option value="DaiDoi">Cấp Đại đội</option>
            <option value="TieuDoan">Cấp Tiểu đoàn</option>
          </select>
          <select
            value={nhomLoi}
            onChange={(e) => setNhomLoi(e.target.value)}
            className="glass-input min-h-[36px] w-auto py-1 text-xs"
          >
            <option value="">Tất cả nhóm lỗi</option>
            <option value="ViPham">Kỷ luật &amp; Vi phạm</option>
            <option value="NoiVuCaNhan">Nội vụ cá nhân</option>
            <option value="NoiVuTapThe">Nội vụ tập thể</option>
          </select>
          <div className="relative w-52">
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
          {hasActiveFilters && (
            <button
              type="button"
              onClick={() => {
                setSelectedWeekIds(currentWeekId ? [currentWeekId] : []);
                setCapCham("");
                setNhomLoi("");
                setSearchInput("");
              }}
              className="inline-flex min-h-[36px] items-center gap-1.5 rounded-full border border-black/10 bg-white/70 px-3 py-1.5 text-xs font-medium text-[var(--text-secondary)] transition hover:border-[var(--badge-red-border)] hover:bg-[var(--badge-red-bg)] hover:text-[var(--badge-red-fg)]"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              <span>Xóa tất cả bộ lọc</span>
            </button>
          )}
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
  maDaiDoi = null,
  canSync = false,
  asDuty = false,
  toast,
  title = "Thống kê thi đua các Lớp trong Đại đội",
}) {
  const { weeks, currentWeekId } = useAuth();
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const [selectedWeekId, setSelectedWeekId] = useState(currentWeekId);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [rows, setRows] = useState([]);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [syncing, setSyncing] = useState(false);

  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");
  const dsMaLcnKey = unitFilters.lcnIds.join(",");

  useEffect(() => {
    if (!selectedWeekId && currentWeekId) {
      setSelectedWeekId(currentWeekId);
    }
  }, [selectedWeekId, currentWeekId]);

  const loadRanking = useCallback(
    async (signal) => {
      if (!selectedWeekId) return;
      try {
        const list = await api.getClassRanking(
          {
            ma_tuan: selectedWeekId,
            ma_dai_doi: maDaiDoi,
            ds_ma_dai_doi: dsMaDaiDoiKey || null,
            ds_ma_lcn: dsMaLcnKey || null,
            tu_khoa: tuKhoa || null,
            as_duty: asDuty ? 1 : undefined,
          },
          undefined,
          signal
        );
        setRows(list || []);
      } catch (err) {
        if (err.name !== "AbortError") setRows([]);
      }
    },
    [selectedWeekId, maDaiDoi, dsMaDaiDoiKey, dsMaLcnKey, tuKhoa, asDuty]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadRanking(controller.signal);
    return () => controller.abort();
  }, [loadRanking]);

  const handleSync = async () => {
    if (!selectedWeekId) return;
    setSyncing(true);
    try {
      const res = await api.syncStats(selectedWeekId);
      toastRef.current?.success(res.message);
      await loadRanking();
    } catch (err) {
      toastRef.current?.error(err.message);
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
          <SingleWeekSelect
            weeks={weeks}
            value={selectedWeekId}
            onChange={setSelectedWeekId}
          />
          <CascadingUnitFilters
            daiDoiIds={unitFilters.daiDoiIds}
            lcnIds={unitFilters.lcnIds}
            phongIds={unitFilters.phongIds}
            onChangeFilters={setUnitFilters}
            showRoom={false}
            asDuty={asDuty}
            hasExtraFilters={
              Boolean(searchInput) ||
              (currentWeekId ? selectedWeekId !== currentWeekId : false)
            }
            onResetAll={() => {
              setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
              setSearchInput("");
              if (currentWeekId) setSelectedWeekId(currentWeekId);
            }}
          />
          <div className="relative w-52">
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
              disabled={syncing || !selectedWeekId}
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

export function ClassViolationsMonitorPage({ user }) {
  const { weeks, currentWeekId } = useAuth();
  const [selectedWeekId, setSelectedWeekId] = useState(currentWeekId);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [biCam, setBiCam] = useState(null);
  const [rows, setRows] = useState([]);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [selectedHv, setSelectedHv] = useState(null);

  const dsMaPhongKey = unitFilters.phongIds.join(",");

  useEffect(() => {
    if (!selectedWeekId && currentWeekId) {
      setSelectedWeekId(currentWeekId);
    }
  }, [selectedWeekId, currentWeekId]);

  const maLcn = user?.MaLCN || null;

  useEffect(() => {
    if (!selectedWeekId || !maLcn) return;
    const controller = new AbortController();
    api
      .getLeaveEvaluation(
        {
          ma_tuan: selectedWeekId,
          ma_lcn: maLcn,
          ds_ma_phong: dsMaPhongKey || null,
          bi_cam: biCam,
          tu_khoa: tuKhoa || null,
        },
        controller.signal
      )
      .then((list) => setRows(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setRows([]);
      });
    return () => controller.abort();
  }, [selectedWeekId, maLcn, dsMaPhongKey, biCam, tuKhoa]);

  return (
    <>
      <section className="lg-content-card p-5 sm:p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-lg font-bold text-[var(--text-primary)]">
              Vi phạm thành viên lớp ({user?.TenLCN})
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              Lọc theo phòng &amp; tìm kiếm trực tiếp trên SQL Server; bấm vào từng học viên để mở ngăn chi tiết lỗi tuần và án phạt.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <SingleWeekSelect
              weeks={weeks}
              value={selectedWeekId}
              onChange={setSelectedWeekId}
            />
            <CascadingUnitFilters
              daiDoiIds={unitFilters.daiDoiIds}
              lcnIds={unitFilters.lcnIds}
              phongIds={unitFilters.phongIds}
              onChangeFilters={setUnitFilters}
              showCompany={false}
              showClass={false}
              showRoom={true}
              hasExtraFilters={
                Boolean(searchInput) ||
                biCam !== null ||
                (currentWeekId ? selectedWeekId !== currentWeekId : false)
              }
              onResetAll={() => {
                setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
                setSearchInput("");
                setBiCam(null);
                if (currentWeekId) setSelectedWeekId(currentWeekId);
              }}
            />
            <select
              value={biCam === null ? "" : biCam ? "true" : "false"}
              onChange={(e) =>
                setBiCam(e.target.value === "" ? null : e.target.value === "true")
              }
              className="glass-input min-h-[36px] w-auto py-1 text-xs"
            >
              <option value="">Tất cả Nhãn</option>
              <option value="false">Nhãn Xanh</option>
              <option value="true">Nhãn Đỏ</option>
            </select>
            <div className="relative w-full sm:w-56">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
                placeholder="Tìm học viên trên SQL..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>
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
                    {hv.TenPhong ? `${hv.TenPhong} • ` : ""}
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
        maTuan={selectedWeekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}
