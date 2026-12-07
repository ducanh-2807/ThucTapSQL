import { useEffect, useState } from "react";
import { api } from "../api/client";
import GlassModal from "./GlassModal";
import StatusBadge from "./StatusBadge";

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

/**
 * Ngăn chi tiết toàn bộ hồ sơ tuần, lỗi vi phạm (cả 2 cấp) & án phạt của 1 học viên.
 */
export default function StudentDetailDrawer({ maHv, maTuan, onClose }) {
  const [loading, setLoading] = useState(false);
  const [profile, setProfile] = useState(null);
  const [violations, setViolations] = useState([]);
  const [penalties, setPenalties] = useState([]);

  useEffect(() => {
    if (!maHv || !maTuan) return;
    let active = true;
    setLoading(true);
    Promise.all([
      api.getStudentWeeklyProfile(maHv, maTuan).catch(() => null),
      api
        .getPersonalViolations({ ma_tuan: maTuan, ma_hv: maHv })
        .catch(() => []),
      api
        .getPenalties({ ma_hv: maHv, ma_tuan_hieu_luc: maTuan })
        .catch(() => []),
    ])
      .then(([prof, vps, aps]) => {
        if (!active) return;
        setProfile(prof);
        setViolations(vps || []);
        setPenalties(aps || []);
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [maHv, maTuan]);

  const ratio = Number(profile?.TyLeSoVoiNguong || 0);
  const badgeVariant = profile?.BiCam
    ? "red"
    : ratio >= 70
      ? "amber"
      : Number(profile?.TongDiemTruTuan || 0) > 0
        ? "yellow"
        : "green";

  return (
    <GlassModal
      open={Boolean(maHv)}
      onClose={onClose}
      title={
        profile
          ? `${profile.HoTen} • ${profile.MaHV}`
          : `Hồ sơ học viên • ${maHv || ""}`
      }
      subtitle={
        profile
          ? `${profile.TenDaiDoi} • ${profile.TenLCN}${profile.TenPhong ? ` • ${profile.TenPhong}` : ""}`
          : "Chi tiết vi phạm tuần & án phạt"
      }
      maxWidth="max-w-3xl"
    >
      {loading ? (
        <div className="py-10 text-center text-sm text-[var(--text-muted)]">
          Đang tải hồ sơ tuần học viên...
        </div>
      ) : (
        <div className="max-h-[70vh] space-y-4 overflow-y-auto pr-1">
          {profile && (
            <div className="rounded-2xl border border-black/[0.08] bg-white/85 p-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <div className="text-xs font-semibold text-[var(--text-muted)]">
                    Đánh giá tranh thủ ({profile.TenTuan})
                  </div>
                  <div className="mt-1 text-base font-bold text-[var(--text-primary)] tabular-nums">
                    {profile.TongDiemTruTuan} / {profile.NguongDiemCamTranhThu} điểm ({profile.TyLeSoVoiNguong}%)
                  </div>
                </div>
                <StatusBadge
                  variant={badgeVariant}
                  label={profile.KetQuaDanhGia}
                />
              </div>
              <p className="mt-2 text-xs text-[var(--text-secondary)]">
                Lý do: <strong>{profile.LyDoCam || "Đủ điều kiện tranh thủ"}</strong>
              </p>
            </div>
          )}

          <div>
            <h4 className="mb-2 text-xs font-bold tracking-wide text-[var(--text-secondary)] uppercase">
              Lỗi vi phạm trong tuần ({violations.length})
            </h4>
            {violations.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-black/10 bg-white/60 py-5 text-center text-xs text-[var(--text-muted)]">
                Không có vi phạm trong tuần này.
              </div>
            ) : (
              <div className="space-y-1.5">
                {violations.map((vp, idx) => (
                  <div
                    key={idx}
                    className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-black/[0.07] bg-white px-3.5 py-2.5 text-xs"
                  >
                    <div className="min-w-0 flex-1">
                      <div className="font-semibold text-[var(--text-primary)]">
                        {vp.TenLoi}
                      </div>
                      <div className="mt-0.5 text-[var(--text-muted)]">
                        {formatDateTimeVi(vp.ThoiGianViPham)} • {vp.TenCapCham} •{" "}
                        {vp.TenNguoiGhiNhan}
                        {vp.GhiChu ? ` • ${vp.GhiChu}` : ""}
                      </div>
                    </div>
                    <div className="text-right tabular-nums">
                      <span className="font-bold text-[#A82020]">
                        -{vp.DiemTruQuyDoi}đ
                      </span>
                      <div className="text-[11px] text-[var(--text-muted)]">
                        Gốc {vp.DiemTruGoc}đ ({vp.HeSoNoiBoDaiDoi}x)
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>

          <div>
            <h4 className="mb-2 text-xs font-bold tracking-wide text-[var(--text-secondary)] uppercase">
              Án phạt cấm liên quan ({penalties.length})
            </h4>
            {penalties.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-black/10 bg-white/60 py-4 text-center text-xs text-[var(--text-muted)]">
                Không có án phạt nào.
              </div>
            ) : (
              <div className="space-y-1.5">
                {penalties.map((ap, idx) => (
                  <div
                    key={idx}
                    className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-black/[0.07] bg-white px-3.5 py-2.5 text-xs"
                  >
                    <div>
                      <div className="font-semibold text-[var(--text-primary)]">
                        {ap.LyDo}
                      </div>
                      <div className="text-[var(--text-muted)]">
                        Từ {ap.TenTuTuan} đến {ap.TenDenTuan} ({ap.SoTuanCam} tuần) •{" "}
                        {ap.TenNguoiNhap}
                      </div>
                    </div>
                    <StatusBadge
                      variant={ap.DangHieuLuc ? "red" : "green"}
                      label={ap.DangHieuLuc ? "Đang hiệu lực" : "Hết hiệu lực"}
                    />
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}
    </GlassModal>
  );
}
