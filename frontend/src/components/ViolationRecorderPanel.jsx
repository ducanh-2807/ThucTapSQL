import { useCallback, useEffect, useRef, useState } from "react";
import {
  Check,
  ChevronDown,
  ChevronRight,
  DoorOpen,
  Edit3,
  Lock,
  Search,
  Trash2,
  Users,
} from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import CascadingUnitFilters from "./CascadingUnitFilters";
import ConfirmModal from "./ConfirmModal";
import GlassModal from "./GlassModal";
import MultiSelectList from "./MultiSelectList";
import RoomPreviewCard from "./RoomPreviewCard";
import StatusBadge from "./StatusBadge";
import { MultiWeekFilter } from "./WeekFilters";

function formatTimeVi(iso) {
  if (!iso) return "";
  const dt = new Date(iso);
  if (Number.isNaN(dt.getTime())) return iso;
  return dt.toLocaleString("vi-VN", {
    day: "2-digit",
    month: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  });
}

/**
 * Panel tái sử dụng cho Trực ban, Chỉ huy Đại đội & Thủ trưởng Tiểu đoàn.
 * - Ghi nhận lỗi mới: tự động ghi vào tuần hiện tại theo ngày hệ thống (@MaTuan = null).
 * - Chế độ chọn HV khi chấm cá nhân hỗ trợ 2 tab: "Xem theo cá nhân" | "Xem theo phòng" (giữ nguyên selectedHVs).
 * - Nhật ký/Danh sách lỗi: lọc 1 hoặc nhiều tuần qua MultiWeekFilter (ds_ma_tuan) + khóa sửa/xóa khi TuanDaQua / CoTheSua=false / CoTheXoa=false.
 */
export default function ViolationRecorderPanel({
  user,
  toast,
  capCham,
  maDaiDoiScope = null,
  allowCreate = true,
  onlyMyTodayLog = false,
  asDuty = false,
  onAfterMutate,
}) {
  const { weeks, currentWeekId, systemToday } = useAuth();
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const workingDate = systemToday?.NgayHienTai || user?.NgayLamViec || null;

  const [subMode, setSubMode] = useState("personal");
  // 2 chế độ chọn học viên khi chấm cá nhân: 'person' | 'room'
  const [hvPickerMode, setHvPickerMode] = useState("person");
  const [pickerUnit, setPickerUnit] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });

  // Chế độ Xem theo cá nhân (SQL /api/students)
  const [students, setStudents] = useState([]);
  const [hvSearch, setHvSearch] = useState("");
  const [loadingHVs, setLoadingHVs] = useState(false);

  // Chế độ Xem theo phòng trong Chấm cá nhân (SQL /api/rooms + /api/students?ma_phong=...)
  const [personalRooms, setPersonalRooms] = useState([]);
  const [personalRoomSearchInput, setPersonalRoomSearchInput] = useState("");
  const personalRoomSearch = useDebouncedValue(personalRoomSearchInput, 280);
  const [loadingPersonalRooms, setLoadingPersonalRooms] = useState(false);
  const [expandedPersonalRoomIds, setExpandedPersonalRoomIds] = useState([]);
  const [roomMembersMap, setRoomMembersMap] = useState({});

  // Chế độ Chấm nội vụ phòng (/api/rooms)
  const [rooms, setRooms] = useState([]);
  const [roomSearchInput, setRoomSearchInput] = useState("");
  const roomSearch = useDebouncedValue(roomSearchInput, 280);
  const [onlyMixedRooms, setOnlyMixedRooms] = useState(null); // null | true
  const [loadingRooms, setLoadingRooms] = useState(false);

  // Danh mục lỗi (/api/error-catalog)
  const [errorsList, setErrorsList] = useState([]);
  const [errorSearch, setErrorSearch] = useState("");
  const [errorGroupFilter, setErrorGroupFilter] = useState("CaNhan");
  const [laLoiLonFilter, setLaLoiLonFilter] = useState(null);
  const [loadingErrors, setLoadingErrors] = useState(false);

  // Dữ liệu dropdown Modal Sửa
  const [editStudents, setEditStudents] = useState([]);
  const [editErrorsPersonal, setEditErrorsPersonal] = useState([]);
  const [editErrorsRoom, setEditErrorsRoom] = useState([]);

  // Selections (giữ nguyên khi đổi tab Cá nhân <-> Phòng hoặc đổi bộ lọc)
  const [selectedHVs, setSelectedHVs] = useState([]);
  const [selectedRooms, setSelectedRooms] = useState([]);
  const [selectedErrors, setSelectedErrors] = useState([]);
  const [ghiChu, setGhiChu] = useState("");
  const [submitting, setSubmitting] = useState(false);

  // Nhật ký / Danh sách lỗi (Cá nhân & Phòng) - MultiWeekFilter & khóa tuần đã qua
  const [logMode, setLogMode] = useState("personal");
  const [logUnit, setLogUnit] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [logNhomLoi, setLogNhomLoi] = useState("");
  const [selectedWeekIds, setSelectedWeekIds] = useState(() =>
    currentWeekId ? [currentWeekId] : []
  );
  const weekFilterInitRef = useRef(Boolean(currentWeekId));
  const [logSearchInput, setLogSearchInput] = useState("");
  const logSearch = useDebouncedValue(logSearchInput, 280);
  const [personalLogs, setPersonalLogs] = useState([]);
  const [roomLogs, setRoomLogs] = useState([]);
  const [selectedDeleteIds, setSelectedDeleteIds] = useState([]);
  const deleteCacheRef = useRef(new Map());
  const [confirmDeleteOpen, setConfirmDeleteOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);

  // Modal sửa từng dòng
  const [editingRow, setEditingRow] = useState(null);
  const [editHv, setEditHv] = useState("");
  const [editLoi, setEditLoi] = useState("");
  const [editGhiChu, setEditGhiChu] = useState("");
  const [savingEdit, setSavingEdit] = useState(false);

  useEffect(() => {
    if (!weekFilterInitRef.current && currentWeekId) {
      weekFilterInitRef.current = true;
      setSelectedWeekIds([currentWeekId]);
    }
  }, [currentWeekId]);

  const pickerDsDaiDoi = pickerUnit.daiDoiIds.join(",");
  const pickerDsLcn = pickerUnit.lcnIds.join(",");
  const pickerDsPhong = pickerUnit.phongIds.join(",");

  const logDsDaiDoi = logUnit.daiDoiIds.join(",");
  const logDsLcn = logUnit.lcnIds.join(",");
  const logDsPhong = logUnit.phongIds.join(",");

  // 1. Nạp options cho Modal Sửa theo scope Đại đội / Tiểu đoàn
  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      api.getStudents(
        { ma_dai_doi: maDaiDoiScope, as_duty: asDuty ? 1 : undefined },
        controller.signal
      ),
      api.getErrorCatalog(
        { nhom_loi: "CaNhan", bao_gom_nvcn00: false },
        controller.signal
      ),
      api.getErrorCatalog(
        { nhom_loi: "NoiVuTapThe", bao_gom_nvcn00: false },
        controller.signal
      ),
    ])
      .then(([hvs, ep, er]) => {
        setEditStudents(hvs || []);
        setEditErrorsPersonal(ep || []);
        setEditErrorsRoom(er || []);
      })
      .catch(() => {});
    return () => controller.abort();
  }, [maDaiDoiScope, asDuty]);

  // 2A. Chế độ "Xem theo cá nhân": lọc trực tiếp trên SQL Server
  useEffect(() => {
    if (!allowCreate || subMode !== "personal" || hvPickerMode !== "person")
      return;
    const controller = new AbortController();
    setLoadingHVs(true);
    api
      .getStudents(
        {
          ma_dai_doi: maDaiDoiScope,
          ds_ma_dai_doi: pickerDsDaiDoi || null,
          ds_ma_lcn: pickerDsLcn || null,
          ds_ma_phong: pickerDsPhong || null,
          tu_khoa: hvSearch || null,
          as_duty: asDuty ? 1 : undefined,
        },
        controller.signal
      )
      .then((data) => setStudents(data || []))
      .catch((err) => {
        if (err.name !== "AbortError") setStudents([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingHVs(false);
      });
    return () => controller.abort();
  }, [
    allowCreate,
    subMode,
    hvPickerMode,
    maDaiDoiScope,
    pickerDsDaiDoi,
    pickerDsLcn,
    pickerDsPhong,
    hvSearch,
    asDuty,
  ]);

  // 2B. Chế độ "Xem theo phòng" khi chấm cá nhân: gọi /api/rooms với ds_ma_dai_doi, ds_ma_lcn, tu_khoa
  useEffect(() => {
    if (!allowCreate || subMode !== "personal" || hvPickerMode !== "room")
      return;
    const controller = new AbortController();
    setLoadingPersonalRooms(true);
    api
      .getRooms(
        {
          ma_dai_doi: maDaiDoiScope,
          ds_ma_dai_doi: pickerDsDaiDoi || null,
          ds_ma_lcn: pickerDsLcn || null,
          tu_khoa: personalRoomSearch || null,
          as_duty: asDuty ? 1 : undefined,
        },
        controller.signal
      )
      .then((data) => setPersonalRooms(data || []))
      .catch((err) => {
        if (err.name !== "AbortError") setPersonalRooms([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingPersonalRooms(false);
      });
    return () => controller.abort();
  }, [
    allowCreate,
    subMode,
    hvPickerMode,
    maDaiDoiScope,
    pickerDsDaiDoi,
    pickerDsLcn,
    personalRoomSearch,
    asDuty,
  ]);

  const toggleExpandPersonalRoom = async (maPhong) => {
    const isExpanded = expandedPersonalRoomIds.includes(maPhong);
    if (isExpanded) {
      setExpandedPersonalRoomIds((prev) => prev.filter((id) => id !== maPhong));
      return;
    }
    setExpandedPersonalRoomIds((prev) => [...prev, maPhong]);
    setRoomMembersMap((prev) => ({
      ...prev,
      [maPhong]: { loading: true, items: prev[maPhong]?.items || [] },
    }));
    try {
      const list = await api.getStudents({
        ma_phong: maPhong,
        as_duty: asDuty ? 1 : undefined,
      });
      setRoomMembersMap((prev) => ({
        ...prev,
        [maPhong]: { loading: false, items: list || [] },
      }));
    } catch {
      setRoomMembersMap((prev) => ({
        ...prev,
        [maPhong]: { loading: false, items: [] },
      }));
    }
  };

  const selectWholeRoom = (maPhong) => {
    const members = roomMembersMap[maPhong]?.items || [];
    if (members.length === 0) return;
    setSelectedHVs((prev) => {
      const next = new Set(prev);
      members.forEach((m) => next.add(m.MaHV));
      return Array.from(next);
    });
  };

  const clearWholeRoom = (maPhong) => {
    const members = roomMembersMap[maPhong]?.items || [];
    if (members.length === 0) return;
    const roomIds = new Set(members.map((m) => m.MaHV));
    setSelectedHVs((prev) => prev.filter((id) => !roomIds.has(id)));
  };

  // 3. Chế độ "Chấm nội vụ phòng": gọi /api/rooms
  useEffect(() => {
    if (!allowCreate || subMode !== "room") return;
    const controller = new AbortController();
    setLoadingRooms(true);
    api
      .getRooms(
        {
          ma_dai_doi: maDaiDoiScope,
          ds_ma_dai_doi: pickerDsDaiDoi || null,
          ds_ma_lcn: pickerDsLcn || null,
          chi_lay_phong_ghep: onlyMixedRooms,
          tu_khoa: roomSearch || null,
          as_duty: asDuty ? 1 : undefined,
        },
        controller.signal
      )
      .then((data) => setRooms(data || []))
      .catch((err) => {
        if (err.name !== "AbortError") setRooms([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingRooms(false);
      });
    return () => controller.abort();
  }, [
    allowCreate,
    subMode,
    maDaiDoiScope,
    pickerDsDaiDoi,
    pickerDsLcn,
    onlyMixedRooms,
    roomSearch,
    asDuty,
  ]);

  // 4. Danh mục lỗi lọc 100% trên SQL Server
  useEffect(() => {
    if (!allowCreate) return;
    const controller = new AbortController();
    setLoadingErrors(true);
    const nhomLoiParam =
      subMode === "room" ? "NoiVuTapThe" : errorGroupFilter;
    api
      .getErrorCatalog(
        {
          nhom_loi: nhomLoiParam,
          bao_gom_nvcn00: false,
          la_loi_lon: subMode === "personal" ? laLoiLonFilter : null,
          tu_khoa: errorSearch || null,
        },
        controller.signal
      )
      .then((data) => setErrorsList(data || []))
      .catch((err) => {
        if (err.name !== "AbortError") setErrorsList([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingErrors(false);
      });
    return () => controller.abort();
  }, [allowCreate, subMode, errorGroupFilter, laLoiLonFilter, errorSearch]);

  // 5. Nhật ký / Danh sách lỗi (hỗ trợ lọc nhiều tuần với !onlyMyTodayLog)
  const dsMaTuanKey = selectedWeekIds.join(",");

  const loadLogs = useCallback(
    async (signal) => {
      if (onlyMyTodayLog && !currentWeekId) return;
      if (!onlyMyTodayLog && !weekFilterInitRef.current && !currentWeekId) return;
      try {
        const weekQuery = onlyMyTodayLog
          ? { ma_tuan: currentWeekId }
          : { ds_ma_tuan: dsMaTuanKey || null };

        const [pRows, rRows] = await Promise.all([
          api.getPersonalViolations(
            {
              ...weekQuery,
              ma_dai_doi: maDaiDoiScope,
              ds_ma_dai_doi: logDsDaiDoi || null,
              ds_ma_lcn: logDsLcn || null,
              ds_ma_phong: logDsPhong || null,
              nhom_loi: logNhomLoi || null,
              cap_cham: capCham,
              ngay_ghi_nhan: onlyMyTodayLog ? workingDate : null,
              chi_lay_loi_goc: true,
              chi_cua_toi: onlyMyTodayLog,
              as_duty: asDuty,
              tu_khoa: logSearch || null,
            },
            signal
          ),
          api.getRoomViolations(
            {
              ...weekQuery,
              ma_dai_doi: maDaiDoiScope,
              ds_ma_dai_doi: logDsDaiDoi || null,
              ds_ma_lcn: logDsLcn || null,
              ds_ma_phong: logDsPhong || null,
              cap_cham: capCham,
              ngay_ghi_nhan: onlyMyTodayLog ? workingDate : null,
              chi_cua_toi: onlyMyTodayLog,
              as_duty: asDuty,
              tu_khoa: logSearch || null,
            },
            signal
          ),
        ]);
        const pList = pRows || [];
        const rList = rRows || [];
        pList.forEach((row) => deleteCacheRef.current.set(`CaNhan:${row.MaVP}`, row));
        rList.forEach((row) => deleteCacheRef.current.set(`Phong:${row.MaVPP}`, row));
        setPersonalLogs(pList);
        setRoomLogs(rList);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [
      currentWeekId,
      dsMaTuanKey,
      maDaiDoiScope,
      logDsDaiDoi,
      logDsLcn,
      logDsPhong,
      logNhomLoi,
      capCham,
      onlyMyTodayLog,
      workingDate,
      asDuty,
      logSearch,
    ]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadLogs(controller.signal);
    return () => controller.abort();
  }, [loadLogs]);

  const handleRecordBatch = async () => {
    setSubmitting(true);
    try {
      if (subMode === "personal") {
        // Truyền ma_tuan: null để SQL Server tự động ghi vào tuần hiện tại theo GETDATE()
        const res = await api.batchPersonalViolations({
          hv_ids: selectedHVs,
          loi_ids: selectedErrors,
          ma_tuan: null,
          cap_cham: capCham,
          ghi_chu: ghiChu.trim() || null,
        });
        toastRef.current?.success(res.message);
        setSelectedHVs([]);
        setSelectedErrors([]);
        setGhiChu("");
      } else {
        const res = await api.batchRoomViolations({
          phong_ids: selectedRooms,
          loi_ids: selectedErrors,
          ma_tuan: null,
          cap_cham: capCham,
        });
        toastRef.current?.success(res.message);
        setSelectedRooms([]);
        setSelectedErrors([]);
      }
      await Promise.all([loadLogs(), onAfterMutate?.()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setSubmitting(false);
    }
  };

  const activeLogList = logMode === "personal" ? personalLogs : roomLogs;
  const activeKeyField = logMode === "personal" ? "MaVP" : "MaVPP";
  const cachePrefix = logMode === "personal" ? "CaNhan" : "Phong";

  const deleteTargets = selectedDeleteIds.reduce((acc, id) => {
    const row = deleteCacheRef.current.get(`${cachePrefix}:${id}`);
    if (row) {
      acc.push({
        id,
        title:
          logMode === "personal"
            ? `${row.HoTen} (${row.MaHV}) — ${row.TenLoi}`
            : `${row.TenPhong} — ${row.TenLoi}`,
        subtitle: `${formatTimeVi(
          logMode === "personal" ? row.ThoiGianViPham : row.ThoiGianCham
        )} • ${row.TenCapCham}`,
      });
    }
    return acc;
  }, []);

  const handleBatchDelete = async () => {
    setDeleting(true);
    try {
      const res = await api.batchDeleteViolations({
        loai_bang: logMode === "personal" ? "CaNhan" : "Phong",
        ids: selectedDeleteIds,
        cap_cham: capCham,
      });
      toastRef.current?.success(res.message);
      setSelectedDeleteIds([]);
      setConfirmDeleteOpen(false);
      await Promise.all([loadLogs(), onAfterMutate?.()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setDeleting(false);
    }
  };

  const openEditModal = (row, type) => {
    setEditingRow({ type, row });
    setEditHv(row.MaHV || "");
    setEditLoi(row.MaLoi || "");
    setEditGhiChu(row.GhiChu || "");
  };

  const handleSaveEdit = async (e) => {
    e.preventDefault();
    if (!editingRow) return;
    setSavingEdit(true);
    try {
      const isPersonal = editingRow.type === "personal";
      const recordId = isPersonal ? editingRow.row.MaVP : editingRow.row.MaVPP;
      const res = await api.updateViolation(
        isPersonal ? "CaNhan" : "Phong",
        recordId,
        {
          ma_hv_moi: isPersonal ? editHv : null,
          ma_loi_moi: editLoi,
          ghi_chu_moi: isPersonal ? editGhiChu : null,
          cap_cham: capCham,
        }
      );
      toastRef.current?.success(res.ThongBao || "Đã cập nhật bản ghi vi phạm.");
      setEditingRow(null);
      await Promise.all([loadLogs(), onAfterMutate?.()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setSavingEdit(false);
    }
  };

  const personPickerFilters = (
    <CascadingUnitFilters
      daiDoiIds={pickerUnit.daiDoiIds}
      lcnIds={pickerUnit.lcnIds}
      phongIds={pickerUnit.phongIds}
      onChangeFilters={setPickerUnit}
      asDuty={asDuty}
      hasExtraFilters={Boolean(hvSearch)}
      onResetAll={() => {
        setPickerUnit({ daiDoiIds: [], lcnIds: [], phongIds: [] });
        setHvSearch("");
      }}
    />
  );

  const roomPickerFilters = (
    <CascadingUnitFilters
      daiDoiIds={pickerUnit.daiDoiIds}
      lcnIds={pickerUnit.lcnIds}
      phongIds={pickerUnit.phongIds}
      onChangeFilters={setPickerUnit}
      showRoom={false}
      asDuty={asDuty}
      hasExtraFilters={Boolean(
        subMode === "room"
          ? roomSearchInput || onlyMixedRooms !== null
          : personalRoomSearchInput
      )}
      onResetAll={() => {
        setPickerUnit({ daiDoiIds: [], lcnIds: [], phongIds: [] });
        setPersonalRoomSearchInput("");
        setRoomSearchInput("");
        setOnlyMixedRooms(null);
      }}
    />
  );

  const selectedHvSet = new Set(selectedHVs);

  return (
    <div className="space-y-5">
      {allowCreate && (
        <div className="space-y-4">
          <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4 sm:p-5">
            <div>
              <h3 className="text-base font-bold text-[var(--text-primary)]">
                Ghi nhận lỗi mới (
                {capCham === "TieuDoan" ? "Cấp Tiểu đoàn" : "Cấp Đại đội"} • Tuần hiện tại)
              </h3>
              <p className="text-xs text-[var(--text-muted)]">
                Tích chọn nhiều đối tượng × nhiều lỗi (giữ nguyên các mục đã chọn khi tìm kiếm hoặc đổi chế độ xem).
              </p>
            </div>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => {
                  setSubMode("personal");
                  setSelectedErrors([]);
                  setErrorSearch("");
                }}
                className={
                  subMode === "personal" ? "btn-primary text-xs" : "btn-glass text-xs"
                }
              >
                Chấm cá nhân
              </button>
              <button
                type="button"
                onClick={() => {
                  setSubMode("room");
                  setSelectedErrors([]);
                  setErrorSearch("");
                }}
                className={
                  subMode === "room" ? "btn-primary text-xs" : "btn-glass text-xs"
                }
              >
                Chấm nội vụ phòng
              </button>
            </div>
          </section>

          <div className="grid gap-4 lg:grid-cols-2">
            {subMode === "personal" ? (
              hvPickerMode === "person" ? (
                <MultiSelectList
                  title="Chọn học viên"
                  subtitle="Tìm kiếm trực tiếp trên SQL Server; lựa chọn cũ được giữ nguyên."
                  items={students}
                  selectedIds={selectedHVs}
                  onChangeSelection={setSelectedHVs}
                  getKey={(hv) => hv.MaHV}
                  searchValue={hvSearch}
                  onSearchChange={setHvSearch}
                  loading={loadingHVs}
                  filterControls={personPickerFilters}
                  headerActions={
                    <div className="flex items-center gap-1 rounded-full bg-black/[0.05] p-1">
                      <button
                        type="button"
                        onClick={() => setHvPickerMode("person")}
                        className="inline-flex items-center gap-1 rounded-full bg-[var(--accent)] px-2.5 py-1 text-[11px] font-semibold text-white"
                      >
                        <Users className="h-3 w-3" />
                        <span>Xem theo cá nhân</span>
                      </button>
                      <button
                        type="button"
                        onClick={() => setHvPickerMode("room")}
                        className="inline-flex items-center gap-1 rounded-full px-2.5 py-1 text-[11px] font-semibold text-[var(--text-secondary)] hover:bg-white/70"
                      >
                        <DoorOpen className="h-3 w-3" />
                        <span>Xem theo phòng</span>
                      </button>
                    </div>
                  }
                  renderItem={(hv) => (
                    <div className="flex items-center justify-between gap-2">
                      <div>
                        <span className="text-sm font-semibold text-[var(--text-primary)]">
                          {hv.HoTen}
                        </span>
                        <span className="ml-1.5 text-xs text-[var(--text-muted)] tabular-nums">
                          • {hv.MaHV}
                        </span>
                        <div className="text-xs text-[var(--text-secondary)]">
                          {hv.TenLCN} • {hv.TenPhong}
                        </div>
                      </div>
                      <StatusBadge
                        variant={hv.DangCoMat ? "green" : "yellow"}
                        label={hv.TrangThai}
                      />
                    </div>
                  )}
                />
              ) : (
                /* Chế độ Xem theo phòng trong Chấm cá nhân */
                <section className="lg-content-card flex flex-col p-4 sm:p-5">
                  <div className="flex flex-wrap items-start justify-between gap-2">
                    <div>
                      <div className="flex items-center gap-2">
                        <h3 className="text-base font-bold text-[var(--text-primary)]">
                          Chọn học viên theo phòng
                        </h3>
                        <span className="rounded-full bg-[var(--accent-soft)] px-2.5 py-0.5 text-xs font-semibold text-[var(--accent)] tabular-nums">
                          Đã chọn {selectedHVs.length}
                        </span>
                      </div>
                      <p className="mt-0.5 text-xs text-[var(--text-muted)]">
                        Mở phòng để xem học viên từ SQL và chọn lẻ hoặc chọn cả phòng.
                      </p>
                    </div>

                    <div className="flex flex-wrap items-center gap-1.5">
                      <div className="flex items-center gap-1 rounded-full bg-black/[0.05] p-1">
                        <button
                          type="button"
                          onClick={() => setHvPickerMode("person")}
                          className="inline-flex items-center gap-1 rounded-full px-2.5 py-1 text-[11px] font-semibold text-[var(--text-secondary)] hover:bg-white/70"
                        >
                          <Users className="h-3 w-3" />
                          <span>Xem theo cá nhân</span>
                        </button>
                        <button
                          type="button"
                          onClick={() => setHvPickerMode("room")}
                          className="inline-flex items-center gap-1 rounded-full bg-[var(--accent)] px-2.5 py-1 text-[11px] font-semibold text-white"
                        >
                          <DoorOpen className="h-3 w-3" />
                          <span>Xem theo phòng</span>
                        </button>
                      </div>
                      {selectedHVs.length > 0 && (
                        <button
                          type="button"
                          onClick={() => setSelectedHVs([])}
                          className="btn-glass text-xs"
                        >
                          Bỏ chọn tất cả
                        </button>
                      )}
                    </div>
                  </div>

                  <div className="mt-3 flex flex-wrap items-center gap-2">
                    {roomPickerFilters}
                    <div className="relative min-w-[200px] flex-1">
                      <Search
                        aria-hidden="true"
                        className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                      />
                      <input
                        type="text"
                        value={personalRoomSearchInput}
                        onChange={(e) => setPersonalRoomSearchInput(e.target.value)}
                        placeholder="Tìm tên phòng hoặc tên/MaHV trong phòng..."
                        className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
                      />
                    </div>
                  </div>

                  <div className="mt-3 max-h-[430px] space-y-2 overflow-y-auto pr-1">
                    {loadingPersonalRooms ? (
                      <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
                        Đang tìm kiếm phòng trên SQL Server...
                      </div>
                    ) : personalRooms.length === 0 ? (
                      <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
                        Không tìm thấy phòng phù hợp.
                      </div>
                    ) : (
                      personalRooms.map((room) => {
                        const expanded = expandedPersonalRoomIds.includes(
                          room.MaPhong
                        );
                        const memberEntry = roomMembersMap[room.MaPhong];
                        const members = memberEntry?.items || [];

                        return (
                          <div
                            key={room.MaPhong}
                            className="rounded-2xl border border-black/[0.08] bg-white/95"
                          >
                            <div className="flex flex-wrap items-center justify-between gap-2 px-3.5 py-2.5">
                              <button
                                type="button"
                                onClick={() => toggleExpandPersonalRoom(room.MaPhong)}
                                className="flex min-w-0 flex-1 items-center gap-2 text-left"
                              >
                                {expanded ? (
                                  <ChevronDown className="h-4 w-4 shrink-0 text-[var(--accent)]" />
                                ) : (
                                  <ChevronRight className="h-4 w-4 shrink-0 text-[var(--text-muted)]" />
                                )}
                                <div className="min-w-0">
                                  <div className="flex flex-wrap items-center gap-1.5">
                                    <span className="text-sm font-semibold text-[var(--text-primary)]">
                                      {room.TenPhong}
                                    </span>
                                    {room.LaPhongGhep && (
                                      <span className="status-badge status-badge--yellow">
                                        Phòng ghép
                                      </span>
                                    )}
                                  </div>
                                  <div className="text-xs text-[var(--text-muted)] tabular-nums">
                                    {room.TenDaiDoi} • Có mặt {room.SoCoMat}/
                                    {room.TongQuanSo}
                                  </div>
                                </div>
                              </button>

                              {expanded && members.length > 0 && (
                                <div className="flex items-center gap-1.5">
                                  <button
                                    type="button"
                                    onClick={() => selectWholeRoom(room.MaPhong)}
                                    className="rounded-full bg-[var(--accent-soft)] px-2.5 py-1 text-[11px] font-semibold text-[var(--accent)] hover:opacity-90"
                                  >
                                    Chọn cả phòng
                                  </button>
                                  <button
                                    type="button"
                                    onClick={() => clearWholeRoom(room.MaPhong)}
                                    className="rounded-full bg-black/[0.05] px-2.5 py-1 text-[11px] font-semibold text-[var(--text-secondary)] hover:bg-black/[0.09]"
                                  >
                                    Bỏ chọn phòng
                                  </button>
                                </div>
                              )}
                            </div>

                            {expanded && (
                              <div className="border-t border-black/[0.06] bg-black/[0.015] px-3.5 py-2.5">
                                {memberEntry?.loading ? (
                                  <div className="py-2 text-xs text-[var(--text-muted)]">
                                    Đang tải học viên trong phòng từ SQL...
                                  </div>
                                ) : members.length === 0 ? (
                                  <div className="py-2 text-xs text-[var(--text-muted)]">
                                    Phòng hiện chưa có học viên.
                                  </div>
                                ) : (
                                  <div className="space-y-1.5">
                                    {members.map((hv) => {
                                      const checked = selectedHvSet.has(hv.MaHV);
                                      return (
                                        <div
                                          key={hv.MaHV}
                                          role="checkbox"
                                          aria-checked={checked}
                                          tabIndex={0}
                                          onClick={() =>
                                            setSelectedHVs((prev) =>
                                              prev.includes(hv.MaHV)
                                                ? prev.filter((id) => id !== hv.MaHV)
                                                : [...prev, hv.MaHV]
                                            )
                                          }
                                          onKeyDown={(e) => {
                                            if (e.key === " " || e.key === "Enter") {
                                              e.preventDefault();
                                              setSelectedHVs((prev) =>
                                                prev.includes(hv.MaHV)
                                                  ? prev.filter((id) => id !== hv.MaHV)
                                                  : [...prev, hv.MaHV]
                                              );
                                            }
                                          }}
                                          className={`flex cursor-pointer items-center justify-between gap-2 rounded-xl border px-3 py-2 text-xs transition ${
                                            checked
                                              ? "border-[var(--accent)] bg-[var(--accent-soft)]"
                                              : "border-black/[0.06] bg-white hover:border-[var(--accent-ring)]"
                                          }`}
                                        >
                                          <div className="flex items-center gap-2.5">
                                            <span
                                              className={`flex h-4.5 w-4.5 shrink-0 items-center justify-center rounded-md border ${
                                                checked
                                                  ? "border-[var(--accent)] bg-[var(--accent)] text-white"
                                                  : "border-black/25 bg-white"
                                              }`}
                                            >
                                              {checked && <Check className="h-3 w-3" />}
                                            </span>
                                            <div>
                                              <span className="font-semibold text-[var(--text-primary)]">
                                                {hv.HoTen}
                                              </span>
                                              <span className="ml-1.5 text-[var(--text-muted)] tabular-nums">
                                                • {hv.MaHV}
                                              </span>
                                              <div className="text-[11px] text-[var(--text-muted)]">
                                                {hv.TenLCN}
                                              </div>
                                            </div>
                                          </div>
                                          <StatusBadge
                                            variant={hv.DangCoMat ? "green" : "yellow"}
                                            label={hv.TrangThai}
                                          />
                                        </div>
                                      );
                                    })}
                                  </div>
                                )}
                              </div>
                            )}
                          </div>
                        );
                      })
                    )}
                  </div>
                </section>
              )
            ) : (
              /* Chấm nội vụ tập thể phòng */
              <section className="lg-content-card flex flex-col p-4 sm:p-5">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <div className="flex items-center gap-2">
                      <h3 className="text-base font-bold text-[var(--text-primary)]">
                        Chọn phòng ở
                      </h3>
                      <span className="rounded-full bg-[var(--accent-soft)] px-2.5 py-0.5 text-xs font-semibold text-[var(--accent)] tabular-nums">
                        Đã chọn {selectedRooms.length}
                      </span>
                    </div>
                    <p className="mt-0.5 text-xs text-[var(--text-muted)]">
                      Tìm phòng &amp; lọc phòng ghép trên SQL Server; bấm &quot;Xem thành viên&quot; để kiểm tra liên đới.
                    </p>
                  </div>
                  <div className="flex flex-wrap items-center gap-1.5">
                    {roomPickerFilters}
                    <button
                      type="button"
                      onClick={() =>
                        setOnlyMixedRooms((prev) => (prev === true ? null : true))
                      }
                      className={
                        onlyMixedRooms === true
                          ? "btn-primary text-xs"
                          : "btn-glass text-xs"
                      }
                    >
                      Chỉ phòng ghép
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        const next = new Set(selectedRooms);
                        rooms.forEach((r) => next.add(r.MaPhong));
                        setSelectedRooms(Array.from(next));
                      }}
                      disabled={rooms.length === 0}
                      className="btn-glass text-xs"
                    >
                      Chọn đang hiện ({rooms.length})
                    </button>
                    {selectedRooms.length > 0 && (
                      <button
                        type="button"
                        onClick={() => setSelectedRooms([])}
                        className="btn-glass text-xs"
                      >
                        Bỏ chọn
                      </button>
                    )}
                  </div>
                </div>

                <div className="relative mt-3">
                  <Search
                    aria-hidden="true"
                    className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                  />
                  <input
                    type="text"
                    value={roomSearchInput}
                    onChange={(e) => setRoomSearchInput(e.target.value)}
                    placeholder="Tìm trên SQL theo tên phòng hoặc tên HV..."
                    className="glass-input glass-input--with-icon"
                  />
                </div>

                <div className="mt-3 max-h-[390px] space-y-2 overflow-y-auto pr-1">
                  {loadingRooms ? (
                    <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
                      Đang truy vấn phòng từ SQL Server...
                    </div>
                  ) : rooms.length === 0 ? (
                    <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
                      Không tìm thấy phòng phù hợp.
                    </div>
                  ) : (
                    rooms.map((room) => (
                      <RoomPreviewCard
                        key={room.MaPhong}
                        room={room}
                        selected={selectedRooms.includes(room.MaPhong)}
                        onToggleSelect={(r) =>
                          setSelectedRooms((prev) =>
                            prev.includes(r.MaPhong)
                              ? prev.filter((id) => id !== r.MaPhong)
                              : [...prev, r.MaPhong]
                          )
                        }
                      />
                    ))
                  )}
                </div>
              </section>
            )}

            <div className="space-y-3">
              <MultiSelectList
                title={
                  subMode === "personal"
                    ? "Chọn lỗi cá nhân"
                    : "Chọn lỗi nội vụ phòng"
                }
                items={errorsList}
                selectedIds={selectedErrors}
                onChangeSelection={setSelectedErrors}
                getKey={(err) => err.MaLoi}
                searchValue={errorSearch}
                onSearchChange={setErrorSearch}
                loading={loadingErrors}
                filterControls={
                  subMode === "personal" ? (
                    <button
                      type="button"
                      onClick={() =>
                        setLaLoiLonFilter((prev) => (prev === true ? null : true))
                      }
                      className={
                        laLoiLonFilter === true
                          ? "btn-danger text-xs"
                          : "btn-glass text-xs"
                      }
                    >
                      Chỉ lỗi lớn
                    </button>
                  ) : null
                }
                headerActions={
                  <div className="flex flex-wrap items-center gap-1.5">
                    {subMode === "personal" && (
                      <>
                        {[
                          { id: "CaNhan", label: "Tất cả" },
                          { id: "ViPham", label: "Kỷ luật" },
                          { id: "NoiVuCaNhan", label: "Nội vụ cá nhân" },
                        ].map((g) => (
                          <button
                            key={g.id}
                            type="button"
                            onClick={() => setErrorGroupFilter(g.id)}
                            className={`rounded-full px-2.5 py-1 text-[11px] font-semibold transition ${
                              errorGroupFilter === g.id
                                ? "bg-[var(--accent)] text-white"
                                : "bg-black/[0.05] text-[var(--text-secondary)] hover:bg-black/[0.09]"
                            }`}
                          >
                            {g.label}
                          </button>
                        ))}
                      </>
                    )}
                    <button
                      type="button"
                      disabled={
                        submitting ||
                        selectedErrors.length === 0 ||
                        (subMode === "personal"
                          ? selectedHVs.length === 0
                          : selectedRooms.length === 0)
                      }
                      onClick={handleRecordBatch}
                      className="btn-primary text-xs"
                    >
                      {submitting
                        ? "Đang ghi nhận..."
                        : `Ghi nhận (${
                            (subMode === "personal"
                              ? selectedHVs.length
                              : selectedRooms.length) * selectedErrors.length
                          })`}
                    </button>
                  </div>
                }
                renderItem={(err) => (
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <div className="text-sm font-semibold text-[var(--text-primary)]">
                        {err.TenLoi}
                      </div>
                      <div className="text-xs text-[var(--text-muted)]">
                        {err.TenNhomLoi}
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      {err.LaLoiLon && (
                        <StatusBadge variant="red" label="Lỗi lớn" />
                      )}
                      <span className="text-xs font-bold text-[#A82020] tabular-nums">
                        -{err.DiemTru}đ
                      </span>
                    </div>
                  </div>
                )}
              />

              {subMode === "personal" && (
                <div className="lg-content-card p-3.5">
                  <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                    Ghi chú chung cho lượt chấm cá nhân (tùy chọn)
                  </label>
                  <input
                    type="text"
                    maxLength={200}
                    value={ghiChu}
                    onChange={(e) => setGhiChu(e.target.value)}
                    placeholder="Ví dụ: Kiểm tra đột xuất giờ tự học..."
                    className="glass-input"
                  />
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Nhật ký kíp trực / Quản lý Sửa-Xóa lỗi */}
      <section className="lg-content-card p-4 sm:p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              {onlyMyTodayLog
                ? "Nhật ký kíp trực hôm nay"
                : `Danh sách lỗi ${
                    capCham === "TieuDoan" ? "Cấp Tiểu đoàn" : "Cấp Đại đội"
                  }`}
            </h3>
            <p className="text-xs text-[var(--text-muted)]">
              Các lỗi thuộc tuần đã qua, sai thẩm quyền hoặc đã gắn án phạt sẽ tự động khóa checkbox &amp; nút Sửa.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {!onlyMyTodayLog && (
              <MultiWeekFilter
                weeks={weeks}
                selectedWeekIds={selectedWeekIds}
                currentWeekId={currentWeekId}
                onChange={setSelectedWeekIds}
              />
            )}
            <CascadingUnitFilters
              daiDoiIds={logUnit.daiDoiIds}
              lcnIds={logUnit.lcnIds}
              phongIds={logUnit.phongIds}
              onChangeFilters={setLogUnit}
              asDuty={asDuty}
              hasExtraFilters={Boolean(logSearchInput || logNhomLoi)}
              onResetAll={() => {
                setLogUnit({ daiDoiIds: [], lcnIds: [], phongIds: [] });
                setLogNhomLoi("");
                setLogSearchInput("");
                if (!onlyMyTodayLog && currentWeekId) {
                  setSelectedWeekIds([currentWeekId]);
                }
              }}
            />
            {logMode === "personal" && (
              <select
                value={logNhomLoi}
                onChange={(e) => setLogNhomLoi(e.target.value)}
                className="glass-input min-h-[36px] w-auto py-1 text-xs"
              >
                <option value="">Tất cả nhóm lỗi</option>
                <option value="ViPham">Kỷ luật &amp; Vi phạm</option>
                <option value="NoiVuCaNhan">Nội vụ cá nhân</option>
              </select>
            )}

            <div className="relative w-52">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={logSearchInput}
                onChange={(e) => setLogSearchInput(e.target.value)}
                placeholder="Tìm nhật ký trên SQL..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>

            <button
              type="button"
              onClick={() => {
                setLogMode("personal");
                setSelectedDeleteIds([]);
              }}
              className={
                logMode === "personal" ? "btn-primary text-xs" : "btn-glass text-xs"
              }
            >
              Lỗi cá nhân ({personalLogs.length})
            </button>
            <button
              type="button"
              onClick={() => {
                setLogMode("room");
                setSelectedDeleteIds([]);
              }}
              className={
                logMode === "room" ? "btn-primary text-xs" : "btn-glass text-xs"
              }
            >
              Lỗi phòng ({roomLogs.length})
            </button>
            <button
              type="button"
              disabled={selectedDeleteIds.length === 0}
              onClick={() => setConfirmDeleteOpen(true)}
              className="btn-danger text-xs"
            >
              <Trash2 className="h-3.5 w-3.5" />
              <span>Xóa đã chọn ({selectedDeleteIds.length})</span>
            </button>
          </div>
        </div>

        <div className="mt-4 overflow-x-auto">
          {activeLogList.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-sm text-[var(--text-muted)]">
              Chưa có bản ghi vi phạm nào phù hợp bộ lọc.
            </div>
          ) : (
            <table className="w-full min-w-[820px] text-left text-xs">
              <thead>
                <tr className="border-b border-black/10 text-[var(--text-muted)]">
                  <th className="w-10 py-2.5 pr-2">Chọn</th>
                  <th className="py-2.5 pr-3">Thời gian &amp; Tuần</th>
                  <th className="py-2.5 pr-3">
                    {logMode === "personal" ? "Học viên" : "Phòng ở"}
                  </th>
                  <th className="py-2.5 pr-3">Tên lỗi</th>
                  <th className="py-2.5 pr-3">Cấp chấm</th>
                  <th className="py-2.5 pr-3 text-right">Điểm trừ</th>
                  <th className="py-2.5 pr-3">Người ghi nhận</th>
                  <th className="py-2.5 text-right">Thao tác</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-black/[0.06]">
                {activeLogList.map((row) => {
                  const id = row[activeKeyField];
                  const pastWeek = Boolean(row.TuanDaQua);
                  const canDel = !pastWeek && Boolean(row.CoTheXoa);
                  const canEdit = !pastWeek && Boolean(row.CoTheSua);
                  const checked = selectedDeleteIds.includes(id);

                  return (
                    <tr key={id} className="hover:bg-black/[0.015]">
                      <td className="py-2.5 pr-2">
                        <button
                          type="button"
                          disabled={!canDel}
                          onClick={() => {
                            deleteCacheRef.current.set(`${cachePrefix}:${id}`, row);
                            setSelectedDeleteIds((prev) =>
                              prev.includes(id)
                                ? prev.filter((x) => x !== id)
                                : [...prev, id]
                            );
                          }}
                          title={
                            pastWeek
                              ? "Tuần đã kết thúc — chỉ xem"
                              : canDel
                                ? "Chọn để xóa"
                                : "Không thể xóa (sai quyền, hết kíp hoặc đã gắn án phạt)"
                          }
                          className={`flex h-5 w-5 items-center justify-center rounded-md border ${
                            !canDel
                              ? "cursor-not-allowed border-black/10 bg-black/5 text-[var(--text-muted)]"
                              : checked
                                ? "border-[var(--accent)] bg-[var(--accent)] text-white"
                                : "border-black/20 bg-white"
                          }`}
                        >
                          {!canDel ? (
                            <Lock className="h-3 w-3" />
                          ) : checked ? (
                            <Check className="h-3.5 w-3.5" />
                          ) : null}
                        </button>
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-secondary)] tabular-nums">
                        <div>
                          {formatTimeVi(
                            logMode === "personal"
                              ? row.ThoiGianViPham
                              : row.ThoiGianCham
                          )}
                        </div>
                        <div className="mt-0.5 flex items-center gap-1 text-[11px] text-[var(--text-muted)]">
                          <span>{row.TenTuan}</span>
                          {pastWeek && (
                            <span className="rounded-full bg-black/[0.07] px-1.5 py-0.5 text-[10px]">
                              Đã qua
                            </span>
                          )}
                        </div>
                      </td>
                      <td className="py-2.5 pr-3">
                        {logMode === "personal" ? (
                          <div>
                            <span className="font-semibold text-[var(--text-primary)]">
                              {row.HoTen}
                            </span>
                            <span className="ml-1 text-[var(--text-muted)] tabular-nums">
                              • {row.MaHV}
                            </span>
                            <div className="text-[11px] text-[var(--text-muted)]">
                              {row.TenDaiDoi} • {row.TenLCN}
                            </div>
                          </div>
                        ) : (
                          <div>
                            <span className="font-semibold text-[var(--text-primary)]">
                              {row.TenPhong}
                            </span>
                            <div className="text-[11px] text-[var(--text-muted)]">
                              {row.TenDaiDoi} • Liên đới {row.SoHocVienLienDoi} HV
                            </div>
                          </div>
                        )}
                      </td>
                      <td className="py-2.5 pr-3">
                        <div className="font-medium text-[var(--text-primary)]">
                          {row.TenLoi}
                        </div>
                        {row.GhiChu && (
                          <div className="text-[11px] text-[var(--text-muted)]">
                            {row.GhiChu}
                          </div>
                        )}
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                        {row.TenCapCham}
                      </td>
                      <td className="py-2.5 pr-3 text-right font-bold text-[#A82020] tabular-nums">
                        -{logMode === "personal" ? row.DiemTruQuyDoi : row.DiemTruApDung}đ
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                        {row.TenNguoiGhiNhan}
                      </td>
                      <td className="py-2.5 text-right">
                        <button
                          type="button"
                          disabled={!canEdit}
                          title={
                            pastWeek
                              ? "Tuần đã kết thúc — chỉ xem"
                              : canEdit
                                ? "Chỉnh sửa"
                                : "Không đủ quyền chỉnh sửa"
                          }
                          onClick={() => openEditModal(row, logMode)}
                          className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                        >
                          {!canEdit ? (
                            <Lock className="h-3 w-3" />
                          ) : (
                            <Edit3 className="h-3 w-3" />
                          )}
                          <span>Sửa</span>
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
        open={confirmDeleteOpen}
        onClose={() => !deleting && setConfirmDeleteOpen(false)}
        onConfirm={handleBatchDelete}
        loading={deleting}
        tone="danger"
        title="Xác nhận xóa vi phạm hàng loạt"
        description="Nếu xóa lỗi phòng, toàn bộ lỗi liên đới NVCN00 của phòng đó cũng sẽ được gỡ sạch."
        targets={deleteTargets}
        confirmLabel="Xác nhận xóa"
      />

      <GlassModal
        open={Boolean(editingRow)}
        onClose={() => !savingEdit && setEditingRow(null)}
        title={
          editingRow?.type === "personal"
            ? "Sửa bản ghi vi phạm cá nhân"
            : "Sửa bản ghi lỗi nội vụ phòng"
        }
        subtitle={
          editingRow?.type === "personal"
            ? "Có thể đổi học viên, mã lỗi hoặc ghi chú."
            : "Lỗi tập thể phòng chỉ cho phép đổi sang mã lỗi nội vụ phòng khác."
        }
      >
        <form onSubmit={handleSaveEdit} className="space-y-3.5">
          {editingRow?.type === "personal" && (
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Học viên vi phạm
              </label>
              <select
                value={editHv}
                onChange={(e) => setEditHv(e.target.value)}
                className="glass-input"
              >
                {editStudents.map((hv) => (
                  <option key={hv.MaHV} value={hv.MaHV}>
                    {hv.HoTen} • {hv.MaHV} ({hv.TenLCN})
                  </option>
                ))}
              </select>
            </div>
          )}

          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Lỗi áp dụng
            </label>
            <select
              value={editLoi}
              onChange={(e) => setEditLoi(e.target.value)}
              className="glass-input"
            >
              {(editingRow?.type === "personal"
                ? editErrorsPersonal
                : editErrorsRoom
              ).map((err) => (
                <option key={err.MaLoi} value={err.MaLoi}>
                  {err.TenLoi} (-{err.DiemTru}đ)
                </option>
              ))}
            </select>
          </div>

          {editingRow?.type === "personal" && (
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Ghi chú
              </label>
              <input
                type="text"
                maxLength={200}
                value={editGhiChu}
                onChange={(e) => setEditGhiChu(e.target.value)}
                className="glass-input"
              />
            </div>
          )}

          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              className="btn-glass"
              onClick={() => setEditingRow(null)}
              disabled={savingEdit}
            >
              Hủy
            </button>
            <button type="submit" className="btn-primary" disabled={savingEdit}>
              {savingEdit ? "Đang lưu..." : "Lưu thay đổi"}
            </button>
          </div>
        </form>
      </GlassModal>
    </div>
  );
}
