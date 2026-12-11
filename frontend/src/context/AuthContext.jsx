import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import { api } from "../api/client";

const AuthContext = createContext(null);

function saveTabSession(token, userObj) {
  if (token) {
    window.sessionStorage.setItem("qlrl_token", token);
  }
  if (userObj) {
    window.sessionStorage.setItem("qlrl_user", JSON.stringify(userObj));
  }
}

function clearTabSession() {
  window.sessionStorage.removeItem("qlrl_token");
  window.sessionStorage.removeItem("qlrl_user");
}

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);
  const [weeks, setWeeks] = useState([]);
  const [systemToday, setSystemToday] = useState(null);

  const loadSystemAndWeeks = useCallback(async () => {
    try {
      const [todayInfo, weekList] = await Promise.all([
        api.getSystemToday().catch(() => null),
        api.getWeeks({}).catch(() => []),
      ]);
      setSystemToday(todayInfo);
      setWeeks(weekList || []);
    } catch {
      setWeeks([]);
    }
  }, []);

  const bootstrap = useCallback(async () => {
    setLoading(true);
    // Dọn token localStorage cũ (nếu có từ phiên bản v2) để mỗi tab hoàn toàn độc lập
    window.localStorage.removeItem("qlrl_token");

    const tabToken = window.sessionStorage.getItem("qlrl_token");
    if (!tabToken) {
      clearTabSession();
      setUser(null);
      setWeeks([]);
      setLoading(false);
      return;
    }

    try {
      const me = await api.me();
      saveTabSession(tabToken, me);
      setUser(me);
      await loadSystemAndWeeks();
    } catch {
      clearTabSession();
      setUser(null);
      setWeeks([]);
    } finally {
      setLoading(false);
    }
  }, [loadSystemAndWeeks]);

  useEffect(() => {
    bootstrap();
  }, [bootstrap]);

  const login = useCallback(
    async ({ tenDangNhap, matKhau }) => {
      const res = await api.login({
        ten_dang_nhap: tenDangNhap,
        mat_khau: matKhau,
      });
      if (res.access_token) {
        saveTabSession(res.access_token, res.user);
      }
      setUser(res.user);
      if (res.system_today) {
        setSystemToday(res.system_today);
      }
      await loadSystemAndWeeks();
      return res.user;
    },
    [loadSystemAndWeeks]
  );

  const logout = useCallback(async () => {
    try {
      await api.logout();
    } catch {
      // ignore logout network error
    } finally {
      clearTabSession();
      setUser(null);
      setWeeks([]);
      setSystemToday(null);
    }
  }, []);

  const currentWeekId = useMemo(() => {
    if (systemToday?.MaTuanHienTai) return Number(systemToday.MaTuanHienTai);
    const current = weeks.find((w) => w.LaTuanHienTai) || weeks[0];
    return current ? current.MaTuan : null;
  }, [systemToday?.MaTuanHienTai, weeks]);

  const currentWeek = useMemo(
    () => weeks.find((w) => w.MaTuan === currentWeekId) || null,
    [weeks, currentWeekId]
  );

  const value = useMemo(
    () => ({
      user,
      loading,
      weeks,
      systemToday,
      currentWeekId,
      currentWeek,
      refreshWeeks: loadSystemAndWeeks,
      login,
      logout,
    }),
    [
      user,
      loading,
      weeks,
      systemToday,
      currentWeekId,
      currentWeek,
      loadSystemAndWeeks,
      login,
      logout,
    ]
  );

  return (
    <AuthContext.Provider value={value}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider");
  return ctx;
}
