import { useState } from "react";
import { Calendar, KeyRound, LogOut, Shield } from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useToast } from "../context/ToastContext";
import GlassModal from "./GlassModal";

export default function Topbar() {
  const { user, weeks, selectedWeekId, setSelectedWeekId, logout } = useAuth();
  const toast = useToast();

  const [pwModalOpen, setPwModalOpen] = useState(false);
  const [oldPw, setOldPw] = useState("");
  const [newPw, setNewPw] = useState("");
  const [confirmPw, setConfirmPw] = useState("");
  const [submittingPw, setSubmittingPw] = useState(false);

  const handleChangePassword = async (e) => {
    e.preventDefault();
    if (newPw !== confirmPw) {
      toast.error("Mật khẩu mới nhập lại không khớp.");
      return;
    }
    setSubmittingPw(true);
    try {
      const res = await api.changePassword({
        mat_khau_cu: oldPw,
        mat_khau_moi: newPw,
      });
      toast.success(res.message || "Đổi mật khẩu thành công.");
      setPwModalOpen(false);
      setOldPw("");
      setNewPw("");
      setConfirmPw("");
    } catch (err) {
      toast.error(err.message);
    } finally {
      setSubmittingPw(false);
    }
  };

  const unitLabel = [user?.TenDaiDoi, user?.TenLCN].filter(Boolean).join(" • ");

  return (
    <>
      <div className="scroll-edge-fade" aria-hidden="true" />

      <header className="sticky top-4 z-30">
        <div className="lg-surface relative flex flex-wrap items-center justify-between gap-3 overflow-hidden rounded-[24px] px-4 py-3 sm:px-5">
          <div className="wc-hairline" />

          {/* Bên trái: Duy nhất 1 dropdown ngữ cảnh Tuần công tác */}
          <div className="relative z-[5] flex items-center gap-2.5">
            <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[var(--accent-soft)] text-[var(--accent)]">
              <Calendar className="h-4 w-4" />
            </span>
            <div>
              <label
                htmlFor="topbar-week-select"
                className="block text-[10.5px] font-semibold tracking-wider text-[var(--text-muted)] uppercase"
              >
                Tuần công tác
              </label>
              <select
                id="topbar-week-select"
                value={selectedWeekId ?? ""}
                onChange={(e) => setSelectedWeekId(Number(e.target.value))}
                className="cursor-pointer rounded-lg bg-transparent pr-2 text-sm font-semibold text-[var(--text-primary)] outline-none"
              >
                {weeks.map((week) => (
                  <option key={week.MaTuan} value={week.MaTuan}>
                    {week.TenTuan}
                    {week.LaTuanHienTai ? " (Hiện tại)" : ""}
                    {week.LoaiTuan === "CamTranhThu"
                      ? " • Cấm toàn Tiểu đoàn"
                      : ""}
                  </option>
                ))}
              </select>
            </div>
          </div>

          {/* Bên phải: Hồ sơ cán bộ/học viên + Huy hiệu trực ban + Đổi MK + Đăng xuất */}
          <div className="relative z-[5] flex flex-wrap items-center gap-2.5">
            <div className="flex items-center gap-2.5 rounded-full border border-black/10 bg-white/75 px-3.5 py-1.5">
              <div className="text-right leading-tight">
                <div className="text-sm font-semibold text-[var(--text-primary)]">
                  {user?.CapBac ? `${user.CapBac} ` : ""}
                  {user?.HoTen}
                </div>
                <div className="text-[11.5px] text-[var(--text-muted)]">
                  {user?.ChucVu}
                  {unitLabel ? ` • ${unitLabel}` : ""}
                </div>
              </div>

              {user?.CapTrucBanHomNay && (
                <span className="status-badge status-badge--green">
                  <Shield className="h-3.5 w-3.5" />
                  {user.CapTrucBanHomNay === "TieuDoan"
                    ? "Trực ban Tiểu đoàn hôm nay"
                    : "Trực ban Đại đội hôm nay"}
                </span>
              )}
            </div>

            <button
              type="button"
              onClick={() => setPwModalOpen(true)}
              className="btn-glass"
            >
              <KeyRound className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">Đổi mật khẩu</span>
            </button>

            <button
              type="button"
              onClick={logout}
              className="btn-glass text-[#A82020] hover:border-[var(--badge-red-border)]"
            >
              <LogOut className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">Đăng xuất</span>
            </button>
          </div>
        </div>
      </header>

      <GlassModal
        open={pwModalOpen}
        onClose={() => !submittingPw && setPwModalOpen(false)}
        title="Đổi mật khẩu cá nhân"
        subtitle={`Tài khoản đang đăng nhập: ${user?.TenDangNhap || ""}`}
        maxWidth="max-w-md"
      >
        <form onSubmit={handleChangePassword} className="space-y-3.5">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Mật khẩu hiện tại
            </label>
            <input
              type="password"
              required
              value={oldPw}
              onChange={(e) => setOldPw(e.target.value)}
              className="glass-input"
              placeholder="Nhập mật khẩu đang sử dụng"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Mật khẩu mới (tối thiểu 6 ký tự)
            </label>
            <input
              type="password"
              required
              minLength={6}
              value={newPw}
              onChange={(e) => setNewPw(e.target.value)}
              className="glass-input"
              placeholder="Nhập mật khẩu mới"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Nhập lại mật khẩu mới
            </label>
            <input
              type="password"
              required
              minLength={6}
              value={confirmPw}
              onChange={(e) => setConfirmPw(e.target.value)}
              className="glass-input"
              placeholder="Xác nhận lại mật khẩu mới"
            />
          </div>

          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              className="btn-glass"
              onClick={() => setPwModalOpen(false)}
              disabled={submittingPw}
            >
              Hủy
            </button>
            <button
              type="submit"
              className="btn-primary"
              disabled={submittingPw}
            >
              {submittingPw ? "Đang cập nhật..." : "Lưu mật khẩu"}
            </button>
          </div>
        </form>
      </GlassModal>
    </>
  );
}
