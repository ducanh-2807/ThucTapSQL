import { useRef } from "react";
import gsap from "gsap";
import { useGSAP } from "@gsap/react";
import { useAuth } from "../context/AuthContext";
import { useToast } from "../context/ToastContext";
import {
  AssistantStatsPage,
  BattalionWarningsAndEvalPage,
  ChiefErrorCatalogPage,
  ChiefLeaveBanConfigPage,
  ChiefStatsAndErrorsPage,
  ThreeLevelAttendancePage,
} from "./BattalionPages";
import {
  CompanyAttendancePage,
  CompanyBanPage,
  CompanyConfigPage,
  CompanyStatsAndErrorsPage,
} from "./CompanyPages";
import DutyPage from "./DutyPage";
import PenaltiesPage from "./PenaltiesPage";
import {
  AccountsManagementPage,
  DutySchedulePage,
} from "./ScheduleAndAccountsPages";
import {
  ClassRankingView,
  ClassViolationsMonitorPage,
  StudentHomePage,
  StudentViolationsPage,
} from "./StudentPages";

gsap.registerPlugin(useGSAP);

export default function WorkspaceShell({ activeTab }) {
  const { user, refreshWeeks } = useAuth();
  const toast = useToast();
  const stageRef = useRef(null);

  useGSAP(
    () => {
      if (!stageRef.current || !activeTab) return;
      if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

      const root = stageRef.current;
      gsap.fromTo(
        root,
        { autoAlpha: 0, y: 16, scale: 0.985 },
        {
          autoAlpha: 1,
          y: 0,
          scale: 1,
          duration: 0.42,
          ease: "power3.out",
          clearProps: "transform",
        }
      );

      const blocks = root.querySelectorAll(
        ":scope > .lg-content-card, :scope > .space-y-5 > .lg-content-card, :scope > .space-y-4 > .lg-content-card"
      );
      if (blocks.length > 0 && blocks.length <= 6) {
        gsap.fromTo(
          blocks,
          { autoAlpha: 0, y: 12 },
          {
            autoAlpha: 1,
            y: 0,
            duration: 0.36,
            stagger: 0.045,
            ease: "power3.out",
            clearProps: "transform",
          }
        );
      }
    },
    { dependencies: [activeTab], scope: stageRef }
  );

  if (!user) return null;

  let view = null;
  switch (activeTab) {
    // Học viên & Lớp trưởng
    case "hv-trang-chu":
      view = <StudentHomePage user={user} />;
      break;
    case "hv-chi-tiet-loi":
      view = <StudentViolationsPage user={user} />;
      break;
    case "hv-thi-dua-lop":
      view = (
        <ClassRankingView
          maDaiDoi={user.MaDaiDoi}
          canSync={false}
          title={`Thống kê thi đua các Lớp (${user.TenDaiDoi})`}
        />
      );
      break;
    case "hv-lich-truc":
      view = <DutySchedulePage user={user} toast={toast} />;
      break;
    case "lt-vi-pham-lop":
      view = <ClassViolationsMonitorPage user={user} />;
      break;
    case "lt-an-phat-lop":
      view = <PenaltiesPage user={user} toast={toast} />;
      break;

    // Chỉ huy Đại đội
    case "dd-quan-so":
      view = <CompanyAttendancePage user={user} toast={toast} />;
      break;
    case "dd-lich-truc":
      view = <DutySchedulePage user={user} toast={toast} />;
      break;
    case "dd-thong-ke-loi":
      view = <CompanyStatsAndErrorsPage user={user} toast={toast} />;
      break;
    case "dd-tham-so":
      view = <CompanyConfigPage user={user} toast={toast} />;
      break;
    case "dd-cam-tranh-thu":
      view = <CompanyBanPage user={user} toast={toast} />;
      break;
    case "dd-an-phat":
      view = <PenaltiesPage user={user} toast={toast} />;
      break;
    case "dd-tai-khoan":
      view = <AccountsManagementPage user={user} toast={toast} />;
      break;

    // Trợ lý Tiểu đoàn
    case "tltd-quan-so":
      view = <ThreeLevelAttendancePage />;
      break;
    case "tltd-thong-ke":
      view = <AssistantStatsPage toast={toast} />;
      break;
    case "tltd-canh-bao":
      view = <BattalionWarningsAndEvalPage />;
      break;
    case "tltd-lich-truc":
      view = <DutySchedulePage user={user} toast={toast} />;
      break;

    // Thủ trưởng Tiểu đoàn
    case "tttd-quan-so":
      view = <ThreeLevelAttendancePage />;
      break;
    case "tttd-thong-ke-loi":
      view = <ChiefStatsAndErrorsPage user={user} toast={toast} />;
      break;
    case "tttd-cam-tranh-thu":
      view = (
        <ChiefLeaveBanConfigPage refreshWeeks={refreshWeeks} toast={toast} />
      );
      break;
    case "tttd-danh-muc-loi":
      view = <ChiefErrorCatalogPage toast={toast} />;
      break;
    case "tttd-tai-khoan":
      view = <AccountsManagementPage user={user} toast={toast} />;
      break;

    // Tab Trực ban động
    case "truc-ban":
      view = <DutyPage user={user} toast={toast} />;
      break;

    default:
      view = null;
  }

  return (
    <div ref={stageRef} key={activeTab}>
      {view}
    </div>
  );
}
