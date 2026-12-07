import { useEffect, useState } from "react";
import LiquidBackground from "./components/LiquidBackground";
import GlassRail, { getNavItemsForUser } from "./components/GlassRail";
import Topbar from "./components/Topbar";
import ToastContainer from "./components/Toast";
import { AuthProvider, useAuth } from "./context/AuthContext";
import { ToastProvider } from "./context/ToastContext";
import LoginPage from "./pages/LoginPage";
import WorkspaceShell from "./pages/WorkspaceShell";

function AppShell() {
  const { user, loading } = useAuth();
  const [activeTab, setActiveTab] = useState("");

  useEffect(() => {
    if (!user) {
      setActiveTab("");
      return;
    }
    const items = getNavItemsForUser(user);
    if (items.length > 0 && !items.some((i) => i.id === activeTab)) {
      setActiveTab(items[0].id);
    }
  }, [user, activeTab]);

  if (loading) {
    return (
      <div className="relative z-10 flex min-h-screen items-center justify-center p-6">
        <div className="lg-surface relative overflow-hidden rounded-[24px] px-7 py-5 text-sm font-semibold text-[var(--text-secondary)]">
          <div className="wc-hairline" />
          <span className="relative z-[5]">Đang khôi phục phiên làm việc...</span>
        </div>
      </div>
    );
  }

  if (!user) {
    return <LoginPage />;
  }

  return (
    <div className="relative z-10 mx-auto max-w-[1440px] px-4 pt-4 pb-12 sm:px-6">
      <Topbar />

      <div className="mt-5 grid gap-5 lg:grid-cols-[248px_minmax(0,1fr)]">
        <GlassRail
          user={user}
          activeTab={activeTab}
          onSelectTab={setActiveTab}
        />
        <main className="min-w-0">
          <WorkspaceShell activeTab={activeTab} />
        </main>
      </div>
    </div>
  );
}

export default function App() {
  return (
    <ToastProvider>
      <AuthProvider>
        <div className="relative min-h-screen">
          <LiquidBackground />
          <AppShell />
          <ToastContainer />
        </div>
      </AuthProvider>
    </ToastProvider>
  );
}
