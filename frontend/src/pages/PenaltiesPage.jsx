import { useCallback, useEffect, useRef, useState } from "react";
import { Check, Edit3, Lock, Search, ShieldAlert, Trash2 } from "lucide-react";
import { api } from "../api/client";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import ConfirmModal from "../components/ConfirmModal";
import GlassModal from "../components/GlassModal";
import MultiSelectList from "../components/MultiSelectList";
import StatusBadge from "../components/StatusBadge";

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
 * Màn hình Quản lý Án phạt cấm tranh thủ (100% Server-Side Search/Filter).
 * Giữ nguyên selectedHVs khi tìm kiếm nhiều lần trên SQL Server.
 */
export default function PenaltiesPage({ user, weekId, weeks = [], toast }) {
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const isClassMonitor = user.VaiTroThucTe === "LopTruong";
  const scopeDaiDoi = user.MaDaiDoi;
  const scopeLcn = isClassMonitor ? user.MaLCN : null;

  const [students, setStudents] = useState([]);
  const [hvSearch, setHvSearch] = useState("");
  const [loadingHVs, setLoadingHVs] = useState(false);
  const [selectedHVs, setSelectedHVs] = useState([]);
  const hvCacheRef = useRef(new Map());

  const [studentViolations, setStudentViolations] = useState([]);
  const [selectedMaVp, setSelectedMaVp] = useState("");
  const [tuTuan, setTuTuan] = useState(weekId || "");
  const [soTuanCam, setSoTuanCam] = useState(1);
  const [lyDo, setLyDo] = useState("");
  const [confirmCreateOpen, setConfirmCreateOpen] = useState(false);
  const [creating, setCreating] = useState(false);

  const [penalties, setPenalties] = useState([]);
  const [penaltySearchInput, setPenaltySearchInput] = useState("");
  const penaltySearch = useDebouncedValue(penaltySearchInput, 280);
  const [chiLayHieuLuc, setChiLayHieuLuc] = useState(false);
  const [selectedDeleteIds, setSelectedDeleteIds] = useState([]);
  const apCacheRef = useRef(new Map());
  const [confirmDeleteOpen, setConfirmDeleteOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);

  const [editingPenalty, setEditingPenalty] = useState(null);
  const [editTuTuan, setEditTuTuan] = useState("");
  const [editSoTuanCam, setEditSoTuanCam] = useState(1);
  const [editLyDo, setEditLyDo] = useState("");
  const [savingEdit, setSavingEdit] = useState(false);

  useEffect(() => {
    if (weekId) setTuTuan(weekId);
  }, [weekId]);

  useEffect(() => {
    const controller = new AbortController();
    setLoadingHVs(true);
    api
      .getStudents(
        {
          ma_dai_doi: scopeDaiDoi,
          ma_lcn: scopeLcn,
          tu_khoa: hvSearch || null,
        },
        controller.signal
      )
      .then((list) => {
        const rows = list || [];
        rows.forEach((hv) => hvCacheRef.current.set(hv.MaHV, hv));
        setStudents(rows);
      })
      .catch((err) => {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingHVs(false);
      });
    return () => controller.abort();
  }, [scopeDaiDoi, scopeLcn, hvSearch]);

  const loadPenalties = useCallback(
    async (signal) => {
      try {
        const list = await api.getPenalties(
          {
            ma_dai_doi: scopeDaiDoi,
            ma_lcn: scopeLcn,
            ma_tuan_hieu_luc: weekId,
            chi_lay_hieu_luc: chiLayHieuLuc,
            tu_khoa: penaltySearch || null,
          },
          signal
        );
        const rows = list || [];
        rows.forEach((ap) => apCacheRef.current.set(ap.MaAnPhat, ap));
        setPenalties(rows);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [scopeDaiDoi, scopeLcn, weekId, chiLayHieuLuc, penaltySearch]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadPenalties(controller.signal);
    return () => controller.abort();
  }, [loadPenalties]);

  // Nếu chọn đúng 1 HV, tải danh sách lỗi cá nhân trong tuần để tùy chọn gắn lỗi gốc
  const singleSelectedHv = selectedHVs.length === 1 ? selectedHVs[0] : null;
  useEffect(() => {
    if (!singleSelectedHv) {
      setStudentViolations([]);
      setSelectedMaVp("");
      return;
    }
    const controller = new AbortController();
    api
      .getPersonalViolations(
        {
          ma_tuan: tuTuan || weekId,
          ma_hv: singleSelectedHv,
          chi_lay_loi_goc: true,
        },
        controller.signal
      )
      .then((rows) => setStudentViolations(rows || []))
      .catch((err) => {
        if (err.name !== "AbortError") setStudentViolations([]);
      });
    return () => controller.abort();
  }, [singleSelectedHv, tuTuan, weekId]);

  const selectedTargets = selectedHVs.reduce((acc, id) => {
    const hv = hvCacheRef.current.get(id);
    acc.push({
      id,
      title: hv ? `${hv.HoTen} • ${hv.MaHV}` : id,
      subtitle: hv?.TenLCN || "",
    });
    return acc;
  }, []);

  const submitCreate = async () => {
    setCreating(true);
    try {
      const res = await api.createPenalties({
        hv_ids: selectedHVs,
        ma_vp:
          selectedHVs.length === 1 && selectedMaVp
            ? Number(selectedMaVp)
            : null,
        tu_tuan: Number(tuTuan),
        so_tuan_cam: Number(soTuanCam),
        ly_do: lyDo.trim(),
      });
      toast.success(res.message);
      setConfirmCreateOpen(false);
      setSelectedHVs([]);
      setSelectedMaVp("");
      setLyDo("");
      setSoTuanCam(1);
      await loadPenalties();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setCreating(false);
    }
  };

  const handleSubmitForm = (e) => {
    e.preventDefault();
    if (selectedHVs.length >= 2) {
      setConfirmCreateOpen(true);
    } else {
      submitCreate();
    }
  };

  const handleSaveEdit = async (e) => {
    e.preventDefault();
    if (!editingPenalty) return;
    setSavingEdit(true);
    try {
      const res = await api.updatePenalty(editingPenalty.MaAnPhat, {
        tu_tuan: Number(editTuTuan),
        so_tuan_cam: Number(editSoTuanCam),
        ly_do: editLyDo.trim(),
      });
      toast.success(res.ThongBao || "Đã cập nhật án phạt.");
      setEditingPenalty(null);
      await loadPenalties();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setSavingEdit(false);
    }
  };

  const handleDeleteSingle = async (ap) => {
    try {
      const res = await api.deletePenalty(ap.MaAnPhat);
      toast.success(res.ThongBao || "Đã xóa án phạt.");
      await loadPenalties();
    } catch (err) {
      toast.error(err.message);
    }
  };

  const handleBatchDelete = async () => {
    setDeleting(true);
    try {
      const res = await api.batchDeletePenalties(selectedDeleteIds);
      toast.success(res.message);
      setSelectedDeleteIds([]);
      setConfirmDeleteOpen(false);
      await loadPenalties();
    } catch (err) {
      toast.error(err.message);
    } finally {
      setDeleting(false);
    }
  };

  const deleteTargets = selectedDeleteIds.reduce((acc, id) => {
    const ap = apCacheRef.current.get(id);
    if (ap) {
      acc.push({
        id: ap.MaAnPhat,
        title: `${ap.HoTen} • ${ap.MaHV}`,
        subtitle: `${ap.LyDo} (${ap.TenTuTuan} → ${ap.TenDenTuan})`,
      });
    }
    return acc;
  }, []);

  return (
    <div className="space-y-5">
      <div className="grid gap-5 lg:grid-cols-2">
        <MultiSelectList
          title={
            isClassMonitor
              ? `Chọn học viên trong ${user.TenLCN}`
              : `Chọn học viên trong ${user.TenDaiDoi}`
          }
          subtitle="Tìm kiếm trên SQL Server; lựa chọn cũ được giữ nguyên qua các lần tìm."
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
            </div>
          )}
        />

        <section className="lg-content-card p-5">
          <div className="flex items-center gap-2">
            <ShieldAlert className="h-4.5 w-4.5 text-[#A82020]" />
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              Nhập án phạt cấm tranh thủ
            </h3>
          </div>
          <p className="mt-1 text-xs text-[var(--text-muted)]">
            {selectedHVs.length >= 2
              ? `Đang chọn ${selectedHVs.length} học viên — chế độ phạt đồng loạt (tự động bỏ gắn lỗi gốc).`
              : "Chọn học viên bên trái và điền thời hạn áp dụng án phạt."}
          </p>

          <form onSubmit={handleSubmitForm} className="mt-4 space-y-3.5">
            <div className="grid gap-3 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                  Bắt đầu từ tuần
                </label>
                <select
                  required
                  value={tuTuan}
                  onChange={(e) => setTuTuan(Number(e.target.value))}
                  className="glass-input"
                >
                  {weeks.map((w) => (
                    <option key={w.MaTuan} value={w.MaTuan}>
                      {w.TenTuan}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                  Số tuần cấm
                </label>
                <input
                  type="number"
                  min={1}
                  max={52}
                  required
                  value={soTuanCam}
                  onChange={(e) => setSoTuanCam(Number(e.target.value))}
                  className="glass-input tabular-nums"
                />
              </div>
            </div>

            {selectedHVs.length === 1 && (
              <div>
                <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                  Gắn lỗi gốc (tùy chọn — có thể bỏ trống)
                </label>
                <select
                  value={selectedMaVp}
                  onChange={(e) => setSelectedMaVp(e.target.value)}
                  className="glass-input"
                >
                  <option value="">
                    Án phạt độc lập (không gắn lỗi cá nhân)
                  </option>
                  {studentViolations.map((vp) => (
                    <option key={vp.MaVP} value={vp.MaVP}>
                      {vp.TenLoi} • {formatTimeVi(vp.ThoiGianViPham)} (-
                      {vp.DiemTruQuyDoi}đ)
                    </option>
                  ))}
                </select>
              </div>
            )}

            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Lý do áp dụng án phạt
              </label>
              <textarea
                rows={3}
                required
                maxLength={200}
                value={lyDo}
                onChange={(e) => setLyDo(e.target.value)}
                placeholder="Nhập rõ lý do kỷ luật cấm tranh thủ..."
                className="glass-input min-h-[84px]"
              />
            </div>

            <button
              type="submit"
              disabled={creating || selectedHVs.length === 0 || !lyDo.trim()}
              className="btn-primary w-full"
            >
              {creating
                ? "Đang lưu án phạt..."
                : selectedHVs.length >= 2
                  ? `Áp dụng án phạt đồng loạt (${selectedHVs.length} HV)`
                  : "Ban hành án phạt"}
            </button>
          </form>
        </section>
      </div>

      {/* Bảng danh sách án phạt (Server-side search & hiệu lực filter) */}
      <section className="lg-content-card p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              Danh sách án phạt ({penalties.length})
            </h3>
            <p className="text-xs text-[var(--text-muted)]">
              Lớp trưởng chỉ sửa/xóa được án phạt do chính mình nhập; Chỉ huy Đại đội quản lý toàn Đại đội.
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
                value={penaltySearchInput}
                onChange={(e) => setPenaltySearchInput(e.target.value)}
                placeholder="Tìm tên HV, lý do án phạt..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>

            <button
              type="button"
              onClick={() => setChiLayHieuLuc((prev) => !prev)}
              className={chiLayHieuLuc ? "btn-primary text-xs" : "btn-glass text-xs"}
            >
              {chiLayHieuLuc ? "Đang hiệu lực tuần này" : "Tất cả án phạt"}
            </button>

            {!isClassMonitor && (
              <button
                type="button"
                disabled={selectedDeleteIds.length === 0}
                onClick={() => setConfirmDeleteOpen(true)}
                className="btn-danger text-xs"
              >
                <Trash2 className="h-3.5 w-3.5" />
                <span>Xóa hàng loạt ({selectedDeleteIds.length})</span>
              </button>
            )}
          </div>
        </div>

        <div className="mt-4 overflow-x-auto">
          {penalties.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-sm text-[var(--text-muted)]">
              Chưa có án phạt nào phù hợp bộ lọc.
            </div>
          ) : (
            <table className="w-full min-w-[820px] text-left text-xs">
              <thead>
                <tr className="border-b border-black/10 text-[var(--text-muted)]">
                  {!isClassMonitor && <th className="w-10 py-2.5 pr-2">Chọn</th>}
                  <th className="py-2.5 pr-3">Học viên</th>
                  <th className="py-2.5 pr-3">Lý do &amp; Lỗi gốc</th>
                  <th className="py-2.5 pr-3">Thời hạn</th>
                  <th className="py-2.5 pr-3">Người nhập</th>
                  <th className="py-2.5 pr-3">Trạng thái</th>
                  <th className="py-2.5 text-right">Thao tác</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-black/[0.06]">
                {penalties.map((ap) => {
                  const canEdit = Boolean(ap.CoTheSua);
                  const canDel = Boolean(ap.CoTheXoa);
                  const checked = selectedDeleteIds.includes(ap.MaAnPhat);

                  return (
                    <tr key={ap.MaAnPhat} className="hover:bg-black/[0.015]">
                      {!isClassMonitor && (
                        <td className="py-2.5 pr-2">
                          <button
                            type="button"
                            disabled={!canDel}
                            onClick={() => {
                              apCacheRef.current.set(ap.MaAnPhat, ap);
                              setSelectedDeleteIds((prev) =>
                                prev.includes(ap.MaAnPhat)
                                  ? prev.filter((x) => x !== ap.MaAnPhat)
                                  : [...prev, ap.MaAnPhat]
                              );
                            }}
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
                      )}
                      <td className="py-2.5 pr-3">
                        <div className="font-semibold text-[var(--text-primary)]">
                          {ap.HoTen}
                          <span className="ml-1 text-[var(--text-muted)] tabular-nums">
                            • {ap.MaHV}
                          </span>
                        </div>
                        <div className="text-[11px] text-[var(--text-muted)]">
                          {ap.TenLCN}
                        </div>
                      </td>
                      <td className="py-2.5 pr-3">
                        <div className="font-medium text-[var(--text-primary)]">
                          {ap.LyDo}
                        </div>
                        <div className="text-[11px] text-[var(--text-muted)]">
                          {ap.TenLoiGoc}
                        </div>
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                        {ap.TenTuTuan} → {ap.TenDenTuan} ({ap.SoTuanCam} tuần)
                      </td>
                      <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                        {ap.TenNguoiNhap}
                      </td>
                      <td className="py-2.5 pr-3">
                        <StatusBadge
                          variant={ap.DangHieuLuc ? "red" : "green"}
                          label={ap.DangHieuLuc ? "Đang hiệu lực" : "Ngoài tuần"}
                        />
                      </td>
                      <td className="py-2.5 text-right">
                        <div className="inline-flex items-center gap-1.5">
                          <button
                            type="button"
                            disabled={!canEdit}
                            onClick={() => {
                              setEditingPenalty(ap);
                              setEditTuTuan(ap.TuTuan);
                              setEditSoTuanCam(ap.SoTuanCam);
                              setEditLyDo(ap.LyDo);
                            }}
                            className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                          >
                            <Edit3 className="h-3 w-3" />
                            <span>Sửa</span>
                          </button>
                          <button
                            type="button"
                            disabled={!canDel}
                            onClick={() => handleDeleteSingle(ap)}
                            className="btn-glass min-h-[30px] px-2.5 text-[11px] text-[#A82020]"
                          >
                            <Trash2 className="h-3 w-3" />
                            <span>Xóa</span>
                          </button>
                        </div>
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
        open={confirmCreateOpen}
        onClose={() => !creating && setConfirmCreateOpen(false)}
        onConfirm={submitCreate}
        loading={creating}
        title="Xác nhận nhập án phạt đồng loạt"
        description={`Áp dụng ${soTuanCam} tuần cấm tranh thủ từ tuần đã chọn. Lý do: ${lyDo}`}
        targets={selectedTargets}
      />

      <ConfirmModal
        open={confirmDeleteOpen}
        onClose={() => !deleting && setConfirmDeleteOpen(false)}
        onConfirm={handleBatchDelete}
        loading={deleting}
        tone="danger"
        title="Xác nhận xóa án phạt hàng loạt"
        description="Các án phạt đã chọn sẽ bị gỡ bỏ khỏi hồ sơ học viên."
        targets={deleteTargets}
      />

      <GlassModal
        open={Boolean(editingPenalty)}
        onClose={() => !savingEdit && setEditingPenalty(null)}
        title="Cập nhật án phạt cấm tranh thủ"
        subtitle={
          editingPenalty
            ? `${editingPenalty.HoTen} • ${editingPenalty.MaHV}`
            : ""
        }
      >
        <form onSubmit={handleSaveEdit} className="space-y-3.5">
          <div className="grid gap-3 sm:grid-cols-2">
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Từ tuần
              </label>
              <select
                value={editTuTuan}
                onChange={(e) => setEditTuTuan(Number(e.target.value))}
                className="glass-input"
              >
                {weeks.map((w) => (
                  <option key={w.MaTuan} value={w.MaTuan}>
                    {w.TenTuan}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Số tuần cấm
              </label>
              <input
                type="number"
                min={1}
                max={52}
                required
                value={editSoTuanCam}
                onChange={(e) => setEditSoTuanCam(Number(e.target.value))}
                className="glass-input tabular-nums"
              />
            </div>
          </div>

          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Lý do án phạt
            </label>
            <textarea
              rows={3}
              required
              maxLength={200}
              value={editLyDo}
              onChange={(e) => setEditLyDo(e.target.value)}
              className="glass-input min-h-[84px]"
            />
          </div>

          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              className="btn-glass"
              onClick={() => setEditingPenalty(null)}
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
