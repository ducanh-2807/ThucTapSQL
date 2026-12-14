import { useRef, useState } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { Lock, ShieldCheck, User } from "lucide-react";
import GlassCard from "../components/GlassCard";
import { useAuth } from "../context/AuthContext";
import { useToast } from "../context/ToastContext";

gsap.registerPlugin(useGSAP);

export default function LoginPage() {
  const { login } = useAuth();
  const toast = useToast();
  const pageRef = useRef(null);

  const [tenDangNhap, setTenDangNhap] = useState("");
  const [matKhau, setMatKhau] = useState("");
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
        <div className="login-enter mb-4 flex justify-center">
          <div className="lg-surface--clear relative inline-flex items-center gap-2 overflow-hidden rounded-full px-4 py-2 text-xs font-bold tracking-wide text-[var(--accent)] uppercase">
            <div className="wc-hairline" />
            <ShieldCheck className="relative z-[5] h-4 w-4 shrink-0 text-[var(--accent)]" />
            <span className="relative z-[5]">Hệ thống Nội vụ &amp; Kỷ luật</span>
          </div>
        </div>

        <GlassCard className="login-enter" padding="p-7 sm:p-8" sheen tilt3d>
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
