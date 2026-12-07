import {
  createContext,
  useCallback,
  useContext,
  useMemo,
  useState,
} from "react";

const ToastContext = createContext(null);
const ToastStateContext = createContext([]);

let nextId = 1;

export function ToastProvider({ children }) {
  const [toasts, setToasts] = useState([]);

  const dismissToast = useCallback((id) => {
    setToasts((prev) => prev.filter((item) => item.id !== id));
  }, []);

  const pushToast = useCallback(
    (message, type = "success", duration = 4200) => {
      const id = nextId++;
      setToasts((prev) => [...prev.slice(-3), { id, message, type }]);
      if (duration > 0) {
        window.setTimeout(() => {
          dismissToast(id);
        }, duration);
      }
      return id;
    },
    [dismissToast]
  );

  const success = useCallback((msg) => pushToast(msg, "success"), [pushToast]);
  const error = useCallback(
    (msg) => pushToast(msg, "error", 5200),
    [pushToast]
  );
  const info = useCallback((msg) => pushToast(msg, "info"), [pushToast]);

  // Giá trị hành động Toast bất biến hoàn toàn, không đổi reference khi mảng toasts thay đổi
  const actionsValue = useMemo(
    () => ({
      pushToast,
      dismissToast,
      success,
      error,
      info,
    }),
    [pushToast, dismissToast, success, error, info]
  );

  return (
    <ToastStateContext.Provider value={toasts}>
      <ToastContext.Provider value={actionsValue}>
        {children}
      </ToastContext.Provider>
    </ToastStateContext.Provider>
  );
}

export function useToast() {
  const ctx = useContext(ToastContext);
  if (!ctx) throw new Error("useToast must be used inside ToastProvider");
  return ctx;
}

export function useToastState() {
  return useContext(ToastStateContext);
}
