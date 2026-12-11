const API_BASE = "/api";

function buildQuery(params = {}) {
  const search = new URLSearchParams();
  Object.entries(params).forEach(([key, value]) => {
    if (Array.isArray(value)) {
      const cleaned = [];
      for (const v of value) {
        if (v !== undefined && v !== null && v !== "") {
          cleaned.push(v);
        }
      }
      if (cleaned.length > 0) {
        search.append(key, cleaned.join(","));
      }
      return;
    }
    if (value !== undefined && value !== null && value !== "") {
      search.append(key, String(value));
    }
  });
  const qs = search.toString();
  return qs ? `?${qs}` : "";
}

async function request(path, options = {}) {
  const { method = "GET", body, params, headers = {}, signal } = options;
  // Đọc token độc lập từng tab từ sessionStorage (không dùng chung Cookie / localStorage)
  const token = window.sessionStorage.getItem("qlrl_token");

  const finalHeaders = {
    ...headers,
  };
  if (body !== undefined) {
    finalHeaders["Content-Type"] = "application/json";
  }
  if (token) {
    finalHeaders["Authorization"] = `Bearer ${token}`;
  }

  const res = await fetch(`${API_BASE}${path}${buildQuery(params)}`, {
    method,
    credentials: "omit",
    headers: finalHeaders,
    body: body !== undefined ? JSON.stringify(body) : undefined,
    signal,
  });

  let data = null;
  const contentType = res.headers.get("content-type") || "";
  if (contentType.includes("application/json")) {
    data = await res.json();
  } else {
    const text = await res.text();
    data = text ? { detail: text } : null;
  }

  if (!res.ok) {
    const msg =
      (data && (data.detail || data.message || data.ThongBao)) ||
      `Yêu cầu thất bại (${res.status})`;
    const err = new Error(typeof msg === "string" ? msg : JSON.stringify(msg));
    err.status = res.status;
    err.data = data;
    throw err;
  }

  return data;
}

export const api = {
  // System & Auth
  getSystemToday: (signal) => request("/system/today", { signal }),
  login: (payload) => request("/auth/login", { method: "POST", body: payload }),
  me: (signal) => request("/auth/me", { signal }),
  changePassword: (payload) =>
    request("/auth/change-password", { method: "POST", body: payload }),
  logout: () => request("/auth/logout", { method: "POST" }),

  // Common lookups (tất cả lọc 100% tại SQL Server)
  getWeeks: (arg, signal) => {
    const params =
      typeof arg === "string" ? { ngay_hien_tai: arg } : arg || {};
    return request("/weeks", { params, signal });
  },
  getCompanies: (params, signal) => request("/companies", { params, signal }),
  getClasses: (arg, signal) => {
    const params =
      typeof arg === "string" || arg === null ? { ma_dai_doi: arg } : arg || {};
    return request("/classes", { params, signal });
  },
  getRooms: (arg, signal) => {
    const params =
      typeof arg === "string" || arg === null ? { ma_dai_doi: arg } : arg || {};
    return request("/rooms", { params, signal });
  },
  getStudents: (params, signal) => request("/students", { params, signal }),
  getStudentsSummary: (arg, signal) => {
    const params =
      typeof arg === "string" || arg === null ? { ma_dai_doi: arg } : arg || {};
    return request("/students/summary", { params, signal });
  },
  getErrorCatalog: (params, signal) =>
    request("/error-catalog", { params, signal }),
  getDutyOfficers: (arg, signal) => {
    const params =
      typeof arg === "string" ? { tu_khoa: arg } : arg || {};
    return request("/duty-officers", { params, signal });
  },

  // Hồ sơ, Án phạt & Tài khoản
  getWeeklyProfile: (params, signal) =>
    request("/profile/weekly", { params, signal }),
  getMyViolations: (params, signal) =>
    request("/profile/violations", { params, signal }),
  getStudentWeeklyProfile: (maHv, maTuan, signal) =>
    request(`/students/${encodeURIComponent(maHv)}/weekly-profile`, {
      params: { ma_tuan: maTuan },
      signal,
    }),
  getPersonalViolations: (params, signal) =>
    request("/violations/personal", { params, signal }),
  getRoomViolations: (params, signal) =>
    request("/violations/rooms", { params, signal }),
  getDutyLog: (params, signal) =>
    request("/violations/duty-log", { params, signal }),
  getPenalties: (params, signal) => request("/penalties", { params, signal }),
  createPenalties: (payload) =>
    request("/penalties", { method: "POST", body: payload }),
  updatePenalty: (maAnPhat, payload) =>
    request(`/penalties/${maAnPhat}`, { method: "PUT", body: payload }),
  deletePenalty: (maAnPhat) =>
    request(`/penalties/${maAnPhat}`, { method: "DELETE" }),
  batchDeletePenalties: (maAnPhatIds) =>
    request("/penalties/batch-delete", {
      method: "POST",
      body: { ma_an_phat_ids: maAnPhatIds },
    }),
  getAccounts: (params, signal) => request("/accounts", { params, signal }),
  resetPasswordSingle: (tenDangNhap) =>
    request("/accounts/reset-password", {
      method: "POST",
      body: { ten_dang_nhap: tenDangNhap },
    }),
  batchResetPasswords: (usernames) =>
    request("/accounts/batch-reset-password", {
      method: "POST",
      body: { usernames },
    }),
  lockAccountSingle: (tenDangNhap, trangThaiMoi) =>
    request("/accounts/lock", {
      method: "POST",
      body: { ten_dang_nhap: tenDangNhap, trang_thai_moi: trangThaiMoi },
    }),
  batchLockAccounts: (usernames, trangThaiMoi) =>
    request("/accounts/batch-lock", {
      method: "POST",
      body: { usernames, trang_thai_moi: trangThaiMoi },
    }),

  // Chấm nội vụ
  batchPersonalViolations: (payload) =>
    request("/violations/personal/batch", { method: "POST", body: payload }),
  batchRoomViolations: (payload) =>
    request("/violations/room/batch", { method: "POST", body: payload }),
  updateViolation: (loaiBang, maBanGhi, payload) =>
    request(`/violations/${loaiBang}/${maBanGhi}`, {
      method: "PUT",
      body: payload,
    }),
  deleteViolation: (loaiBang, maBanGhi, capCham) =>
    request(`/violations/${loaiBang}/${maBanGhi}`, {
      method: "DELETE",
      params: { cap_cham: capCham },
    }),
  batchDeleteViolations: (payload) =>
    request("/violations/batch-delete", { method: "POST", body: payload }),

  // Đại đội
  updateAttendanceSingle: (maHv, trangThai) =>
    request("/company/attendance/single", {
      method: "PUT",
      body: { ma_hv: maHv, trang_thai: trangThai },
    }),
  batchUpdateAttendance: (payload) =>
    request("/company/attendance/batch", { method: "PUT", body: payload }),
  resetAllAttendance: () =>
    request("/company/attendance/reset-all", { method: "POST" }),
  updateCompanyConfig: (payload) =>
    request("/company/config", { method: "PUT", body: payload }),
  manageCompanyBan: (payload) =>
    request("/company/bans", { method: "POST", body: payload }),
  batchManageCompanyBans: (payload) =>
    request("/company/bans/batch", { method: "POST", body: payload }),
  getCompanyBanHistory: (params, signal) =>
    request("/bans/history", { params, signal }),

  // Thống kê & Lịch trực
  getCompanyRanking: (arg, signal) => {
    const params = typeof arg === "number" ? { ma_tuan: arg } : arg || {};
    return request("/rankings/companies", { params, signal });
  },
  getClassRanking: (arg, maDaiDoi, signal) => {
    const params =
      typeof arg === "number"
        ? { ma_tuan: arg, ma_dai_doi: maDaiDoi }
        : arg || {};
    return request("/rankings/classes", { params, signal });
  },
  syncStats: (maTuan) =>
    request("/stats/sync", { method: "POST", body: { ma_tuan: maTuan } }),
  getLeaveEvaluation: (params, signal) =>
    request("/evaluations", { params, signal }),
  getWarnings: (params, signal) => request("/warnings", { params, signal }),
  getDutySchedule: (params, signal) =>
    request("/duty-schedule", { params, signal }),
  manageDutySchedule: (payload) =>
    request("/duty-schedule", { method: "POST", body: payload }),

  // Tiểu đoàn
  createWeek: (payload) =>
    request("/battalion/weeks", { method: "POST", body: payload }),
  updateWeek: (maTuan, payload) =>
    request(`/battalion/weeks/${maTuan}`, { method: "PUT", body: payload }),
  createErrorCatalogItem: (payload) =>
    request("/battalion/error-catalog", { method: "POST", body: payload }),
  updateErrorCatalogItem: (maLoi, payload) =>
    request(`/battalion/error-catalog/${encodeURIComponent(maLoi)}`, {
      method: "PUT",
      body: payload,
    }),
  deleteErrorCatalogItem: (maLoi) =>
    request(`/battalion/error-catalog/${encodeURIComponent(maLoi)}`, {
      method: "DELETE",
    }),
};
