import { useRef } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import {
  Award,
  BarChart3,
  BookOpenCheck,
  CalendarDays,
  ClipboardCheck,
  FileWarning,
  KeyRound,
  LayoutGrid,
  ShieldAlert,
  ShieldCheck,
  SlidersHorizontal,
  Sparkles,
  UserCheck,
  Users,
} from "lucide-react";

gsap.registerPlugin(useGSAP);

const BASE_MENUS = {
  HocVien: [
    {
      id: "hv-trang-chu",
      label: "Trang chủ cá nhân",
      caption: "Nhãn Xanh/Đỏ & điểm tuần",
      icon: Award,
    },
    {
      id: "hv-chi-tiet-loi",
      label: "Chi tiết lỗi cá nhân",
      caption: "Lịch sử lỗi tuần & tất cả",
      icon: FileWarning,
    },
    {
      id: "hv-thi-dua-lop",
      label: "Thi đua các Lớp",
      caption: "Xếp hạng trong Đại đội",
      icon: BarChart3,
    },
    {
      id: "hv-lich-truc",
      label: "Lịch trực ban Đại đội",
      caption: "Theo dõi ca trực tuần",
      icon: CalendarDays,
    },
  ],
  LopTruong: [
    {
      id: "hv-trang-chu",
      label: "Trang chủ cá nhân",
      caption: "Nhãn Xanh/Đỏ & điểm tuần",
      icon: Award,
    },
    {
      id: "hv-chi-tiet-loi",
      label: "Chi tiết lỗi cá nhân",
      caption: "Lịch sử lỗi của bản thân",
      icon: FileWarning,
    },
    {
      id: "hv-thi-dua-lop",
      label: "Thi đua các Lớp",
      caption: "Xếp hạng trong Đại đội",
      icon: BarChart3,
    },
    {
      id: "hv-lich-truc",
      label: "Lịch trực ban Đại đội",
      caption: "Theo dõi ca trực tuần",
      icon: CalendarDays,
    },
    {
      id: "lt-vi-pham-lop",
      label: "Vi phạm thành viên lớp",
      caption: "Tra cứu lỗi & án phạt lớp",
      icon: Users,
    },
    {
      id: "lt-an-phat-lop",
      label: "Án phạt trong lớp",
      caption: "Nhập & quản lý án phạt",
      icon: ShieldAlert,
    },
  ],
  ChiHuyDaiDoi: [
    {
      id: "dd-quan-so",
      label: "Cập nhật quân số",
      caption: "Chấm nhanh & hàng loạt",
      icon: Users,
    },
    {
      id: "dd-lich-truc",
      label: "Lịch trực ban Đại đội",
      caption: "Điều phối theo ngày",
      icon: CalendarDays,
    },
    {
      id: "dd-thong-ke-loi",
      label: "Thống kê & Lỗi Đại đội",
      caption: "Xếp hạng, chấm & cảnh báo",
      icon: LayoutGrid,
    },
    {
      id: "dd-tham-so",
      label: "Cấu hình tham số ĐĐ",
      caption: "Hệ số & ngưỡng điểm",
      icon: SlidersHorizontal,
    },
    {
      id: "dd-cam-tranh-thu",
      label: "Lệnh cấm tranh thủ ĐĐ",
      caption: "Bật/gỡ & lịch sử cấm",
      icon: ShieldCheck,
    },
    {
      id: "dd-an-phat",
      label: "Quản lý án phạt HV",
      caption: "Án phạt toàn Đại đội",
      icon: ShieldAlert,
    },
    {
      id: "dd-tai-khoan",
      label: "Tài khoản Đại đội",
      caption: "Reset & khóa/mở khóa",
      icon: KeyRound,
    },
  ],
  TroLyTieuDoan: [
    {
      id: "tltd-quan-so",
      label: "Xem quân số 3 cấp",
      caption: "Theo Đại đội, Lớp, Phòng",
      icon: Users,
    },
    {
      id: "tltd-thong-ke",
      label: "Thống kê lỗi Tiểu đoàn",
      caption: "Xếp hạng & tra cứu lỗi",
      icon: BarChart3,
    },
    {
      id: "tltd-canh-bao",
      label: "Cảnh báo & Nhãn Xanh/Đỏ",
      caption: "Toàn Tiểu đoàn",
      icon: LayoutGrid,
    },
    {
      id: "tltd-lich-truc",
      label: "Lịch trực ban Tiểu đoàn",
      caption: "Điều phối cán bộ trực",
      icon: CalendarDays,
    },
  ],
  ThuTruongTieuDoan: [
    {
      id: "tttd-quan-so",
      label: "Xem quân số 3 cấp",
      caption: "Giám sát toàn Tiểu đoàn",
      icon: Users,
    },
    {
      id: "tttd-thong-ke-loi",
      label: "Thống kê & Lỗi TĐ",
      caption: "Thi đua, sửa/xóa & tra sâu",
      icon: LayoutGrid,
    },
    {
      id: "tttd-cam-tranh-thu",
      label: "Cấu hình lệnh tranh thủ",
      caption: "Tuần, toàn TĐ & các ĐĐ",
      icon: ShieldCheck,
    },
    {
      id: "tttd-danh-muc-loi",
      label: "Ban hành danh mục lỗi",
      caption: "Thêm, sửa & xóa lỗi chuẩn",
      icon: BookOpenCheck,
    },
    {
      id: "tttd-tai-khoan",
      label: "Tài khoản toàn đơn vị",
      caption: "Học viên & Cán bộ",
      icon: KeyRound,
    },
  ],
};

export function getNavItemsForUser(user) {
  if (!user) return [];
  const base = [...(BASE_MENUS[user.VaiTroThucTe] || BASE_MENUS.HocVien)];

  // Thủ trưởng Tiểu đoàn không tham gia trực ban nên không có tab Trực ban
  if (user.CapTrucBanHomNay && user.VaiTroThucTe !== "ThuTruongTieuDoan") {
    base.push({
      id: "truc-ban",
      label: "Trực ban",
      caption:
        user.CapTrucBanHomNay === "TieuDoan"
          ? "Kíp trực Tiểu đoàn hôm nay"
          : "Kíp trực Đại đội hôm nay",
      icon: ClipboardCheck,
      isDutyHighlight: true,
      dutyLevel: user.CapTrucBanHomNay,
    });
  }

  return base;
}

export default function GlassRail({ user, activeTab, onSelectTab }) {
  const railRef = useRef(null);
  const items = getNavItemsForUser(user);

  useGSAP(
    () => {
      const prefersReduced = window.matchMedia(
        "(prefers-reduced-motion: reduce)"
      ).matches;
      if (prefersReduced) return;

      gsap.fromTo(
        ".rail-nav-item",
        { autoAlpha: 0, x: -10 },
        {
          autoAlpha: 1,
          x: 0,
          duration: 0.3,
          stagger: 0.035,
          ease: "power3.out",
        }
      );
    },
    { scope: railRef, dependencies: [user?.TenDangNhap, user?.CapTrucBanHomNay] }
  );

  return (
    <aside
      ref={railRef}
      aria-label="Điều hướng chính"
      className="lg:sticky lg:top-6 lg:self-start"
    >
      <nav className="lg-surface relative overflow-hidden rounded-[28px] p-2.5 lg:w-[258px]">
        <div className="wc-hairline" />

        <div className="relative z-[5] hidden items-center gap-2.5 px-3 pt-2 pb-3 lg:flex">
          <div className="flex h-9 w-9 items-center justify-center rounded-2xl bg-[var(--accent)] text-white shadow-sm">
            <UserCheck className="h-4.5 w-4.5" />
          </div>
          <div className="min-w-0">
            <div className="truncate text-xs font-bold tracking-wide text-[var(--accent)] uppercase">
              Nội vụ • Kỷ luật
            </div>
            <div className="truncate text-[11px] text-[var(--text-muted)]">
              Điều hành rèn luyện
            </div>
          </div>
        </div>

        <ul className="relative z-[5] flex flex-row gap-1.5 overflow-x-auto lg:flex-col">
          {items.map((item) => {
            const Icon = item.icon;
            const active = activeTab === item.id;
            const duty = Boolean(item.isDutyHighlight);

            return (
              <li key={item.id} className="rail-nav-item shrink-0">
                <button
                  type="button"
                  onClick={() => onSelectTab(item.id)}
                  className={`group relative flex w-full items-center gap-3 rounded-[20px] px-3.5 py-2.5 text-left transition-all duration-200 ${
                    active
                      ? duty
                        ? "bg-gradient-to-r from-[#0F6E4D] to-[#1E4D3B] text-white shadow-[0_10px_24px_-8px_rgba(15,110,77,0.5)]"
                        : "bg-[var(--accent)] text-white shadow-[0_10px_22px_-10px_rgba(30,77,59,0.5)]"
                      : duty
                        ? "border border-[var(--duty-border)] bg-[var(--duty-glow)] text-[var(--duty-fg)] hover:bg-[rgba(16,150,104,0.22)]"
                        : "text-[var(--text-secondary)] hover:bg-white/75 hover:text-[var(--text-primary)]"
                  }`}
                >
                  <span
                    className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-xl transition ${
                      active
                        ? "bg-white/18 text-white"
                        : duty
                          ? "bg-white/85 text-[var(--duty-fg)] shadow-xs"
                          : "bg-black/[0.04] text-[var(--text-secondary)] group-hover:bg-white"
                    }`}
                  >
                    <Icon className="h-4 w-4" />
                  </span>

                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-1.5">
                      <span className="truncate text-[13.5px] font-semibold">
                        {item.label}
                      </span>
                      {duty && (
                        <Sparkles
                          className={`h-3.5 w-3.5 shrink-0 ${
                            active ? "text-[#A7F3D0]" : "text-[#0B6B49]"
                          }`}
                        />
                      )}
                    </div>
                    <div
                      className={`hidden truncate text-[11px] lg:block ${
                        active
                          ? "text-white/80"
                          : duty
                            ? "text-[var(--duty-fg)]/85"
                            : "text-[var(--text-muted)]"
                      }`}
                    >
                      {item.caption}
                    </div>
                  </div>
                </button>
              </li>
            );
          })}
        </ul>
      </nav>
    </aside>
  );
}
