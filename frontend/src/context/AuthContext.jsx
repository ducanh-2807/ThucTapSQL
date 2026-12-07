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

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);
  const [weeks, setWeeks] = useState([]);
  const [selectedWeekId, setSelectedWeekId] = useState(null);

  const loadWeeks = useCallback(async (workingDate) => {
    try {
      const list = await api.getWeeks(workingDate);
      setWeeks(list || []);
      if (list && list.length > 0) {
        const current = list.find((w) => w.LaTuanHienTai) || list[0];
        setSelectedWeekId((prev) => {
          if (prev && list.some((w) => w.MaTuan === prev)) return prev;
          return current.MaTuan;
        });
      }
    } catch {
      setWeeks([]);
    }
  }, []);

  const bootstrap = useCallback(async () => {
    setLoading(true);
    try {
      const me = await api.me();
      setUser(me);
      await loadWeeks(me.NgayLamViec);
    } catch {
      window.localStorage.removeItem("qlrl_token");
      setUser(null);
      setWeeks([]);
    } finally {
      setLoading(false);
    }
  }, [loadWeeks]);

  useEffect(() => {
    bootstrap();
  }, [bootstrap]);

  const login = useCallback(
    async ({ tenDangNhap, matKhau, ngayHienTai }) => {
      const res = await api.login({
        ten_dang_nhap: tenDangNhap,
        mat_khau: matKhau,
        ngay_hien_tai: ngayHienTai || null,
      });
      if (res.access_token) {
        window.localStorage.setItem("qlrl_token", res.access_token);
      }
      setUser(res.user);
      setSelectedWeekId(null);
      await loadWeeks(res.user?.NgayLamViec);
      return res.user;
    },
    [loadWeeks]
  );

  const logout = useCallback(async () => {
    try {
      await api.logout();
    } catch {
      // ignore logout error
    } finally {
      window.localStorage.removeItem("qlrl_token");
      setUser(null);
      setWeeks([]);
      setSelectedWeekId(null);
    }
  }, []);

  const workingDate = user?.NgayLamViec || null;
  const refreshWeeks = useCallback(
    () => loadWeeks(workingDate),
    [loadWeeks, workingDate]
  );

  const selectedWeek = useMemo(
    () => weeks.find((w) => w.MaTuan === selectedWeekId) || null,
    [weeks, selectedWeekId]
  );

  const value = useMemo(
    () => ({
      user,
      loading,
      weeks,
      selectedWeekId,
      selectedWeek,
      setSelectedWeekId,
      refreshWeeks,
      login,
      logout,
    }),
    [
      user,
      loading,
      weeks,
      selectedWeekId,
      selectedWeek,
      refreshWeeks,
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
