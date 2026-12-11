import { useCallback, useEffect, useRef, useState } from "react";
import { KeyRound, Lock, RotateCcw, Unlock } from "lucide-react";
import { api } from "../api/client";
import CascadingUnitFilters from "../components/CascadingUnitFilters";
import ConfirmModal from "../components/ConfirmModal";
import MultiSelectList from "../components/MultiSelectList";
import StatusBadge from "../components/StatusBadge";
import WeeklyScheduleGrid from "../components/WeeklyScheduleGrid";

function getMondayIso(dateStr) {
  const [y, m, d] = (dateStr || "2026-11-25").split("-").map(Number);
  const dt = new Date(y, (m || 1) - 1, d || 1);
  const day = dt.getDay();
  const diff = day === 0 ? -6 : 1 - day;
  dt.setDate(dt.getDate() + diff);
  const yy = dt.getFullYear();
  const mm = String(dt.getMonth() + 1).padStart(2, "0");
  const dd = String(dt.getDate()).padStart(2, "0");
  return `${yy}-${mm}-${dd}`;
}

/**
 * Lịch trực ban 2 cấp (100% tìm kiếm ứng viên trên SQL Server).
 */
export function DutySchedulePage({ user, toast }) {
  const capTruc =
    user.VaiTroThucTe === "TroLyTieuDoan" ? "TieuDoan" : "DaiDoi";
  const canEdit =
    (capTruc === "DaiDoi" && user.VaiTroThucTe === "ChiHuyDaiDoi") ||
    (capTruc === "TieuDoan" && user.VaiTroThucTe === "TroLyTieuDoan");

  const companyId = user?.MaDaiDoi || null;
  const [weekStart, setWeekStart] = useState(() =>
    getMondayIso(user.NgayLamViec)
  );
  const [schedules, setSchedules] = useState([]);
  const [scheduleUnit, setScheduleUnit] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [scheduleSearch, setScheduleSearch] = useState("");
  const [candidates, setCandidates] = useState([]);
  const [candidateUnit, setCandidateUnit] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [candidateSearch, setCandidateSearch] = useState("");
  const [loadingCandidates, setLoadingCandidates] = useState(false);
  const [saving, setSaving] = useState(false);

  const schedDsDaiDoi = scheduleUnit.daiDoiIds.join(",");
  const schedDsLcn = scheduleUnit.lcnIds.join(",");
  const candDsDaiDoi = candidateUnit.daiDoiIds.join(",");
  const candDsLcn = candidateUnit.lcnIds.join(",");
  const candDsPhong = candidateUnit.phongIds.join(",");

  const loadSchedules = useCallback(
    async (signal) => {
      const startDt = new Date(`${weekStart}T00:00:00`);
      const endDt = new Date(startDt);
      endDt.setDate(endDt.getDate() + 6);
      const denNgay = `${endDt.getFullYear()}-${String(endDt.getMonth() + 1).padStart(2, "0")}-${String(endDt.getDate()).padStart(2, "0")}`;

      try {
        const list = await api.getDutySchedule(
          {
            cap_truc: capTruc,
            ma_dai_doi: capTruc === "DaiDoi" ? companyId : null,
            ds_ma_dai_doi: capTruc === "TieuDoan" ? schedDsDaiDoi || null : null,
            ds_ma_lcn: capTruc === "DaiDoi" ? schedDsLcn || null : null,
            tu_ngay: weekStart,
            den_ngay: denNgay,
            tu_khoa: scheduleSearch || null,
          },
          signal
        );
        setSchedules(list || []);
      } catch (err) {
        if (err.name !== "AbortError") setSchedules([]);
      }
    },
    [weekStart, capTruc, companyId, schedDsDaiDoi, schedDsLcn, scheduleSearch]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadSchedules(controller.signal);
    return () => controller.abort();
  }, [loadSchedules]);

  useEffect(() => {
    if (!canEdit) return;
    const controller = new AbortController();
    setLoadingCandidates(true);
    const req =
      capTruc === "DaiDoi"
        ? api.getStudents(
            {
              ma_dai_doi: companyId,
              ds_ma_lcn: candDsLcn || null,
              ds_ma_phong: candDsPhong || null,
              tu_khoa: candidateSearch || null,
            },
            controller.signal
          )
        : api.getDutyOfficers(
            {
              ds_ma_dai_doi: candDsDaiDoi || null,
              tu_khoa: candidateSearch || null,
            },
            controller.signal
          );

    req
      .then((list) => setCandidates(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setCandidates([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingCandidates(false);
      });

    return () => controller.abort();
  }, [
    canEdit,
    capTruc,
    companyId,
    candDsDaiDoi,
    candDsLcn,
    candDsPhong,
    candidateSearch,
  ]);

  const handleAssign = async (ngayTruc, person) => {
    setSaving(true);
    try {
      const res = await api.manageDutySchedule({
        hanh_dong: "Them",
        ngay_truc: ngayTruc,
        cap_truc: capTruc,
        ma_dai_doi: capTruc === "DaiDoi" ? user.MaDaiDoi : null,
        ma_hv: capTruc === "DaiDoi" ? person.MaHV : null,
        ma_cb: capTruc === "TieuDoan" ? person.MaCB : null,
      });
      toast.success(res.ThongBao || "Đã phân công lịch trực ban.");
      await loadSchedules();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setSaving(false);
    }
  };

  const handleClear = async (ngayTruc) => {
    setSaving(true);
    try {
      const res = await api.manageDutySchedule({
        hanh_dong: "Xoa",
        ngay_truc: ngayTruc,
        cap_truc: capTruc,
        ma_dai_doi: capTruc === "DaiDoi" ? user.MaDaiDoi : null,
      });
      toast.success(res.ThongBao || "Đã xóa ca trực ban.");
      await loadSchedules();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setSaving(false);
    }
  };

  return (
    <WeeklyScheduleGrid
      referenceToday={user.NgayLamViec}
      weekStart={weekStart}
      onChangeWeekStart={setWeekStart}
      schedules={schedules}
      scheduleSearch={scheduleSearch}
      onScheduleSearchChange={setScheduleSearch}
      scheduleFilterSlot={
        <CascadingUnitFilters
          daiDoiIds={scheduleUnit.daiDoiIds}
          lcnIds={scheduleUnit.lcnIds}
          phongIds={scheduleUnit.phongIds}
          onChangeFilters={setScheduleUnit}
          showCompany={capTruc === "TieuDoan"}
          showClass={capTruc === "DaiDoi"}
          showRoom={false}
          showResetButton={false}
        />
      }
      candidates={candidates}
      candidateSearch={candidateSearch}
      onCandidateSearchChange={setCandidateSearch}
      candidateFilterSlot={
        <CascadingUnitFilters
          daiDoiIds={candidateUnit.daiDoiIds}
          lcnIds={candidateUnit.lcnIds}
          phongIds={candidateUnit.phongIds}
          onChangeFilters={setCandidateUnit}
          showCompany={capTruc === "TieuDoan"}
          showClass={capTruc === "DaiDoi"}
          showRoom={capTruc === "DaiDoi"}
          hasExtraFilters={Boolean(candidateSearch)}
          onResetAll={() => {
            setCandidateUnit({ daiDoiIds: [], lcnIds: [], phongIds: [] });
            setCandidateSearch("");
          }}
        />
      }
      loadingCandidates={loadingCandidates}
      highlightPersonId={!canEdit ? user.MaHV || user.MaCB : null}
      canEdit={canEdit}
      capTruc={capTruc}
      onAssign={handleAssign}
      onClear={handleClear}
      saving={saving}
    />
  );
}

/**
 * Quản lý tài khoản (100% tìm kiếm & lọc trên SQL Server, giữ selected khi tìm).
 */
export function AccountsManagementPage({ user, toast }) {
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const companyId = user?.MaDaiDoi || null;
  const isChief = user.VaiTroThucTe === "ThuTruongTieuDoan";
  const [accounts, setAccounts] = useState([]);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [filterRoleType, setFilterRoleType] = useState("");
  const [filterStatus, setFilterStatus] = useState(null); // null | true | false
  const [searchValue, setSearchValue] = useState("");
  const [loading, setLoading] = useState(false);

  const [selected, setSelected] = useState([]);
  const accountCacheRef = useRef(new Map());
  const [confirmState, setConfirmState] = useState(null);
  const [busy, setBusy] = useState(false);

  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");
  const dsMaLcnKey = unitFilters.lcnIds.join(",");
  const dsMaPhongKey = unitFilters.phongIds.join(",");

  const loadAccounts = useCallback(
    async (signal) => {
      setLoading(true);
      try {
        const list = await api.getAccounts(
          {
            ma_dai_doi: isChief ? null : companyId,
            ds_ma_dai_doi: isChief ? dsMaDaiDoiKey || null : null,
            ds_ma_lcn: dsMaLcnKey || null,
            ds_ma_phong: dsMaPhongKey || null,
            loai_nguoi_dung: filterRoleType || null,
            trang_thai: filterStatus,
            tu_khoa: searchValue || null,
          },
          signal
        );
        const rows = list || [];
        rows.forEach((acc) => accountCacheRef.current.set(acc.TenDangNhap, acc));
        setAccounts(rows);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      } finally {
        if (!signal?.aborted) setLoading(false);
      }
    },
    [
      isChief,
      dsMaDaiDoiKey,
      dsMaLcnKey,
      dsMaPhongKey,
      filterRoleType,
      filterStatus,
      searchValue,
      companyId,
    ]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadAccounts(controller.signal);
    return () => controller.abort();
  }, [loadAccounts]);

  const selectedTargets = selected.reduce((acc, username) => {
    const item = accountCacheRef.current.get(username);
    acc.push({
      id: username,
      title: item ? `${item.HoTen} (${item.TenDangNhap})` : username,
      subtitle: item ? `${item.DonViChucVu} • ${item.TenDaiDoi}` : "",
    });
    return acc;
  }, []);

  const handleSingleReset = async (acc, e) => {
    e.stopPropagation();
    setBusy(true);
    try {
      const res = await api.resetPasswordSingle(acc.TenDangNhap);
      toast.success(res.ThongBao || "Đã cấp lại mật khẩu mặc định.");
    } catch (err) {
      toast.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const handleSingleLockToggle = async (acc, e) => {
    e.stopPropagation();
    setBusy(true);
    try {
      const res = await api.lockAccountSingle(
        acc.TenDangNhap,
        !acc.TrangThaiHoatDong
      );
      toast.success(res.ThongBao || "Đã cập nhật trạng thái tài khoản.");
      await loadAccounts();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const runBatchAction = async () => {
    if (!confirmState) return;
    setBusy(true);
    try {
      let res;
      if (confirmState.type === "reset") {
        res = await api.batchResetPasswords(selected);
      } else {
        res = await api.batchLockAccounts(
          selected,
          confirmState.type === "unlock"
        );
      }
      toast.success(res.message);
      setSelected([]);
      setConfirmState(null);
      await loadAccounts();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <div className="space-y-4">
        <section className="lg-content-card flex flex-wrap items-center gap-2.5 p-4">
          <div className="flex items-center gap-2 text-xs font-semibold text-[var(--text-secondary)]">
            <KeyRound className="h-4 w-4 text-[var(--accent)]" />
            <span>Bộ lọc SQL:</span>
          </div>
          <CascadingUnitFilters
            daiDoiIds={unitFilters.daiDoiIds}
            lcnIds={unitFilters.lcnIds}
            phongIds={unitFilters.phongIds}
            onChangeFilters={setUnitFilters}
            hasExtraFilters={
              Boolean(filterRoleType || searchValue) || filterStatus !== null
            }
            onResetAll={() => {
              setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
              setFilterRoleType("");
              setFilterStatus(null);
              setSearchValue("");
            }}
          />
          {isChief && (
            <select
              value={filterRoleType}
              onChange={(e) => setFilterRoleType(e.target.value)}
              className="glass-input min-h-[36px] w-auto py-1 text-xs"
            >
              <option value="">Tất cả đối tượng</option>
              <option value="HocVien">Học viên</option>
              <option value="CanBo">Cán bộ</option>
            </select>
          )}
          <select
            value={
              filterStatus === null ? "" : filterStatus ? "true" : "false"
            }
            onChange={(e) => {
              const v = e.target.value;
              setFilterStatus(v === "" ? null : v === "true");
            }}
            className="glass-input min-h-[36px] w-auto py-1 text-xs"
          >
            <option value="">Tất cả trạng thái</option>
            <option value="true">Đang hoạt động</option>
            <option value="false">Đã khóa</option>
          </select>
        </section>

        <MultiSelectList
          title={
            isChief
              ? "Quản lý tài khoản toàn đơn vị"
              : `Quản lý tài khoản ${user.TenDaiDoi}`
          }
          subtitle="Tìm kiếm & lọc trực tiếp trên SQL Server; lựa chọn cũ được giữ nguyên."
          items={accounts}
          selectedIds={selected}
          onChangeSelection={setSelected}
          getKey={(acc) => acc.TenDangNhap}
          searchValue={searchValue}
          onSearchChange={setSearchValue}
          loading={loading}
          isDisabled={(acc) => !acc.CoTheKhoa}
          getDisabledReason={() => "Không thể tự khóa tài khoản đang đăng nhập"}
          maxHeightClass="max-h-[480px]"
          headerActions={
            <>
              <button
                type="button"
                disabled={busy || selected.length === 0}
                onClick={() => setConfirmState({ type: "reset" })}
                className="btn-glass text-xs"
              >
                <RotateCcw className="h-3.5 w-3.5" />
                <span>Reset MK ({selected.length})</span>
              </button>
              <button
                type="button"
                disabled={busy || selected.length === 0}
                onClick={() => setConfirmState({ type: "unlock" })}
                className="btn-glass text-xs text-[#0B6B49]"
              >
                <Unlock className="h-3.5 w-3.5" />
                <span>Mở khóa ({selected.length})</span>
              </button>
              <button
                type="button"
                disabled={busy || selected.length === 0}
                onClick={() => setConfirmState({ type: "lock" })}
                className="btn-danger text-xs"
              >
                <Lock className="h-3.5 w-3.5" />
                <span>Khóa ({selected.length})</span>
              </button>
            </>
          }
          renderItem={(acc) => (
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <div className="flex flex-wrap items-center gap-2">
                  <span className="text-sm font-semibold text-[var(--text-primary)]">
                    {acc.HoTen}
                  </span>
                  <span className="text-xs font-medium text-[var(--text-muted)] tabular-nums">
                    • {acc.TenDangNhap}
                  </span>
                  <StatusBadge
                    variant={acc.TrangThaiHoatDong ? "green" : "red"}
                    label={acc.TenTrangThai}
                  />
                </div>
                <div className="mt-0.5 text-xs text-[var(--text-muted)]">
                  {acc.TenLoaiNguoiDung} • {acc.DonViChucVu} • {acc.TenDaiDoi}
                </div>
              </div>

              <div
                className="flex items-center gap-1.5"
                onClick={(e) => e.stopPropagation()}
              >
                <button
                  type="button"
                  disabled={busy}
                  onClick={(e) => handleSingleReset(acc, e)}
                  className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                >
                  Reset MK
                </button>
                <button
                  type="button"
                  disabled={busy || !acc.CoTheKhoa}
                  onClick={(e) => handleSingleLockToggle(acc, e)}
                  className={`btn-glass min-h-[30px] px-2.5 text-[11px] ${
                    acc.TrangThaiHoatDong ? "text-[#A82020]" : "text-[#0B6B49]"
                  }`}
                >
                  {acc.TrangThaiHoatDong ? "Khóa" : "Mở khóa"}
                </button>
              </div>
            </div>
          )}
        />
      </div>

      <ConfirmModal
        open={Boolean(confirmState)}
        onClose={() => !busy && setConfirmState(null)}
        onConfirm={runBatchAction}
        loading={busy}
        tone={confirmState?.type === "lock" ? "danger" : "primary"}
        title={
          confirmState?.type === "reset"
            ? "Xác nhận reset mật khẩu hàng loạt"
            : confirmState?.type === "unlock"
              ? "Xác nhận mở khóa tài khoản hàng loạt"
              : "Xác nhận khóa tài khoản hàng loạt"
        }
        description={
          confirmState?.type === "reset"
            ? "Mật khẩu của các tài khoản dưới đây sẽ được cấp lại về số điện thoại đã đăng ký."
            : confirmState?.type === "unlock"
              ? "Các tài khoản dưới đây sẽ được phép đăng nhập trở lại."
              : "Các tài khoản bị khóa sẽ không thể đăng nhập hệ thống."
        }
        targets={selectedTargets}
      />
    </>
  );
}
