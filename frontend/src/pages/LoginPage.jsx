import { useRef, useState } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { CalendarClock, Lock, ShieldCheck, User } from "lucide-react";
import GlassCard from "../components/GlassCard";
import { useAuth } from "../context/AuthContext";
import { useToast } from "../context/ToastContext";

gsap.registerPlugin(useGSAP);

function todayIso() {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, "0");
  const d = String(now.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

export default function LoginPage() {
  const { login } = useAuth();
  const toast = useToast();
  const pageRef = useRef(null);

  const [tenDangNhap, setTenDangNhap] = useState("");
  const [matKhau, setMatKhau] = useState("");
  const [ngayHienTai, setNgayHienTai] = useState(todayIso);
  const [submitting, setSubmitting] = useState(false);

  useGSAP(
    () => {
      const prefersReduced = window.matchMedia(
        "(prefers-reduced-motion: reduce)"
      ).matches;
      if (prefersReduced) return;

      gsap.fromTo(
        ".login-enter",
        { autoAlpha: 0, y: 16, scale: 0.985 },
        {
          autoAlpha: 1,
          y: 0,
          scale: 1,
          duration: 0.5,
          stagger: 0.08,
          ease: "power3.out",
          clearProps: "transform",
        }
      );
    },
    { scope: pageRef }
  );

  const handleSubmit = async (e) => {
    e.preventDefault();
    setSubmitting(true);
    try {
      const profile = await login({
        tenDangNhap,
        matKhau,
        ngayHienTai: ngayHienTai || null,
      });
      toast.success(`Xin chào ${profile.HoTen}. Đăng nhập thành công.`);
    } catch (err) {
      toast.error(err.message);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <main
      ref={pageRef}
      className="relative z-10 flex min-h-screen flex-col items-center justify-center px-4 py-10"
    >
      <div className="w-full max-w-[440px]">
        {/* Nhãn tiêu đề kính lỏng căn giữa gọn phía trên thẻ form */}
        <div className="login-enter mb-4 flex justify-center">
          <div className="lg-card-clean inline-flex items-center gap-2 rounded-full px-4 py-2 text-xs font-bold tracking-wide text-[var(--accent)] uppercase">
            <ShieldCheck className="h-4 w-4 shrink-0 text-[var(--accent)]" />
            <span>Hệ thống Nội vụ &amp; Kỷ luật</span>
          </div>
        </div>

        {/* Thẻ form Light Liquid Glass trong veo, sắc nét */}
        <GlassCard className="login-enter" padding="p-7 sm:p-8">
          <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
            Đăng nhập hệ thống
          </h1>
          <p className="mt-1.5 text-sm leading-relaxed text-[var(--text-secondary)]">
            Quản lý rèn luyện kỷ luật, chấm nội vụ phòng và đánh giá tranh thủ
            học viên theo tuần công tác.
          </p>

          <form onSubmit={handleSubmit} className="mt-6 space-y-4">
            <div>
              <label
                htmlFor="login-username"
                className="mb-1.5 block text-xs font-semibold text-[var(--text-secondary)]"
              >
                Tên đăng nhập
              </label>
              <div className="relative">
                <User
                  aria-hidden="true"
                  className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                />
                <input
                  id="login-username"
                  type="text"
                  required
                  autoComplete="username"
                  value={tenDangNhap}
                  onChange={(e) => setTenDangNhap(e.target.value)}
                  placeholder="Ví dụ: CB012, CB004 hoặc 202400040"
                  className="glass-input glass-input--with-icon"
                />
              </div>
            </div>

            <div>
              <label
                htmlFor="login-password"
                className="mb-1.5 block text-xs font-semibold text-[var(--text-secondary)]"
              >
                Mật khẩu
              </label>
              <div className="relative">
                <Lock
                  aria-hidden="true"
                  className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                />
                <input
                  id="login-password"
                  type="password"
                  required
                  autoComplete="current-password"
                  value={matKhau}
                  onChange={(e) => setMatKhau(e.target.value)}
                  placeholder="Nhập mật khẩu tài khoản"
                  className="glass-input glass-input--with-icon"
                />
              </div>
            </div>

            {/* Ô tùy chọn nhỏ Ngày làm việc */}
            <div className="rounded-2xl border border-black/[0.07] bg-white/65 p-3">
              <div className="flex items-center justify-between gap-2">
                <label
                  htmlFor="login-working-date"
                  className="flex items-center gap-1.5 text-xs font-semibold text-[var(--text-secondary)]"
                >
                  <CalendarClock className="h-3.5 w-3.5 text-[var(--accent)]" />
                  <span>Ngày làm việc (mặc định hôm nay)</span>
                </label>
              </div>

              <div className="mt-2 flex flex-wrap items-center gap-2">
                <input
                  id="login-working-date"
                  type="date"
                  value={ngayHienTai}
                  onChange={(e) => setNgayHienTai(e.target.value)}
                  className="glass-input min-h-[36px] flex-1 py-1.5 text-xs tabular-nums"
                />
                <button
                  type="button"
                  onClick={() => setNgayHienTai("2026-11-25")}
                  className={`rounded-full border px-2.5 py-1.5 text-[11px] font-semibold transition ${
                    ngayHienTai === "2026-11-25"
                      ? "border-[var(--accent)] bg-[var(--accent)] text-white"
                      : "border-black/10 bg-white text-[var(--text-secondary)] hover:border-[var(--accent-ring)]"
                  }`}
                >
                  2026-11-25 (Mẫu)
                </button>
                <button
                  type="button"
                  onClick={() => setNgayHienTai(todayIso())}
                  className="rounded-full border border-black/10 bg-white px-2.5 py-1.5 text-[11px] font-semibold text-[var(--text-secondary)] transition hover:border-[var(--accent-ring)]"
                >
                  Hôm nay
                </button>
              </div>
            </div>

            <button
              type="submit"
              disabled={submitting}
              className="btn-primary mt-2 w-full py-2.5 text-sm"
            >
              {submitting ? "Đang xác thực..." : "Đăng nhập"}
            </button>
          </form>
        </GlassCard>
      </div>
    </main>
  );
}
