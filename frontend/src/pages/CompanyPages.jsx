import { useCallback, useEffect, useRef, useState } from "react";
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
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import ConfirmModal from "../components/ConfirmModal";
import MultiSelectList from "../components/MultiSelectList";
import StatusBadge from "../components/StatusBadge";
import {
  CompanyRankingView,
  LeaveEvaluationView,
  WarningsListView,
} from "../components/StatsViews";
import ViolationRecorderPanel from "../components/ViolationRecorderPanel";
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
  const [hvSearch, setHvSearch] = useState("");
  const [trangThaiFilter, setTrangThaiFilter] = useState("");
  const [chiLayVangMat, setChiLayVangMat] = useState(false);
  const [loadingList, setLoadingList] = useState(false);

  const [selectedHVs, setSelectedHVs] = useState([]);
  const [batchStatus, setBatchStatus] = useState("Có mặt");
  const [busyId, setBusyId] = useState(null);
  const [batchBusy, setBatchBusy] = useState(false);

  const loadSummary = useCallback(async (signal) => {
    if (!companyId) return;
    try {
      const sum = await api.getStudentsSummary(
        { ma_dai_doi: companyId },
        signal
      );
      setSummary(sum);
    } catch (err) {
      if (err.name !== "AbortError") toastRef.current?.error(err.message);
    }
  }, [companyId]);

  const loadStudents = useCallback(
    async (signal) => {
      if (!companyId) return;
      setLoadingList(true);
      try {
        const list = await api.getStudents(
          {
            ma_dai_doi: companyId,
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
    [companyId, trangThaiFilter, chiLayVangMat, hvSearch]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadSummary(controller.signal);
    loadStudents(controller.signal);
    return () => controller.abort();
  }, [loadSummary, loadStudents]);

  const handleSingleUpdate = async (hv, status) => {
    if (hv.TrangThai === status) return;
    setBusyId(hv.MaHV);
    try {
      const res = await api.updateAttendanceSingle(hv.MaHV, status);
      toast.success(res.ThongBao || `Đã chuyển ${hv.HoTen} sang ${status}.`);
      await Promise.all([loadSummary(), loadStudents()]);
    } catch (err) {
      toast.error(err.message);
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
      toast.success(res.message);
      setSelectedHVs([]);
      await Promise.all([loadSummary(), loadStudents()]);
    } catch (err) {
      toast.error(err.message);
    } finally {
      setBatchBusy(false);
    }
  };

  const handleResetAll = async () => {
    setBatchBusy(true);
    try {
      const res = await api.resetAllAttendance();
      toast.success(res.ThongBao || "Đã đặt toàn bộ quân số về Có mặt.");
      setSelectedHVs([]);
      await Promise.all([loadSummary(), loadStudents()]);
    } catch (err) {
      toast.error(err.message);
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
                className="rounded-2xl border border-black/[0.06] bg-black/[0.02] px-3.5 py-2.5"
              >
                <div className="text-[11px] text-[var(--text-muted)]">
                  {item.label}
                </div>
                <div className={`mt-0.5 text-xl font-bold tabular-nums ${item.cls}`}>
                  {item.val}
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
                    onClick={() => handleSingleUpdate(hv, st)}
                    className={`rounded-full px-2.5 py-1 text-[11px] font-semibold transition ${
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
export function CompanyStatsAndErrorsPage({ user, weekId, toast }) {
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
        <div className="flex flex-wrap gap-1.5">
          {tabs.map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setSubTab(t.id)}
              className={subTab === t.id ? "btn-primary text-xs" : "btn-glass text-xs"}
            >
              {t.label}
            </button>
          ))}
        </div>
      </section>

      {subTab === "class-ranking" && (
        <ClassRankingView
          weekId={weekId}
          maDaiDoi={user.MaDaiDoi}
          canSync
          toast={toast}
          title={`Xếp hạng thi đua các Lớp (${user.TenDaiDoi})`}
        />
      )}
      {subTab === "company-ranking" && (
        <CompanyRankingView weekId={weekId} canSync={false} />
      )}
      {subTab === "manage-errors" && (
        <ViolationRecorderPanel
          user={user}
          weekId={weekId}
          toast={toast}
          capCham="DaiDoi"
          maDaiDoiScope={user.MaDaiDoi}
          allowCreate
          onlyMyTodayLog={false}
        />
      )}
      {subTab === "warnings" && (
        <WarningsListView
          weekId={weekId}
          maDaiDoi={user.MaDaiDoi}
          title={`Cảnh báo 04 mức (${user.TenDaiDoi})`}
        />
      )}
      {subTab === "leave-eval" && (
        <LeaveEvaluationView
          weekId={weekId}
          maDaiDoi={user.MaDaiDoi}
          title={`Đánh giá Nhãn Xanh/Đỏ (${user.TenDaiDoi})`}
        />
      )}
    </div>
  );
}

/** Mục 4 Chỉ huy ĐĐ: Cấu hình tham số Đại đội */
export function CompanyConfigPage({ user, weekId, toast }) {
  const [heSo, setHeSo] = useState(1.0);
  const [nguong, setNguong] = useState(10.0);
  const [companyInfo, setCompanyInfo] = useState(null);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (!user?.MaDaiDoi) return;
    const controller = new AbortController();
    api
      .getCompanies(
        { ma_dai_doi: user.MaDaiDoi, ma_tuan: weekId },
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
  }, [user?.MaDaiDoi, weekId]);

  const handleSave = async (e) => {
    e.preventDefault();
    setSaving(true);
    try {
      const updated = await api.updateCompanyConfig({
        ma_dai_doi: user.MaDaiDoi,
        he_so_diem: Number(heSo),
        nguong_diem_cam: Number(nguong),
      });
      setCompanyInfo((prev) => ({ ...(prev || {}), ...updated }));
      toast.success(
        `Đã lưu tham số ${user.TenDaiDoi}: Hệ số ${updated.HeSoDiemCapTieuDoan}x, Ngưỡng cấm ${updated.NguongDiemCamTranhThu}đ.`
      );
    } catch (err) {
      toast.error(err.message);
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

/** Mục 5 Chỉ huy ĐĐ: Cấu hình lệnh cấm tranh thủ Đại đội */
export function CompanyBanPage({ user, weekId, selectedWeek, toast }) {
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const companyId = user?.MaDaiDoi || null;
  const [companyStatus, setCompanyStatus] = useState(null);
  const [history, setHistory] = useState([]);
  const [historySearchInput, setHistorySearchInput] = useState("");
  const historySearch = useDebouncedValue(historySearchInput, 280);
  const [lyDo, setLyDo] = useState("");
  const [busy, setBusy] = useState(false);
  const [confirmUnban, setConfirmUnban] = useState(null);

  const loadStatus = useCallback(
    async (signal) => {
      if (!companyId || !weekId) return;
      try {
        const ddList = await api.getCompanies(
          { ma_dai_doi: companyId, ma_tuan: weekId },
          signal
        );
        const dd = ddList?.[0] || null;
        setCompanyStatus(dd);
        if (dd?.LyDoCamRieng) setLyDo(dd.LyDoCamRieng);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [companyId, weekId]
  );

  const loadHistory = useCallback(
    async (signal) => {
      if (!companyId) return;
      try {
        const hist = await api.getCompanyBanHistory(
          { ma_dai_doi: companyId, tu_khoa: historySearch || null },
          signal
        );
        setHistory(hist || []);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [companyId, historySearch]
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
    setBusy(true);
    try {
      const res = await api.manageCompanyBan({
        ma_dai_doi: user.MaDaiDoi,
        ma_tuan: weekId,
        hanh_dong: "Bat",
        ly_do: lyDo.trim(),
      });
      toast.success(res.ThongBao || "Đã ban hành lệnh cấm tranh thủ Đại đội.");
      await Promise.all([loadStatus(), loadHistory()]);
    } catch (err) {
      toast.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const handleRemoveBan = async (targetWeekId) => {
    setBusy(true);
    try {
      const res = await api.manageCompanyBan({
        ma_dai_doi: user.MaDaiDoi,
        ma_tuan: targetWeekId,
        hanh_dong: "Go",
      });
      toast.success(res.ThongBao || "Đã gỡ lệnh cấm riêng Đại đội.");
      setConfirmUnban(null);
      await Promise.all([loadStatus(), loadHistory()]);
    } catch (err) {
      toast.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const battalionBanned = selectedWeek?.LoaiTuan === "CamTranhThu";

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
              {selectedWeek?.GhiChu ||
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
              Tuần đang chọn: {selectedWeek?.TenTuan || ""}
            </p>
          </div>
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
              disabled={companyStatus && !companyStatus.CoTheBatCam}
              className="glass-input"
            />
          </div>

          <div className="flex flex-wrap items-center gap-2.5">
            <button
              type="submit"
              disabled={
                busy ||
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
                disabled={busy || !companyStatus.CoTheGoCam}
                onClick={() =>
                  setConfirmUnban({
                    maTuan: weekId,
                    tenTuan: selectedWeek?.TenTuan || "Tuần hiện tại",
                    tenDaiDoi: user.TenDaiDoi,
                  })
                }
                title={
                  companyStatus.CoTheGoCam
                    ? "Gỡ lệnh cấm riêng"
                    : "Lệnh cấm do Thủ trưởng Tiểu đoàn ban hành — cấp Đại đội không được phép gỡ"
                }
                className="btn-glass text-xs"
              >
                {companyStatus.CoTheGoCam ? (
                  <CheckCircle2 className="h-3.5 w-3.5 text-[#0B6B49]" />
                ) : (
                  <Lock className="h-3.5 w-3.5" />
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
          <div className="relative w-60">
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
                {history.map((h) => (
                  <tr key={h.MaCamDD}>
                    <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                      {h.TenTuan}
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
                        disabled={!h.CoTheGoCam || busy}
                        onClick={() =>
                          setConfirmUnban({
                            maTuan: h.MaTuan,
                            tenTuan: h.TenTuan,
                            tenDaiDoi: h.TenDaiDoi,
                          })
                        }
                        className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                      >
                        {!h.CoTheGoCam && <Lock className="h-3 w-3" />}
                        <span>Gỡ</span>
                      </button>
                    </td>
                  </tr>
                ))}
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
      />
    </div>
  );
}
