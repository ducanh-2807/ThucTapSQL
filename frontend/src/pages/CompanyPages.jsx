import { useCallback, useEffect, useRef, useState } from "react";
import gsap from "gsap";
import {
  AlertTriangle,
  Ban,
  CheckCircle2,
  Lock,
  RotateCcw,
  Save,
  Search,
  ShieldCheck,
} from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import AnimatedNumber from "../components/AnimatedNumber";
import CascadingUnitFilters from "../components/CascadingUnitFilters";
import ConfirmModal from "../components/ConfirmModal";
import MultiSelectList from "../components/MultiSelectList";
import SegmentedGlassTabs from "../components/SegmentedGlassTabs";
import {
  CompanyRankingView,
  LeaveEvaluationView,
  WarningsListView,
} from "../components/StatsViews";
import StatusBadge from "../components/StatusBadge";
import ViolationRecorderPanel from "../components/ViolationRecorderPanel";
import { MultiWeekFilter, SingleWeekSelect } from "../components/WeekFilters";
import { ClassRankingView } from "./StudentPages";

const ATTENDANCE_STATUSES = [
  "Có mặt",
  "Tranh thủ",
  "Đi viện",
  "Công tác",
  "Nghỉ phép",
];

function formatDateVi(iso) {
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

/** Mục 1 Chỉ huy ĐĐ: Cập nhật quân số Đại đội (100% SQL filter & search) */
export function CompanyAttendancePage({ user, toast }) {
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const companyId = user?.MaDaiDoi || null;
  const [summary, setSummary] = useState(null);
  const [students, setStudents] = useState([]);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [hvSearch, setHvSearch] = useState("");
  const [trangThaiFilter, setTrangThaiFilter] = useState("");
  const [chiLayVangMat, setChiLayVangMat] = useState(false);
  const [loadingList, setLoadingList] = useState(false);

  const [selectedHVs, setSelectedHVs] = useState([]);
  const [batchStatus, setBatchStatus] = useState("Có mặt");
  const [busyId, setBusyId] = useState(null);
  const [batchBusy, setBatchBusy] = useState(false);

  const dsMaLcnKey = unitFilters.lcnIds.join(",");
  const dsMaPhongKey = unitFilters.phongIds.join(",");

  const loadSummary = useCallback(
    async (signal) => {
      if (!companyId) return;
      try {
        const sum = await api.getStudentsSummary(
          {
            ma_dai_doi: companyId,
            ds_ma_lcn: dsMaLcnKey || null,
            ds_ma_phong: dsMaPhongKey || null,
          },
          signal
        );
        setSummary(sum);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [companyId, dsMaLcnKey, dsMaPhongKey]
  );

  const loadStudents = useCallback(
    async (signal) => {
      if (!companyId) return;
      setLoadingList(true);
      try {
        const list = await api.getStudents(
          {
            ma_dai_doi: companyId,
            ds_ma_lcn: dsMaLcnKey || null,
            ds_ma_phong: dsMaPhongKey || null,
            trang_thai: trangThaiFilter || null,
            chi_lay_vang_mat: chiLayVangMat,
            tu_khoa: hvSearch || null,
          },
          signal
        );
        setStudents(list || []);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      } finally {
        if (!signal?.aborted) setLoadingList(false);
      }
    },
    [
      companyId,
      dsMaLcnKey,
      dsMaPhongKey,
      trangThaiFilter,
      chiLayVangMat,
      hvSearch,
    ]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadSummary(controller.signal);
    loadStudents(controller.signal);
    return () => controller.abort();
  }, [loadSummary, loadStudents]);

  const handleSingleUpdate = async (hv, status, btnEl = null) => {
    if (hv.TrangThai === status) return;
    setBusyId(hv.MaHV);
    try {
      const res = await api.updateAttendanceSingle(hv.MaHV, status);
      toastRef.current?.success(
        res.ThongBao || `Đã chuyển ${hv.HoTen} sang ${status}.`
      );
      if (
        btnEl &&
        !window.matchMedia("(prefers-reduced-motion: reduce)").matches
      ) {
        gsap.fromTo(
          btnEl,
          { scale: 0.91 },
          {
            scale: 1,
            boxShadow: "0 0 0 4px rgba(16, 165, 115, 0.36)",
            duration: 0.2,
            ease: "back.out(2)",
            clearProps: "transform,boxShadow",
          }
        );
      }
      await Promise.all([loadSummary(), loadStudents()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusyId(null);
    }
  };

  const handleBatchUpdate = async () => {
    if (selectedHVs.length === 0) return;
    setBatchBusy(true);
    try {
      const res = await api.batchUpdateAttendance({
        hv_ids: selectedHVs,
        trang_thai: batchStatus,
      });
      toastRef.current?.success(res.message);
      setSelectedHVs([]);
      await Promise.all([loadSummary(), loadStudents()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBatchBusy(false);
    }
  };

  const handleResetAll = async () => {
    setBatchBusy(true);
    try {
      const res = await api.resetAllAttendance();
      toastRef.current?.success(
        res.ThongBao || "Đã đặt toàn bộ quân số về Có mặt."
      );
      setSelectedHVs([]);
      await Promise.all([loadSummary(), loadStudents()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBatchBusy(false);
    }
  };

  return (
    <div className="space-y-5">
      <section className="lg-content-card p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-lg font-bold text-[var(--text-primary)]">
              Quân số {user.TenDaiDoi}
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              Chấm quân số 1 chạm tự động lưu hoặc tích chọn nhiều học viên để gán hàng loạt.
            </p>
          </div>
          <button
            type="button"
            disabled={batchBusy}
            onClick={handleResetAll}
            className="btn-glass text-xs"
          >
            <RotateCcw className="h-3.5 w-3.5" />
            <span>Đặt tất cả về Có mặt</span>
          </button>
        </div>

        {summary && (
          <div className="mt-4 grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:grid-cols-6">
            {[
              { label: "Tổng quân số", val: summary.TongQuanSo, cls: "text-[var(--text-primary)]" },
              { label: "Có mặt", val: summary.SoCoMat, cls: "text-[#0B6B49]" },
              { label: "Tranh thủ", val: summary.SoTranhThu, cls: "text-[#7B5202]" },
              { label: "Đi viện", val: summary.SoDiVien, cls: "text-[#A82020]" },
              { label: "Công tác", val: summary.SoCongTac, cls: "text-[var(--accent)]" },
              { label: "Nghỉ phép", val: summary.SoNghiPhep, cls: "text-[#9A4E04]" },
            ].map((item) => (
              <div
                key={item.label}
                className="kpi-tile px-3.5 py-2.5"
              >
                <div className="text-[11px] font-medium text-[var(--text-muted)]">
                  {item.label}
                </div>
                <div className={`mt-0.5 text-xl font-bold ${item.cls}`}>
                  <AnimatedNumber value={item.val ?? 0} />
                </div>
              </div>
            ))}
          </div>
        )}
      </section>

      <MultiSelectList
        title="Danh sách quân số học viên"
        subtitle="Tìm kiếm & lọc trực tiếp trên SQL Server; lựa chọn cũ được giữ nguyên."
        items={students}
        selectedIds={selectedHVs}
        onChangeSelection={setSelectedHVs}
        getKey={(hv) => hv.MaHV}
        searchValue={hvSearch}
        onSearchChange={setHvSearch}
        loading={loadingList}
        maxHeightClass="max-h-[520px]"
        filterControls={
          <>
            <CascadingUnitFilters
              daiDoiIds={unitFilters.daiDoiIds}
              lcnIds={unitFilters.lcnIds}
              phongIds={unitFilters.phongIds}
              onChangeFilters={setUnitFilters}
              showCompany={false}
              hasExtraFilters={
                Boolean(hvSearch || trangThaiFilter) || chiLayVangMat
              }
              onResetAll={() => {
                setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
                setHvSearch("");
                setTrangThaiFilter("");
                setChiLayVangMat(false);
              }}
            />
            <select
              value={trangThaiFilter}
              onChange={(e) => {
                setTrangThaiFilter(e.target.value);
                if (e.target.value) setChiLayVangMat(false);
              }}
              className="glass-input min-h-[36px] w-auto py-1 text-xs"
            >
              <option value="">Mọi trạng thái</option>
              {ATTENDANCE_STATUSES.map((st) => (
                <option key={st} value={st}>
                  {st}
                </option>
              ))}
            </select>
            <button
              type="button"
              onClick={() => {
                setChiLayVangMat((prev) => !prev);
                setTrangThaiFilter("");
              }}
              className={chiLayVangMat ? "btn-primary text-xs" : "btn-glass text-xs"}
            >
              Chỉ người vắng mặt
            </button>
          </>
        }
        headerActions={
          <div className="flex flex-wrap items-center gap-2">
            <select
              value={batchStatus}
              onChange={(e) => setBatchStatus(e.target.value)}
              className="glass-input min-h-[36px] w-auto py-1 text-xs"
            >
              {ATTENDANCE_STATUSES.map((st) => (
                <option key={st} value={st}>
                  {st}
                </option>
              ))}
            </select>
            <button
              type="button"
              disabled={batchBusy || selectedHVs.length === 0}
              onClick={handleBatchUpdate}
              className="btn-primary text-xs"
            >
              Gán hàng loạt ({selectedHVs.length})
            </button>
          </div>
        }
        renderItem={(hv) => (
          <div
            className="flex flex-wrap items-center justify-between gap-3"
            onClick={(e) => e.stopPropagation()}
          >
            <div>
              <span className="text-sm font-semibold text-[var(--text-primary)]">
                {hv.HoTen}
              </span>
              <span className="ml-1.5 text-xs text-[var(--text-muted)] tabular-nums">
                • {hv.MaHV}
              </span>
              <div className="text-xs text-[var(--text-muted)]">
                {hv.TenLCN} • {hv.TenPhong}
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-1">
              {ATTENDANCE_STATUSES.map((st) => {
                const active = hv.TrangThai === st;
                return (
                  <button
                    key={st}
                    type="button"
                    disabled={busyId === hv.MaHV}
                    onClick={(e) => handleSingleUpdate(hv, st, e.currentTarget)}
                    className={`cursor-pointer rounded-full px-2.5 py-1 text-[11px] font-semibold transition active:scale-95 ${
                      active
                        ? st === "Có mặt"
                          ? "bg-[#0B6B49] text-white shadow-xs"
                          : "bg-[#9A4E04] text-white shadow-xs"
                        : "border border-black/10 bg-white text-[var(--text-secondary)] hover:border-[var(--accent-ring)]"
                    }`}
                  >
                    {st}
                  </button>
                );
              })}
            </div>
          </div>
        )}
      />
    </div>
  );
}

/** Mục 3 Chỉ huy ĐĐ: 05 tab con Thống kê & Quản lý lỗi Đại đội */
export function CompanyStatsAndErrorsPage({ user, toast }) {
  const [subTab, setSubTab] = useState("class-ranking");

  const tabs = [
    { id: "class-ranking", label: "Xếp hạng Lớp" },
    { id: "company-ranking", label: "Xếp hạng Đại đội (1x)" },
    { id: "manage-errors", label: "Chấm & Quản lý lỗi ĐĐ" },
    { id: "warnings", label: "Cảnh báo 04 mức" },
    { id: "leave-eval", label: "Đánh giá Nhãn Xanh/Đỏ" },
  ];

  return (
    <div className="space-y-4">
      <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4">
        <h2 className="text-base font-bold text-[var(--text-primary)]">
          Thống kê &amp; Quản lý lỗi {user.TenDaiDoi}
        </h2>
        <SegmentedGlassTabs
          tabs={tabs}
          activeId={subTab}
          onChange={setSubTab}
        />
      </section>

      {subTab === "class-ranking" && (
        <ClassRankingView
          maDaiDoi={user.MaDaiDoi}
          canSync
          toast={toast}
          title={`Xếp hạng thi đua các Lớp (${user.TenDaiDoi})`}
        />
      )}
      {subTab === "company-ranking" && <CompanyRankingView canSync={false} />}
      {subTab === "manage-errors" && (
        <ViolationRecorderPanel
          user={user}
          toast={toast}
          capCham="DaiDoi"
          maDaiDoiScope={user.MaDaiDoi}
          allowCreate
          onlyMyTodayLog={false}
        />
      )}
      {subTab === "warnings" && (
        <WarningsListView
          maDaiDoi={user.MaDaiDoi}
          title={`Cảnh báo 04 mức (${user.TenDaiDoi})`}
        />
      )}
      {subTab === "leave-eval" && (
        <LeaveEvaluationView
          maDaiDoi={user.MaDaiDoi}
          title={`Đánh giá Nhãn Xanh/Đỏ (${user.TenDaiDoi})`}
        />
      )}
    </div>
  );
}

/** Mục 4 Chỉ huy ĐĐ: Cấu hình tham số Đại đội */
export function CompanyConfigPage({ user, toast }) {
  const { currentWeekId } = useAuth();
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const companyId = user?.MaDaiDoi || null;
  const [heSo, setHeSo] = useState(1.0);
  const [nguong, setNguong] = useState(10.0);
  const [companyInfo, setCompanyInfo] = useState(null);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (!companyId) return;
    const controller = new AbortController();
    api
      .getCompanies(
        { ma_dai_doi: companyId, ma_tuan: currentWeekId },
        controller.signal
      )
      .then((list) => {
        const dd = list?.[0];
        if (dd) {
          setCompanyInfo(dd);
          setHeSo(Number(dd.HeSoDiemCapTieuDoan || 1));
          setNguong(Number(dd.NguongDiemCamTranhThu || 10));
        }
      })
      .catch(() => {});
    return () => controller.abort();
  }, [companyId, currentWeekId]);

  const handleSave = async (e) => {
    e.preventDefault();
    setSaving(true);
    try {
      const updated = await api.updateCompanyConfig({
        ma_dai_doi: companyId,
        he_so_diem: Number(heSo),
        nguong_diem_cam: Number(nguong),
      });
      setCompanyInfo((prev) => ({ ...(prev || {}), ...updated }));
      toastRef.current?.success(
        `Đã lưu tham số ${user.TenDaiDoi}: Hệ số ${updated.HeSoDiemCapTieuDoan}x, Ngưỡng cấm ${updated.NguongDiemCamTranhThu}đ.`
      );
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setSaving(false);
    }
  };

  return (
    <section className="lg-content-card max-w-2xl p-6">
      <h2 className="text-lg font-bold text-[var(--text-primary)]">
        Cấu hình tham số nội bộ {companyInfo?.TenDaiDoi || user.TenDaiDoi}
      </h2>
      <p className="mt-1 text-xs leading-relaxed text-[var(--text-muted)]">
        Chỉ ảnh hưởng đến điểm quy đổi nội bộ của các Lớp và ngưỡng xét tranh thủ của học viên trong Đại đội (mặt bằng xếp hạng Đại đội tại Tiểu đoàn luôn giữ 1x).
      </p>

      <form onSubmit={handleSave} className="mt-5 space-y-4">
        <div className="grid gap-4 sm:grid-cols-2">
          <div>
            <label className="mb-1.5 block text-xs font-semibold text-[var(--text-secondary)]">
              Hệ số nhân điểm cấp Tiểu đoàn (&ge; 1.00)
            </label>
            <input
              type="number"
              step="0.1"
              min={1}
              required
              value={heSo}
              onChange={(e) => setHeSo(e.target.value)}
              className="glass-input tabular-nums"
            />
          </div>
          <div>
            <label className="mb-1.5 block text-xs font-semibold text-[var(--text-secondary)]">
              Ngưỡng điểm cấm tranh thủ tuần (&gt; 0)
            </label>
            <input
              type="number"
              step="0.5"
              min={0.5}
              required
              value={nguong}
              onChange={(e) => setNguong(e.target.value)}
              className="glass-input tabular-nums"
            />
          </div>
        </div>

        <button type="submit" disabled={saving} className="btn-primary">
          <Save className="h-4 w-4" />
          <span>{saving ? "Đang lưu cấu hình..." : "Lưu tham số Đại đội"}</span>
        </button>
      </form>
    </section>
  );
}

/** Mục 5 Chỉ huy ĐĐ: Cấu hình lệnh cấm tranh thủ Đại đội (Khóa tuần đã qua + MultiWeekFilter lịch sử) */
export function CompanyBanPage({ user, toast }) {
  const { weeks, currentWeekId } = useAuth();
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const companyId = user?.MaDaiDoi || null;

  // Khối cấu hình tuần (chọn 1 tuần, mặc định tuần hiện tại)
  const [banWeekId, setBanWeekId] = useState(currentWeekId);
  const [companyStatus, setCompanyStatus] = useState(null);
  const [lyDo, setLyDo] = useState("");
  const [busy, setBusy] = useState(false);
  const [confirmUnban, setConfirmUnban] = useState(null);

  // Khối lịch sử lệnh cấm (chọn 1 hoặc nhiều tuần qua MultiWeekFilter)
  const [history, setHistory] = useState([]);
  const [historyWeekIds, setHistoryWeekIds] = useState(() =>
    currentWeekId ? [currentWeekId] : []
  );
  const historyWeekInitRef = useRef(Boolean(currentWeekId));
  const [historySearchInput, setHistorySearchInput] = useState("");
  const historySearch = useDebouncedValue(historySearchInput, 280);

  useEffect(() => {
    if (!banWeekId && currentWeekId) {
      setBanWeekId(currentWeekId);
    }
  }, [banWeekId, currentWeekId]);

  useEffect(() => {
    if (!historyWeekInitRef.current && currentWeekId) {
      historyWeekInitRef.current = true;
      setHistoryWeekIds([currentWeekId]);
    }
  }, [currentWeekId]);

  const loadStatus = useCallback(
    async (signal) => {
      if (!companyId || !banWeekId) return;
      try {
        const ddList = await api.getCompanies(
          { ma_dai_doi: companyId, ma_tuan: banWeekId },
          signal
        );
        const dd = ddList?.[0] || null;
        setCompanyStatus(dd);
        setLyDo(dd?.LyDoCamRieng || "");
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [companyId, banWeekId]
  );

  const historyDsMaTuanKey = historyWeekIds.join(",");

  const loadHistory = useCallback(
    async (signal) => {
      if (!companyId || (!historyWeekInitRef.current && !currentWeekId)) return;
      try {
        const hist = await api.getCompanyBanHistory(
          {
            ma_dai_doi: companyId,
            ds_ma_tuan: historyDsMaTuanKey || null,
            tu_khoa: historySearch || null,
          },
          signal
        );
        setHistory(hist || []);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [companyId, currentWeekId, historyDsMaTuanKey, historySearch]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadStatus(controller.signal);
    return () => controller.abort();
  }, [loadStatus]);

  useEffect(() => {
    const controller = new AbortController();
    loadHistory(controller.signal);
    return () => controller.abort();
  }, [loadHistory]);

  const handleEnableBan = async (e) => {
    e.preventDefault();
    if (!banWeekId) return;
    setBusy(true);
    try {
      const res = await api.manageCompanyBan({
        ma_dai_doi: companyId,
        ma_tuan: banWeekId,
        hanh_dong: "Bat",
        ly_do: lyDo.trim(),
      });
      toastRef.current?.success(
        res.ThongBao || "Đã ban hành lệnh cấm tranh thủ Đại đội."
      );
      await Promise.all([loadStatus(), loadHistory()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const handleRemoveBan = async (targetWeekId) => {
    setBusy(true);
    try {
      const res = await api.manageCompanyBan({
        ma_dai_doi: companyId,
        ma_tuan: targetWeekId,
        hanh_dong: "Go",
      });
      toastRef.current?.success(
        res.ThongBao || "Đã gỡ lệnh cấm riêng Đại đội."
      );
      setConfirmUnban(null);
      await Promise.all([loadStatus(), loadHistory()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const selectedBanWeek = weeks.find((w) => w.MaTuan === banWeekId) || null;
  const isPastBanWeek = Boolean(
    selectedBanWeek?.DaQua || companyStatus?.TuanDaQua
  );
  const battalionBanned = selectedBanWeek?.LoaiTuan === "CamTranhThu";

  return (
    <div className="space-y-5">
      {battalionBanned && (
        <div className="flex items-start gap-3 rounded-[22px] border border-[var(--badge-red-border)] bg-[var(--badge-red-bg)] p-4 text-sm text-[var(--badge-red-fg)]">
          <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0" />
          <div>
            <div className="font-bold">
              Cảnh báo: Tuần này đang áp dụng lệnh Cấm tranh thủ toàn Tiểu đoàn
            </div>
            <div className="mt-0.5 text-xs">
              {selectedBanWeek?.GhiChu ||
                "Toàn bộ học viên trong Tiểu đoàn không được giải quyết tranh thủ tuần này."}
            </div>
          </div>
        </div>
      )}

      <section className="lg-content-card p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-lg font-bold text-[var(--text-primary)]">
              Lệnh cấm tranh thủ riêng — {user.TenDaiDoi}
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              Tuần đang xem: <strong>{selectedBanWeek?.TenTuan || ""}</strong>
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <SingleWeekSelect
              weeks={weeks}
              value={banWeekId}
              onChange={setBanWeekId}
            />
            {isPastBanWeek && (
              <span className="status-badge status-badge--yellow">
                <Lock className="h-3 w-3" />
                Tuần đã kết thúc — chỉ xem
              </span>
            )}
            {companyStatus && (
              <StatusBadge
                variant={companyStatus.DangBiCamRieng ? "red" : "green"}
                label={
                  companyStatus.DangBiCamRieng
                    ? `Đang cấm (${companyStatus.TenCapBanHanhCam || ""})`
                    : "Không có lệnh cấm riêng"
                }
              />
            )}
          </div>
        </div>

        <form onSubmit={handleEnableBan} className="mt-4 space-y-3">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Lý do ban hành / cập nhật lệnh cấm tuần này
            </label>
            <input
              type="text"
              required
              maxLength={200}
              value={lyDo}
              onChange={(e) => setLyDo(e.target.value)}
              placeholder="Ví dụ: Đại đội chưa hoàn thành tổng vệ sinh doanh trại..."
              disabled={isPastBanWeek || (companyStatus && !companyStatus.CoTheBatCam)}
              className="glass-input"
            />
          </div>

          <div className="flex flex-wrap items-center gap-2.5">
            <button
              type="submit"
              disabled={
                busy ||
                isPastBanWeek ||
                !lyDo.trim() ||
                (companyStatus && !companyStatus.CoTheBatCam)
              }
              className="btn-danger text-xs"
            >
              <Ban className="h-3.5 w-3.5" />
              <span>
                {companyStatus?.DangBiCamRieng
                  ? "Cập nhật lý do cấm"
                  : "Bật lệnh cấm Đại đội"}
              </span>
            </button>

            {companyStatus?.DangBiCamRieng && (
              <button
                type="button"
                disabled={busy || isPastBanWeek || !companyStatus.CoTheGoCam}
                onClick={() =>
                  setConfirmUnban({
                    maTuan: banWeekId,
                    tenTuan: selectedBanWeek?.TenTuan || "Tuần đã chọn",
                    tenDaiDoi: user.TenDaiDoi,
                  })
                }
                title={
                  isPastBanWeek
                    ? "Tuần đã kết thúc — chỉ xem"
                    : companyStatus.CoTheGoCam
                      ? "Gỡ lệnh cấm riêng"
                      : "Lệnh cấm do Thủ trưởng Tiểu đoàn ban hành — cấp Đại đội không được phép gỡ"
                }
                className="btn-glass text-xs"
              >
                {isPastBanWeek || !companyStatus.CoTheGoCam ? (
                  <Lock className="h-3.5 w-3.5" />
                ) : (
                  <CheckCircle2 className="h-3.5 w-3.5 text-[#0B6B49]" />
                )}
                <span>Gỡ lệnh cấm tuần này</span>
              </button>
            )}
          </div>
        </form>
      </section>

      <section className="lg-content-card p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <ShieldCheck className="h-4.5 w-4.5 text-[var(--accent)]" />
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              Lịch sử lệnh cấm tranh thủ ({history.length})
            </h3>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <MultiWeekFilter
              weeks={weeks}
              selectedWeekIds={historyWeekIds}
              currentWeekId={currentWeekId}
              onChange={setHistoryWeekIds}
            />
            <div className="relative w-56">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={historySearchInput}
                onChange={(e) => setHistorySearchInput(e.target.value)}
                placeholder="Tìm lý do, tên tuần trên SQL..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>
          </div>
        </div>

        <div className="mt-3 overflow-x-auto">
          {history.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-6 text-center text-xs text-[var(--text-muted)]">
              Chưa có lịch sử lệnh cấm tranh thủ riêng phù hợp.
            </div>
          ) : (
            <table className="w-full min-w-[680px] text-left text-xs">
              <thead>
                <tr className="border-b border-black/10 text-[var(--text-muted)]">
                  <th className="py-2 pr-3">Tuần</th>
                  <th className="py-2 pr-3">Cấp ban hành</th>
                  <th className="py-2 pr-3">Người ban hành</th>
                  <th className="py-2 pr-3">Lý do</th>
                  <th className="py-2 pr-3">Cập nhật</th>
                  <th className="py-2 text-right">Thao tác</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-black/[0.06]">
                {history.map((h) => {
                  const past = Boolean(h.TuanDaQua);
                  const canUnban = !past && Boolean(h.CoTheGoCam);
                  return (
                    <tr key={h.MaCamDD}>
                      <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                        {h.TenTuan}
                        {past && (
                          <span className="ml-1.5 rounded-full bg-black/[0.07] px-1.5 py-0.5 text-[10px] font-medium text-[var(--text-muted)]">
                            Đã qua
                          </span>
                        )}
                      </td>
                      <td className="py-2.5 pr-3">
                        <StatusBadge
                          variant={h.CapBanHanh === "TieuDoan" ? "red" : "amber"}
                          label={h.TenCapBanHanh}
                        />
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                        {h.TenNguoiCam}
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-primary)]">
                        {h.LyDo}
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-muted)] tabular-nums">
                        {formatDateVi(h.NgayCapNhat)}
                      </td>
                      <td className="py-2.5 text-right">
                        <button
                          type="button"
                          disabled={!canUnban || busy}
                          title={
                            past
                              ? "Tuần đã kết thúc — chỉ xem"
                              : canUnban
                                ? "Gỡ lệnh cấm"
                                : "Không đủ quyền gỡ lệnh cấm của Tiểu đoàn"
                          }
                          onClick={() =>
                            setConfirmUnban({
                              maTuan: h.MaTuan,
                              tenTuan: h.TenTuan,
                              tenDaiDoi: h.TenDaiDoi,
                            })
                          }
                          className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                        >
                          {!canUnban && <Lock className="h-3 w-3" />}
                          <span>Gỡ</span>
                        </button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          )}
        </div>
      </section>

      <ConfirmModal
        open={Boolean(confirmUnban)}
        onClose={() => !busy && setConfirmUnban(null)}
        onConfirm={() => handleRemoveBan(confirmUnban.maTuan)}
        loading={busy}
        title="Xác nhận gỡ lệnh cấm tranh thủ"
        description="Đại đội sẽ chuyển về trạng thái xét duyệt bình thường theo các tiêu chí còn lại."
        targets={
          confirmUnban
            ? [
                {
                  id: confirmUnban.maTuan,
                  title: `${confirmUnban.tenDaiDoi} — ${confirmUnban.tenTuan}`,
                },
              ]
            : []
        }
        confirmLabel="Gỡ lệnh cấm"
      />
    </div>
  );
}
