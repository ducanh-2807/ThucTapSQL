import { useCallback, useEffect, useRef, useState } from "react";
import { Check, Edit3, Lock, Search, Trash2 } from "lucide-react";
import { api } from "../api/client";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import ConfirmModal from "./ConfirmModal";
import GlassModal from "./GlassModal";
import MultiSelectList from "./MultiSelectList";
import RoomPreviewCard from "./RoomPreviewCard";
import StatusBadge from "./StatusBadge";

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
 * 100% tìm kiếm và lọc được đẩy xuống SQL Server (debounce + AbortController).
 */
export default function ViolationRecorderPanel({
  user,
  weekId,
  toast,
  capCham,
  maDaiDoiScope = null,
  allowCreate = true,
  onlyMyTodayLog = false,
  asDuty = false,
  onAfterMutate,
}) {
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const workingDate = user?.NgayLamViec || null;
  const [subMode, setSubMode] = useState("personal");

  // Server-side lists & search states
  const [students, setStudents] = useState([]);
  const [hvSearch, setHvSearch] = useState("");
  const [loadingHVs, setLoadingHVs] = useState(false);

  const [rooms, setRooms] = useState([]);
  const [roomSearchInput, setRoomSearchInput] = useState("");
  const roomSearch = useDebouncedValue(roomSearchInput, 280);
  const [onlyMixedRooms, setOnlyMixedRooms] = useState(null); // null | true
  const [loadingRooms, setLoadingRooms] = useState(false);

  const [errorsList, setErrorsList] = useState([]);
  const [errorSearch, setErrorSearch] = useState("");
  const [errorGroupFilter, setErrorGroupFilter] = useState("CaNhan"); // 'CaNhan' | 'ViPham' | 'NoiVuCaNhan'
  const [laLoiLonFilter, setLaLoiLonFilter] = useState(null); // null | true
  const [loadingErrors, setLoadingErrors] = useState(false);

  // Full options cache for Edit Modal dropdowns
  const [editStudents, setEditStudents] = useState([]);
  const [editErrorsPersonal, setEditErrorsPersonal] = useState([]);
  const [editErrorsRoom, setEditErrorsRoom] = useState([]);

  // Selections (preserved across server searches!)
  const [selectedHVs, setSelectedHVs] = useState([]);
  const [selectedRooms, setSelectedRooms] = useState([]);
  const [selectedErrors, setSelectedErrors] = useState([]);
  const [ghiChu, setGhiChu] = useState("");
  const [submitting, setSubmitting] = useState(false);

  // Nhật ký vi phạm (Cá nhân & Phòng) - Server-side search
  const [logMode, setLogMode] = useState("personal");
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

  // 1. Load static dropdown options for Edit Modal once per scope
  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      api.getStudents({ ma_dai_doi: maDaiDoiScope }, controller.signal),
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
  }, [maDaiDoiScope]);

  // 2. Server-side Students search
  useEffect(() => {
    if (!allowCreate) return;
    const controller = new AbortController();
    setLoadingHVs(true);
    api
      .getStudents(
        { ma_dai_doi: maDaiDoiScope, tu_khoa: hvSearch || null },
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
  }, [allowCreate, maDaiDoiScope, hvSearch]);

  // 3. Server-side Rooms search & Phong ghep filter
  useEffect(() => {
    if (!allowCreate) return;
    const controller = new AbortController();
    setLoadingRooms(true);
    api
      .getRooms(
        {
          ma_dai_doi: maDaiDoiScope,
          chi_lay_phong_ghep: onlyMixedRooms,
          tu_khoa: roomSearch || null,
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
  }, [allowCreate, maDaiDoiScope, onlyMixedRooms, roomSearch]);

  // 4. Server-side Error Catalog filter & search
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

  // 5. Server-side Logs query
  const loadLogs = useCallback(
    async (signal) => {
      if (!weekId) return;
      try {
        const [pRows, rRows] = await Promise.all([
          api.getPersonalViolations(
            {
              ma_tuan: weekId,
              ma_dai_doi: maDaiDoiScope,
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
              ma_tuan: weekId,
              ma_dai_doi: maDaiDoiScope,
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
      weekId,
      maDaiDoiScope,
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
    if (!weekId) return;
    setSubmitting(true);
    try {
      if (subMode === "personal") {
        const res = await api.batchPersonalViolations({
          hv_ids: selectedHVs,
          loi_ids: selectedErrors,
          ma_tuan: weekId,
          cap_cham: capCham,
          ghi_chu: ghiChu.trim() || null,
        });
        toast.success(res.message);
        setSelectedHVs([]);
        setSelectedErrors([]);
        setGhiChu("");
      } else {
        const res = await api.batchRoomViolations({
          phong_ids: selectedRooms,
          loi_ids: selectedErrors,
          ma_tuan: weekId,
          cap_cham: capCham,
        });
        toast.success(res.message);
        setSelectedRooms([]);
        setSelectedErrors([]);
      }
      await Promise.all([loadLogs(), onAfterMutate?.()]);
    } catch (err) {
      toast.error(err.message);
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
      toast.success(res.message);
      setSelectedDeleteIds([]);
      setConfirmDeleteOpen(false);
      await Promise.all([loadLogs(), onAfterMutate?.()]);
    } catch (err) {
      toast.error(err.message);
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
      toast.success(res.ThongBao || "Đã cập nhật bản ghi vi phạm.");
      setEditingRow(null);
      await Promise.all([loadLogs(), onAfterMutate?.()]);
    } catch (err) {
      toast.error(err.message);
    } finally {
      setSavingEdit(false);
    }
  };

  return (
    <div className="space-y-5">
      {allowCreate && (
        <div className="space-y-4">
          <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4 sm:p-5">
            <div>
              <h3 className="text-base font-bold text-[var(--text-primary)]">
                Ghi nhận lỗi mới (
                {capCham === "TieuDoan" ? "Cấp Tiểu đoàn" : "Cấp Đại đội"})
              </h3>
              <p className="text-xs text-[var(--text-muted)]">
                Tích chọn nhiều đối tượng × nhiều lỗi (giữ nguyên các mục đã chọn khi tìm kiếm trên SQL).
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
                  <div className="flex flex-wrap gap-1.5">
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
                  } trong tuần`}
            </h3>
            <p className="text-xs text-[var(--text-muted)]">
              Các dòng không thuộc quyền sửa/xóa hoặc đã gắn án phạt sẽ tự động khóa checkbox.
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
            <table className="w-full min-w-[760px] text-left text-xs">
              <thead>
                <tr className="border-b border-black/10 text-[var(--text-muted)]">
                  <th className="w-10 py-2.5 pr-2">Chọn</th>
                  <th className="py-2.5 pr-3">Thời gian</th>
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
                  const canDel = Boolean(row.CoTheXoa);
                  const canEdit = Boolean(row.CoTheSua);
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
                            canDel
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
                        {formatTimeVi(
                          logMode === "personal"
                            ? row.ThoiGianViPham
                            : row.ThoiGianCham
                        )}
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
                          onClick={() => openEditModal(row, logMode)}
                          className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                        >
                          <Edit3 className="h-3 w-3" />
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
