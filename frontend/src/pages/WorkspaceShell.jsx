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

export default function WorkspaceShell({ activeTab }) {
  const { user, refreshWeeks } = useAuth();
  const toast = useToast();

  if (!user) return null;

  switch (activeTab) {
    // Học viên & Lớp trưởng
    case "hv-trang-chu":
      return <StudentHomePage user={user} />;
    case "hv-chi-tiet-loi":
      return <StudentViolationsPage user={user} />;
    case "hv-thi-dua-lop":
      return (
        <ClassRankingView
          maDaiDoi={user.MaDaiDoi}
          canSync={false}
          title={`Thống kê thi đua các Lớp (${user.TenDaiDoi})`}
        />
      );
    case "hv-lich-truc":
      return <DutySchedulePage user={user} toast={toast} />;
    case "lt-vi-pham-lop":
      return <ClassViolationsMonitorPage user={user} />;
    case "lt-an-phat-lop":
      return <PenaltiesPage user={user} toast={toast} />;

    // Chỉ huy Đại đội
    case "dd-quan-so":
      return <CompanyAttendancePage user={user} toast={toast} />;
    case "dd-lich-truc":
      return <DutySchedulePage user={user} toast={toast} />;
    case "dd-thong-ke-loi":
      return <CompanyStatsAndErrorsPage user={user} toast={toast} />;
    case "dd-tham-so":
      return <CompanyConfigPage user={user} toast={toast} />;
    case "dd-cam-tranh-thu":
      return <CompanyBanPage user={user} toast={toast} />;
    case "dd-an-phat":
      return <PenaltiesPage user={user} toast={toast} />;
    case "dd-tai-khoan":
      return <AccountsManagementPage user={user} toast={toast} />;

    // Trợ lý Tiểu đoàn
    case "tltd-quan-so":
      return <ThreeLevelAttendancePage />;
    case "tltd-thong-ke":
      return <AssistantStatsPage toast={toast} />;
    case "tltd-canh-bao":
      return <BattalionWarningsAndEvalPage />;
    case "tltd-lich-truc":
      return <DutySchedulePage user={user} toast={toast} />;

    // Thủ trưởng Tiểu đoàn
    case "tttd-quan-so":
      return <ThreeLevelAttendancePage />;
    case "tttd-thong-ke-loi":
      return <ChiefStatsAndErrorsPage user={user} toast={toast} />;
    case "tttd-cam-tranh-thu":
      return (
        <ChiefLeaveBanConfigPage refreshWeeks={refreshWeeks} toast={toast} />
      );
    case "tttd-danh-muc-loi":
      return <ChiefErrorCatalogPage toast={toast} />;
    case "tttd-tai-khoan":
      return <AccountsManagementPage user={user} toast={toast} />;

    // Tab Trực ban động
    case "truc-ban":
      return <DutyPage user={user} toast={toast} />;

    default:
      return null;
  }
}
