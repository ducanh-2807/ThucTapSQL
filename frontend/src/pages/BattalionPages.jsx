import { useCallback, useEffect, useRef, useState } from "react";
import {
  Ban,
  BookOpenCheck,
  CalendarPlus,
  CheckCircle2,
  Edit3,
  Lock,
  Plus,
  Search,
  ShieldCheck,
  Trash2,
} from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import CascadingUnitFilters from "../components/CascadingUnitFilters";
import ConfirmModal from "../components/ConfirmModal";
import GlassModal from "../components/GlassModal";
import MultiSelectList from "../components/MultiSelectList";
import StatusBadge from "../components/StatusBadge";
import {
  CompanyRankingView,
  LeaveEvaluationView,
  WarningsListView,
} from "../components/StatsViews";
import StudentDetailDrawer from "../components/StudentDetailDrawer";
import ViolationRecorderPanel from "../components/ViolationRecorderPanel";
import { MultiWeekFilter, SingleWeekSelect } from "../components/WeekFilters";
import { ClassRankingView } from "./StudentPages";

const ATTENDANCE_STATUSES = [
  "Có mặt",
  "Tranh thủ",
  "Đi viện",
  "Công tác",
  "Nghỉ phép",
];

function formatTimeVi(iso) {
  if (!iso) return "";
  const dt = new Date(iso);
  if (Number.isNaN(dt.getTime())) return iso;
  return dt.toLocaleString("vi-VN", {
    day: "2-digit",
    month: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  });
}

/** Mục 1 Trợ lý TĐ & Thủ trưởng TĐ: Xem quân số 3 cấp (100% lọc trên SQL) */
export function ThreeLevelAttendancePage() {
  const { currentWeekId } = useAuth();
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [trangThai, setTrangThai] = useState("");
  const [chiLayVangMat, setChiLayVangMat] = useState(false);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);

  const [summary, setSummary] = useState(null);
  const [students, setStudents] = useState([]);
  const [selectedHv, setSelectedHv] = useState(null);

  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");
  const dsMaLcnKey = unitFilters.lcnIds.join(",");
  const dsMaPhongKey = unitFilters.phongIds.join(",");

  useEffect(() => {
    const controller = new AbortController();
    api
      .getStudentsSummary(
        {
          ds_ma_dai_doi: dsMaDaiDoiKey || null,
          ds_ma_lcn: dsMaLcnKey || null,
          ds_ma_phong: dsMaPhongKey || null,
        },
        controller.signal
      )
      .then(setSummary)
      .catch((err) => {
        if (err.name !== "AbortError") setSummary(null);
      });

    api
      .getStudents(
        {
          ds_ma_dai_doi: dsMaDaiDoiKey || null,
          ds_ma_lcn: dsMaLcnKey || null,
          ds_ma_phong: dsMaPhongKey || null,
          trang_thai: trangThai || null,
          chi_lay_vang_mat: chiLayVangMat,
          tu_khoa: tuKhoa || null,
        },
        controller.signal
      )
      .then((list) => setStudents(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setStudents([]);
      });

    return () => controller.abort();
  }, [
    dsMaDaiDoiKey,
    dsMaLcnKey,
    dsMaPhongKey,
    trangThai,
    chiLayVangMat,
    tuKhoa,
  ]);

  return (
    <>
      <div className="space-y-5">
        <section className="lg-content-card p-5">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h2 className="text-lg font-bold text-[var(--text-primary)]">
                Quân số 3 cấp toàn Tiểu đoàn (Chỉ xem)
              </h2>
              <p className="text-xs text-[var(--text-muted)]">
                Lọc đa chọn phân tầng Đại đội → Lớp → Phòng trực tiếp trên SQL Server.
              </p>
            </div>
            <button
              type="button"
              onClick={() => {
                setChiLayVangMat((prev) => !prev);
                setTrangThai("");
              }}
              className={chiLayVangMat ? "btn-primary text-xs" : "btn-glass text-xs"}
            >
              Chỉ người vắng mặt
            </button>
          </div>

          {summary && (
            <div className="mt-4 grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:grid-cols-6">
              {[
                { label: "Tổng quân số", val: summary.TongQuanSo, cls: "text-[var(--text-primary)]" },
                { label: "Có mặt", val: summary.SoCoMat, cls: "text-[#0B6B49]" },
                { label: "Tranh thủ", val: summary.SoTranhThu, cls: "text-[#7B5202]" },
                { label: "Đi viện", val: summary.SoDiVien, cls: "text-[#A82020]" },
                { label: "Công tác", val: summary.SoCongTac, cls: "text-[var(--accent)]" },
                { label: "Nghỉ phép", val: summary.SoNghiPhep, cls: "text-[#9A4E04]" },
              ].map((item) => (
                <div
                  key={item.label}
                  className="rounded-2xl border border-black/[0.06] bg-black/[0.02] px-3.5 py-2.5"
                >
                  <div className="text-[11px] text-[var(--text-muted)]">
                    {item.label}
                  </div>
                  <div className={`mt-0.5 text-xl font-bold tabular-nums ${item.cls}`}>
                    {item.val}
                  </div>
                </div>
              ))}
            </div>
          )}

          <div className="mt-4 flex flex-wrap items-center gap-2">
            <CascadingUnitFilters
              daiDoiIds={unitFilters.daiDoiIds}
              lcnIds={unitFilters.lcnIds}
              phongIds={unitFilters.phongIds}
              onChangeFilters={setUnitFilters}
              hasExtraFilters={
                Boolean(trangThai || searchInput) || chiLayVangMat
              }
              onResetAll={() => {
                setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
                setTrangThai("");
                setChiLayVangMat(false);
                setSearchInput("");
              }}
            />

            <select
              value={trangThai}
              onChange={(e) => {
                setTrangThai(e.target.value);
                if (e.target.value) setChiLayVangMat(false);
              }}
              className="glass-input min-h-[36px] w-auto py-1 text-xs"
            >
              <option value="">Mọi trạng thái</option>
              {ATTENDANCE_STATUSES.map((st) => (
                <option key={st} value={st}>
                  {st}
                </option>
              ))}
            </select>

            <div className="relative min-w-[220px] flex-1 max-w-xs">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
                placeholder="Tìm tên, MaHV..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>
          </div>
        </section>

        <section className="lg-content-card p-5">
          <div className="mb-3 flex items-center justify-between text-xs font-semibold text-[var(--text-secondary)]">
            <span>Danh sách học viên</span>
            <span className="tabular-nums">{students.length} học viên</span>
          </div>

          <div className="max-h-[460px] space-y-1.5 overflow-y-auto pr-1">
            {students.map((hv) => (
              <button
                key={hv.MaHV}
                type="button"
                onClick={() => setSelectedHv(hv.MaHV)}
                className="flex w-full flex-wrap items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-4 py-2.5 text-left transition hover:border-[var(--accent-ring)] hover:bg-[#FAFDFB]"
              >
                <div>
                  <span className="text-sm font-semibold text-[var(--text-primary)]">
                    {hv.HoTen}
                  </span>
                  <span className="ml-1.5 text-xs text-[var(--text-muted)] tabular-nums">
                    • {hv.MaHV}
                  </span>
                  <div className="text-xs text-[var(--text-muted)]">
                    {hv.TenDaiDoi} • {hv.TenLCN} • {hv.TenPhong} •{" "}
                    {hv.VaiTroHienThi}
                  </div>
                </div>
                <StatusBadge
                  variant={hv.DangCoMat ? "green" : "yellow"}
                  label={hv.TrangThai}
                />
              </button>
            ))}
          </div>
        </section>
      </div>

      <StudentDetailDrawer
        maHv={selectedHv}
        maTuan={currentWeekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}

/** Mục 2 Trợ lý TĐ: 03 tab con Thống kê lỗi Tiểu đoàn */
export function AssistantStatsPage({ toast }) {
  const { currentWeekId } = useAuth();
  const [subTab, setSubTab] = useState("company-ranking");
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [capChamFilter, setCapChamFilter] = useState("");
  const [nhomLoiFilter, setNhomLoiFilter] = useState("");
  const [selectedWeekIds, setSelectedWeekIds] = useState(() =>
    currentWeekId ? [currentWeekId] : []
  );
  const weekFilterInitRef = useRef(Boolean(currentWeekId));
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [violations, setViolations] = useState([]);
  const [selectedHv, setSelectedHv] = useState(null);

  useEffect(() => {
    if (!weekFilterInitRef.current && currentWeekId) {
      weekFilterInitRef.current = true;
      setSelectedWeekIds([currentWeekId]);
    }
  }, [currentWeekId]);

  const dsMaTuanKey = selectedWeekIds.join(",");
  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");
  const dsMaLcnKey = unitFilters.lcnIds.join(",");
  const dsMaPhongKey = unitFilters.phongIds.join(",");

  useEffect(() => {
    if (subTab !== "all-violations" || (!weekFilterInitRef.current && !currentWeekId))
      return;
    const controller = new AbortController();
    api
      .getPersonalViolations(
        {
          ds_ma_tuan: dsMaTuanKey || null,
          ds_ma_dai_doi: dsMaDaiDoiKey || null,
          ds_ma_lcn: dsMaLcnKey || null,
          ds_ma_phong: dsMaPhongKey || null,
          cap_cham: capChamFilter || null,
          nhom_loi: nhomLoiFilter || null,
          tu_khoa: tuKhoa || null,
        },
        controller.signal
      )
      .then((list) => setViolations(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setViolations([]);
      });
    return () => controller.abort();
  }, [
    subTab,
    currentWeekId,
    dsMaTuanKey,
    dsMaDaiDoiKey,
    dsMaLcnKey,
    dsMaPhongKey,
    capChamFilter,
    nhomLoiFilter,
    tuKhoa,
  ]);

  const drawerWeekId =
    selectedWeekIds.length === 1 ? selectedWeekIds[0] : currentWeekId;
  const isDefaultWeeks =
    currentWeekId &&
    selectedWeekIds.length === 1 &&
    selectedWeekIds[0] === currentWeekId;

  return (
    <>
      <div className="space-y-4">
        <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4">
          <h2 className="text-base font-bold text-[var(--text-primary)]">
            Thống kê lỗi toàn Tiểu đoàn
          </h2>
          <div className="flex flex-wrap gap-1.5">
            {[
              { id: "company-ranking", label: "Xếp hạng Đại đội (1x)" },
              { id: "class-ranking", label: "Xếp hạng Lớp theo ĐĐ" },
              { id: "all-violations", label: "Danh sách lỗi toàn TĐ (chỉ xem)" },
            ].map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => setSubTab(t.id)}
                className={subTab === t.id ? "btn-primary text-xs" : "btn-glass text-xs"}
              >
                {t.label}
              </button>
            ))}
          </div>
        </section>

        {subTab === "company-ranking" && <CompanyRankingView canSync toast={toast} />}

        {subTab === "class-ranking" && (
          <ClassRankingView title="Xếp hạng các Lớp chuyên ngành" />
        )}

        {subTab === "all-violations" && (
          <section className="lg-content-card p-5">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <h3 className="text-base font-bold text-[var(--text-primary)]">
                  Danh sách lỗi phát sinh toàn Tiểu đoàn ({violations.length})
                </h3>
                <p className="text-xs text-[var(--text-muted)]">
                  Lọc đa chọn phân tầng &amp; 1 hoặc nhiều tuần trực tiếp trên SQL Server; bấm vào tên học viên để xem hồ sơ tuần.
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <MultiWeekFilter
                  selectedWeekIds={selectedWeekIds}
                  currentWeekId={currentWeekId}
                  onChange={setSelectedWeekIds}
                />
                <CascadingUnitFilters
                  daiDoiIds={unitFilters.daiDoiIds}
                  lcnIds={unitFilters.lcnIds}
                  phongIds={unitFilters.phongIds}
                  onChangeFilters={setUnitFilters}
                  hasExtraFilters={
                    Boolean(capChamFilter || nhomLoiFilter || searchInput) ||
                    !isDefaultWeeks
                  }
                  onResetAll={() => {
                    setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
                    setCapChamFilter("");
                    setNhomLoiFilter("");
                    setSearchInput("");
                    if (currentWeekId) setSelectedWeekIds([currentWeekId]);
                  }}
                />
                <select
                  value={capChamFilter}
                  onChange={(e) => setCapChamFilter(e.target.value)}
                  className="glass-input min-h-[36px] w-auto py-1 text-xs"
                >
                  <option value="">Tất cả cấp chấm</option>
                  <option value="DaiDoi">Cấp Đại đội</option>
                  <option value="TieuDoan">Cấp Tiểu đoàn</option>
                </select>
                <select
                  value={nhomLoiFilter}
                  onChange={(e) => setNhomLoiFilter(e.target.value)}
                  className="glass-input min-h-[36px] w-auto py-1 text-xs"
                >
                  <option value="">Tất cả nhóm lỗi</option>
                  <option value="ViPham">Kỷ luật &amp; Vi phạm</option>
                  <option value="NoiVuCaNhan">Nội vụ cá nhân</option>
                  <option value="NoiVuTapThe">Nội vụ tập thể</option>
                </select>
                <div className="relative w-52">
                  <Search
                    aria-hidden="true"
                    className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                  />
                  <input
                    type="text"
                    value={searchInput}
                    onChange={(e) => setSearchInput(e.target.value)}
                    placeholder="Tìm học viên, lỗi trên SQL..."
                    className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
                  />
                </div>
              </div>
            </div>

            <div className="mt-4 max-h-[460px] space-y-2 overflow-y-auto pr-1">
              {violations.map((vp, idx) => (
                <div
                  key={idx}
                  className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-4 py-2.5 text-xs"
                >
                  <div>
                    <button
                      type="button"
                      onClick={() => setSelectedHv(vp.MaHV)}
                      className="cursor-pointer font-semibold text-[var(--accent)] hover:underline"
                    >
                      {vp.HoTen}
                    </button>
                    <span className="ml-1.5 text-[var(--text-muted)] tabular-nums">
                      • {vp.MaHV}
                    </span>
                    <div className="mt-0.5 text-[var(--text-muted)]">
                      {vp.TenDaiDoi} • {vp.TenLCN} • {vp.TenLoi} ({vp.TenCapCham}) •{" "}
                      {vp.TenTuan} • {formatTimeVi(vp.ThoiGianViPham)}
                    </div>
                  </div>
                  <span className="font-bold text-[#A82020] tabular-nums">
                    -{vp.DiemTruGoc}đ (gốc)
                  </span>
                </div>
              ))}
            </div>
          </section>
        )}
      </div>

      <StudentDetailDrawer
        maHv={selectedHv}
        maTuan={drawerWeekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}

/** Mục 3 Trợ lý TĐ: Cảnh báo 04 mức & Nhãn Xanh/Đỏ toàn Tiểu đoàn */
export function BattalionWarningsAndEvalPage() {
  const [subTab, setSubTab] = useState("warnings");
  return (
    <div className="space-y-4">
      <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4">
        <h2 className="text-base font-bold text-[var(--text-primary)]">
          Cảnh báo &amp; Đánh giá tranh thủ toàn Tiểu đoàn
        </h2>
        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setSubTab("warnings")}
            className={subTab === "warnings" ? "btn-primary text-xs" : "btn-glass text-xs"}
          >
            Bảng cảnh báo 04 mức
          </button>
          <button
            type="button"
            onClick={() => setSubTab("leave")}
            className={subTab === "leave" ? "btn-primary text-xs" : "btn-glass text-xs"}
          >
            Đánh giá Nhãn Xanh/Đỏ
          </button>
        </div>
      </section>

      {subTab === "warnings" ? (
        <WarningsListView title="Cảnh báo 04 mức toàn Tiểu đoàn" />
      ) : (
        <LeaveEvaluationView title="Đánh giá Nhãn Xanh/Đỏ toàn Tiểu đoàn" />
      )}
    </div>
  );
}

/** Mục 2 Thủ trưởng TĐ: 04 tab con Thống kê & Quản lý lỗi cấp TĐ (KHÔNG có form thêm lỗi mới) */
export function ChiefStatsAndErrorsPage({ user, toast }) {
  const { weeks, currentWeekId } = useAuth();
  const [subTab, setSubTab] = useState("overview");
  const [lookupWeekId, setLookupWeekId] = useState(currentWeekId);
  const [lookupUnitFilters, setLookupUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [students, setStudents] = useState([]);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [selectedHv, setSelectedHv] = useState(null);

  const lookupDsDaiDoi = lookupUnitFilters.daiDoiIds.join(",");
  const lookupDsLcn = lookupUnitFilters.lcnIds.join(",");
  const lookupDsPhong = lookupUnitFilters.phongIds.join(",");

  useEffect(() => {
    if (!lookupWeekId && currentWeekId) {
      setLookupWeekId(currentWeekId);
    }
  }, [lookupWeekId, currentWeekId]);

  useEffect(() => {
    if (subTab !== "deep-lookup") return;
    const controller = new AbortController();
    api
      .getStudents(
        {
          ds_ma_dai_doi: lookupDsDaiDoi || null,
          ds_ma_lcn: lookupDsLcn || null,
          ds_ma_phong: lookupDsPhong || null,
          tu_khoa: tuKhoa || null,
        },
        controller.signal
      )
      .then((list) => setStudents(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setStudents([]);
      });
    return () => controller.abort();
  }, [subTab, lookupDsDaiDoi, lookupDsLcn, lookupDsPhong, tuKhoa]);

  const tabs = [
    { id: "overview", label: "Tổng quan thi đua" },
    { id: "manage-td", label: "Quản lý lỗi Cấp Tiểu đoàn" },
    { id: "deep-lookup", label: "Tra cứu sâu học viên" },
    { id: "warnings-eval", label: "Cảnh báo & Nhãn Xanh/Đỏ" },
  ];

  return (
    <>
      <div className="space-y-4">
        <section className="lg-content-card flex flex-wrap items-center justify-between gap-3 p-4">
          <h2 className="text-base font-bold text-[var(--text-primary)]">
            Thống kê &amp; Quản lý lỗi cấp Tiểu đoàn
          </h2>
          <div className="flex flex-wrap gap-1.5">
            {tabs.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => setSubTab(t.id)}
                className={subTab === t.id ? "btn-primary text-xs" : "btn-glass text-xs"}
              >
                {t.label}
              </button>
            ))}
          </div>
        </section>

        {subTab === "overview" && (
          <div className="space-y-5">
            <CompanyRankingView canSync toast={toast} />
            <ClassRankingView title="Xếp hạng nội bộ các Lớp (tham khảo)" />
          </div>
        )}

        {subTab === "manage-td" && (
          <ViolationRecorderPanel
            user={user}
            toast={toast}
            capCham="TieuDoan"
            allowCreate={false}
            onlyMyTodayLog={false}
          />
        )}

        {subTab === "deep-lookup" && (
          <section className="lg-content-card p-5">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <h3 className="text-base font-bold text-[var(--text-primary)]">
                  Tra cứu sâu từng học viên (đủ lỗi 2 cấp &amp; án phạt)
                </h3>
                <p className="text-xs text-[var(--text-muted)]">
                  Thủ trưởng xem đầy đủ lỗi cả cấp Tiểu đoàn và cấp Đại đội (lỗi cấp Đại đội chỉ xem).
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <SingleWeekSelect
                  weeks={weeks}
                  value={lookupWeekId}
                  onChange={setLookupWeekId}
                />
                <CascadingUnitFilters
                  daiDoiIds={lookupUnitFilters.daiDoiIds}
                  lcnIds={lookupUnitFilters.lcnIds}
                  phongIds={lookupUnitFilters.phongIds}
                  onChangeFilters={setLookupUnitFilters}
                  hasExtraFilters={
                    Boolean(searchInput) ||
                    (currentWeekId ? lookupWeekId !== currentWeekId : false)
                  }
                  onResetAll={() => {
                    setLookupUnitFilters({
                      daiDoiIds: [],
                      lcnIds: [],
                      phongIds: [],
                    });
                    setSearchInput("");
                    if (currentWeekId) setLookupWeekId(currentWeekId);
                  }}
                />
                <div className="relative w-full sm:w-64">
                  <Search
                    aria-hidden="true"
                    className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                  />
                  <input
                    type="text"
                    value={searchInput}
                    onChange={(e) => setSearchInput(e.target.value)}
                    placeholder="Tìm tên, MaHV, lớp trên SQL..."
                    className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
                  />
                </div>
              </div>
            </div>

            <div className="mt-4 max-h-[440px] space-y-2 overflow-y-auto pr-1">
              {students.map((hv) => (
                <button
                  key={hv.MaHV}
                  type="button"
                  onClick={() => setSelectedHv(hv.MaHV)}
                  className="flex w-full flex-wrap items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-4 py-2.5 text-left transition hover:border-[var(--accent-ring)] hover:bg-[#FAFDFB]"
                >
                  <div>
                    <span className="text-sm font-semibold text-[var(--text-primary)]">
                      {hv.HoTen}
                    </span>
                    <span className="ml-1.5 text-xs text-[var(--text-muted)] tabular-nums">
                      • {hv.MaHV}
                    </span>
                    <div className="text-xs text-[var(--text-muted)]">
                      {hv.TenDaiDoi} • {hv.TenLCN} • {hv.TenPhong}
                    </div>
                  </div>
                  <span className="btn-glass min-h-[30px] px-3 text-xs">
                    Xem chi tiết 2 cấp
                  </span>
                </button>
              ))}
            </div>
          </section>
        )}

        {subTab === "warnings-eval" && <BattalionWarningsAndEvalPage />}
      </div>

      <StudentDetailDrawer
        maHv={selectedHv}
        maTuan={lookupWeekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}

/** Mục 3 Thủ trưởng TĐ: Cấu hình lịch tuần & lệnh cấm (chọn 1 tuần, khóa cứng tuần đã qua) */
export function ChiefLeaveBanConfigPage({ refreshWeeks, toast }) {
  const { weeks, currentWeekId } = useAuth();
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const [configWeekId, setConfigWeekId] = useState(currentWeekId);

  const [companies, setCompanies] = useState([]);
  const [companySearch, setCompanySearch] = useState("");
  const [trangThaiCamFilter, setTrangThaiCamFilter] = useState(null);
  const [loadingCompanies, setLoadingCompanies] = useState(false);

  const [selectedCompanies, setSelectedCompanies] = useState([]);
  const companyCacheRef = useRef(new Map());
  const [companyBanReason, setCompanyBanReason] = useState("");
  const [confirmState, setConfirmState] = useState(null);
  const [busy, setBusy] = useState(false);

  // Lịch sử lệnh cấm các Đại đội (chỉ hiện [Tuần ▾], [Đại đội ▾] & Tìm kiếm SQL)
  const [history, setHistory] = useState([]);
  const [historyUnit, setHistoryUnit] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [historyWeekIds, setHistoryWeekIds] = useState(() =>
    currentWeekId ? [currentWeekId] : []
  );
  const historyWeekInitRef = useRef(Boolean(currentWeekId));
  const [historySearchInput, setHistorySearchInput] = useState("");
  const historySearch = useDebouncedValue(historySearchInput, 280);

  useEffect(() => {
    if (!historyWeekInitRef.current && currentWeekId) {
      historyWeekInitRef.current = true;
      setHistoryWeekIds([currentWeekId]);
    }
  }, [currentWeekId]);

  // Khối cấp Tiểu đoàn + Tạo tuần mới
  const [weekNote, setWeekNote] = useState("");
  const [createWeekOpen, setCreateWeekOpen] = useState(false);
  const [newTenTuan, setNewTenTuan] = useState("");
  const [newTuNgay, setNewTuNgay] = useState("");
  const [newDenNgay, setNewDenNgay] = useState("");
  const [newLoaiTuan, setNewLoaiTuan] = useState("BinhThuong");
  const [newGhiChu, setNewGhiChu] = useState("");

  useEffect(() => {
    if (!configWeekId && currentWeekId) {
      setConfigWeekId(currentWeekId);
    }
  }, [configWeekId, currentWeekId]);

  const selectedWeek = weeks.find((w) => w.MaTuan === configWeekId) || null;
  const selectedWeekMaTuan = selectedWeek?.MaTuan || null;
  const selectedWeekGhiChu = selectedWeek?.GhiChu || "";

  useEffect(() => {
    setWeekNote(selectedWeekGhiChu);
    setSelectedCompanies([]);
  }, [selectedWeekMaTuan, selectedWeekGhiChu]);

  const loadCompanies = useCallback(
    async (signal) => {
      if (!configWeekId) return;
      setLoadingCompanies(true);
      try {
        const list = await api.getCompanies(
          {
            ma_tuan: configWeekId,
            trang_thai_cam: trangThaiCamFilter,
            tu_khoa: companySearch || null,
          },
          signal
        );
        const rows = list || [];
        rows.forEach((c) => companyCacheRef.current.set(c.MaDaiDoi, c));
        setCompanies(rows);
      } catch (err) {
        if (err.name !== "AbortError") setCompanies([]);
      } finally {
        if (!signal?.aborted) setLoadingCompanies(false);
      }
    },
    [configWeekId, trangThaiCamFilter, companySearch]
  );

  const historyDsDaiDoiKey = historyUnit.daiDoiIds.join(",");
  const historyDsTuanKey = historyWeekIds.join(",");

  const loadHistory = useCallback(
    async (signal) => {
      if (!historyWeekInitRef.current && !currentWeekId) return;
      try {
        const list = await api.getCompanyBanHistory(
          {
            ds_ma_dai_doi: historyDsDaiDoiKey || null,
            ds_ma_tuan: historyDsTuanKey || null,
            tu_khoa: historySearch || null,
          },
          signal
        );
        setHistory(list || []);
      } catch (err) {
        if (err.name !== "AbortError") setHistory([]);
      }
    },
    [currentWeekId, historyDsDaiDoiKey, historyDsTuanKey, historySearch]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadCompanies(controller.signal);
    return () => controller.abort();
  }, [loadCompanies]);

  useEffect(() => {
    const controller = new AbortController();
    loadHistory(controller.signal);
    return () => controller.abort();
  }, [loadHistory]);

  const handleToggleBattalionBan = async () => {
    if (!selectedWeek) return;
    setBusy(true);
    const nextType =
      selectedWeek.LoaiTuan === "CamTranhThu" ? "BinhThuong" : "CamTranhThu";
    try {
      const res = await api.updateWeek(selectedWeek.MaTuan, {
        ten_tuan: selectedWeek.TenTuan,
        tu_ngay_gio: selectedWeek.TuNgayGio,
        den_ngay_gio: selectedWeek.DenNgayGio,
        loai_tuan: nextType,
        ghi_chu: weekNote.trim() || null,
      });
      toastRef.current?.success(res.ThongBao || "Đã cập nhật trạng thái tuần.");
      await refreshWeeks();
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const handleCreateWeek = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      const res = await api.createWeek({
        ten_tuan: newTenTuan.trim(),
        tu_ngay_gio: `${newTuNgay}T00:00:00`,
        den_ngay_gio: `${newDenNgay}T23:59:59`,
        loai_tuan: newLoaiTuan,
        ghi_chu: newGhiChu.trim() || null,
      });
      toastRef.current?.success(res.ThongBao || "Đã tạo tuần công tác mới.");
      setCreateWeekOpen(false);
      setNewTenTuan("");
      setNewTuNgay("");
      setNewDenNgay("");
      setNewGhiChu("");
      await refreshWeeks();
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const selectedTargets = selectedCompanies.reduce((acc, id) => {
    const c = companyCacheRef.current.get(id);
    if (c) {
      acc.push({
        id: c.MaDaiDoi,
        title: c.TenDaiDoi,
        subtitle: c.DangBiCamRieng
          ? `Đang cấm (${c.TenCapBanHanhCam})`
          : "Chưa cấm riêng",
      });
    }
    return acc;
  }, []);

  const runBatchCompanyBan = async () => {
    if (!confirmState) return;
    setBusy(true);
    try {
      const res = await api.batchManageCompanyBans({
        dai_doi_ids: selectedCompanies,
        ma_tuan: configWeekId,
        hanh_dong: confirmState.action,
        ly_do: confirmState.action === "Bat" ? companyBanReason.trim() : null,
      });
      toastRef.current?.success(res.message);
      setConfirmState(null);
      setSelectedCompanies([]);
      if (confirmState.action === "Bat") setCompanyBanReason("");
      await Promise.all([loadCompanies(), loadHistory()]);
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const isBattalionBanned = selectedWeek?.LoaiTuan === "CamTranhThu";
  const isPastWeek = Boolean(
    selectedWeek?.DaQua || companies[0]?.TuanDaQua
  );

  return (
    <div className="space-y-5">
      <section className="lg-content-card p-6">
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <h2 className="text-lg font-bold text-[var(--text-primary)]">
              Lệnh cấm toàn Tiểu đoàn &amp; Lịch tuần công tác
            </h2>
            <p className="mt-0.5 text-xs text-[var(--text-muted)]">
              Tuần đang chọn: <strong>{selectedWeek?.TenTuan || ""}</strong>
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <SingleWeekSelect
              weeks={weeks}
              value={configWeekId}
              onChange={setConfigWeekId}
            />
            {isPastWeek && (
              <span className="status-badge status-badge--yellow">
                <Lock className="h-3 w-3" />
                Tuần đã kết thúc — chỉ xem
              </span>
            )}
            {selectedWeek && (
              <StatusBadge
                variant={isBattalionBanned ? "red" : "green"}
                label={selectedWeek.TenLoaiTuan}
              />
            )}
            <button
              type="button"
              onClick={() => setCreateWeekOpen(true)}
              className="btn-glass text-xs"
            >
              <CalendarPlus className="h-3.5 w-3.5" />
              <span>Tạo tuần công tác mới</span>
            </button>
          </div>
        </div>

        <div className="mt-4 flex flex-wrap items-end gap-3">
          <div className="min-w-[240px] flex-1">
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Ghi chú lịch tuần / lý do cấm toàn Tiểu đoàn
            </label>
            <input
              type="text"
              maxLength={200}
              disabled={isPastWeek}
              value={weekNote}
              onChange={(e) => setWeekNote(e.target.value)}
              placeholder="Ví dụ: Tuần diễn tập / trực sẵn sàng chiến đấu..."
              className="glass-input"
            />
          </div>
          <button
            type="button"
            disabled={busy || !selectedWeek || isPastWeek}
            onClick={handleToggleBattalionBan}
            className={isBattalionBanned ? "btn-primary" : "btn-danger"}
          >
            {isPastWeek ? (
              <>
                <Lock className="h-4 w-4" />
                <span>Tuần đã kết thúc — chỉ xem</span>
              </>
            ) : isBattalionBanned ? (
              <>
                <CheckCircle2 className="h-4 w-4" />
                <span>Chuyển về Tuần bình thường</span>
              </>
            ) : (
              <>
                <Ban className="h-4 w-4" />
                <span>Bật Cấm toàn Tiểu đoàn</span>
              </>
            )}
          </button>
        </div>
      </section>

      <MultiSelectList
        title="Cấm / Gỡ lệnh tranh thủ theo nhóm Đại đội"
        subtitle={
          isPastWeek
            ? "Tuần đã kết thúc — chỉ xem trạng thái lịch sử."
            : "Tìm kiếm & lọc trạng thái cấm trên SQL Server; lựa chọn cũ được giữ nguyên."
        }
        items={companies}
        selectedIds={selectedCompanies}
        onChangeSelection={setSelectedCompanies}
        getKey={(dd) => dd.MaDaiDoi}
        isDisabled={(dd) => Boolean(dd.TuanDaQua || selectedWeek?.DaQua)}
        getDisabledReason={() => "Tuần đã kết thúc — chỉ xem"}
        searchValue={companySearch}
        onSearchChange={setCompanySearch}
        loading={loadingCompanies}
        filterControls={
          <div className="flex flex-wrap items-center gap-2">
            <SingleWeekSelect
              weeks={weeks}
              value={configWeekId}
              onChange={setConfigWeekId}
            />
            <select
              value={
                trangThaiCamFilter === null
                  ? ""
                  : trangThaiCamFilter
                    ? "true"
                    : "false"
              }
              onChange={(e) => {
                const v = e.target.value;
                setTrangThaiCamFilter(v === "" ? null : v === "true");
              }}
              className="glass-input min-h-[36px] w-auto py-1 text-xs"
            >
              <option value="">Tất cả trạng thái</option>
              <option value="true">Đang bị cấm riêng</option>
              <option value="false">Chưa cấm riêng</option>
            </select>
          </div>
        }
        headerActions={
          <div className="flex flex-wrap items-center gap-2">
            <input
              type="text"
              disabled={isPastWeek}
              value={companyBanReason}
              onChange={(e) => setCompanyBanReason(e.target.value)}
              placeholder="Nhập lý do cấm chung..."
              className="glass-input min-h-[36px] w-56 py-1 text-xs"
            />
            <button
              type="button"
              disabled={
                busy ||
                isPastWeek ||
                selectedCompanies.length === 0 ||
                !companyBanReason.trim()
              }
              onClick={() => setConfirmState({ action: "Bat" })}
              className="btn-danger text-xs"
            >
              Bật cấm ({selectedCompanies.length})
            </button>
            <button
              type="button"
              disabled={busy || isPastWeek || selectedCompanies.length === 0}
              onClick={() => setConfirmState({ action: "Go" })}
              className="btn-glass text-xs"
            >
              Gỡ cấm ({selectedCompanies.length})
            </button>
          </div>
        }
        renderItem={(dd) => (
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <div className="text-sm font-semibold text-[var(--text-primary)]">
                {dd.TenDaiDoi}
              </div>
              <div className="text-xs text-[var(--text-muted)]">
                Quân số: {dd.SoCoMat}/{dd.TongQuanSo} Có mặt
                {dd.DangBiCamRieng && dd.LyDoCamRieng
                  ? ` • ${dd.LyDoCamRieng} (${dd.TenCapBanHanhCam})`
                  : ""}
              </div>
            </div>
            <StatusBadge
              variant={dd.DangBiCamRieng ? "red" : "green"}
              label={dd.DangBiCamRieng ? "Đang bị cấm riêng" : "Bình thường"}
            />
          </div>
        )}
      />

      <section className="lg-content-card p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <ShieldCheck className="h-4.5 w-4.5 text-[var(--accent)]" />
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              Lịch sử lệnh cấm tranh thủ các Đại đội ({history.length})
            </h3>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <MultiWeekFilter
              selectedWeekIds={historyWeekIds}
              currentWeekId={currentWeekId}
              onChange={setHistoryWeekIds}
            />
            <CascadingUnitFilters
              daiDoiIds={historyUnit.daiDoiIds}
              lcnIds={historyUnit.lcnIds}
              phongIds={historyUnit.phongIds}
              onChangeFilters={setHistoryUnit}
              showCompany={true}
              showClass={false}
              showRoom={false}
              hasExtraFilters={Boolean(historySearchInput)}
              onResetAll={() => {
                setHistoryUnit({ daiDoiIds: [], lcnIds: [], phongIds: [] });
                setHistorySearchInput("");
                if (currentWeekId) setHistoryWeekIds([currentWeekId]);
              }}
            />
            <div className="relative w-56">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={historySearchInput}
                onChange={(e) => setHistorySearchInput(e.target.value)}
                placeholder="Tìm lý do, Đại đội trên SQL..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>
          </div>
        </div>

        <div className="mt-3 overflow-x-auto">
          {history.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-6 text-center text-xs text-[var(--text-muted)]">
              Chưa có lịch sử lệnh cấm nào phù hợp bộ lọc.
            </div>
          ) : (
            <table className="w-full min-w-[720px] text-left text-xs">
              <thead>
                <tr className="border-b border-black/10 text-[var(--text-muted)]">
                  <th className="py-2 pr-3">Đại đội</th>
                  <th className="py-2 pr-3">Tuần</th>
                  <th className="py-2 pr-3">Cấp ban hành</th>
                  <th className="py-2 pr-3">Người ban hành</th>
                  <th className="py-2 pr-3">Lý do</th>
                  <th className="py-2 text-right">Cập nhật</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-black/[0.06]">
                {history.map((h) => (
                  <tr key={h.MaCamDD}>
                    <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                      {h.TenDaiDoi}
                    </td>
                    <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                      {h.TenTuan}
                      {h.TuanDaQua && (
                        <span className="ml-1.5 rounded-full bg-black/[0.07] px-1.5 py-0.5 text-[10px] font-medium text-[var(--text-muted)]">
                          Đã qua
                        </span>
                      )}
                    </td>
                    <td className="py-2.5 pr-3">
                      <StatusBadge
                        variant={h.CapBanHanh === "TieuDoan" ? "red" : "amber"}
                        label={h.TenCapBanHanh}
                      />
                    </td>
                    <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                      {h.TenNguoiCam}
                    </td>
                    <td className="py-2.5 pr-3 text-[var(--text-primary)]">
                      {h.LyDo}
                    </td>
                    <td className="py-2.5 text-right text-[var(--text-muted)] tabular-nums">
                      {formatTimeVi(h.NgayCapNhat)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </section>

      <ConfirmModal
        open={Boolean(confirmState)}
        onClose={() => !busy && setConfirmState(null)}
        onConfirm={runBatchCompanyBan}
        loading={busy}
        tone={confirmState?.action === "Bat" ? "danger" : "primary"}
        title={
          confirmState?.action === "Bat"
            ? "Xác nhận bật lệnh cấm tranh thủ nhiều Đại đội"
            : "Xác nhận gỡ lệnh cấm tranh thủ nhiều Đại đội"
        }
        description={
          confirmState?.action === "Bat"
            ? `Lý do áp dụng chung: ${companyBanReason}`
            : "Các Đại đội đã chọn sẽ được gỡ lệnh cấm riêng trong tuần này."
        }
        targets={selectedTargets}
      />

      <GlassModal
        open={createWeekOpen}
        onClose={() => !busy && setCreateWeekOpen(false)}
        title="Tạo tuần công tác mới"
        subtitle="Khoảng thời gian mới không được chồng lấn và ngày kết thúc không thuộc quá khứ."
      >
        <form onSubmit={handleCreateWeek} className="space-y-3.5">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Tên tuần công tác
            </label>
            <input
              type="text"
              required
              maxLength={40}
              value={newTenTuan}
              onChange={(e) => setNewTenTuan(e.target.value)}
              placeholder="Ví dụ: Tuần 9 (14/12 - 20/12)"
              className="glass-input"
            />
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Từ ngày (Thứ 2)
              </label>
              <input
                type="date"
                required
                value={newTuNgay}
                onChange={(e) => setNewTuNgay(e.target.value)}
                className="glass-input tabular-nums"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Đến ngày (Chủ Nhật)
              </label>
              <input
                type="date"
                required
                value={newDenNgay}
                onChange={(e) => setNewDenNgay(e.target.value)}
                className="glass-input tabular-nums"
              />
            </div>
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Loại tuần
            </label>
            <select
              value={newLoaiTuan}
              onChange={(e) => setNewLoaiTuan(e.target.value)}
              className="glass-input"
            >
              <option value="BinhThuong">Bình thường</option>
              <option value="CamTranhThu">Cấm tranh thủ toàn Tiểu đoàn</option>
            </select>
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Ghi chú (tùy chọn)
            </label>
            <input
              type="text"
              maxLength={200}
              value={newGhiChu}
              onChange={(e) => setNewGhiChu(e.target.value)}
              className="glass-input"
            />
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              className="btn-glass"
              onClick={() => setCreateWeekOpen(false)}
              disabled={busy}
            >
              Hủy
            </button>
            <button type="submit" className="btn-primary" disabled={busy}>
              {busy ? "Đang tạo..." : "Tạo tuần mới"}
            </button>
          </div>
        </form>
      </GlassModal>
    </div>
  );
}

/** Mục 4 Thủ trưởng TĐ: Ban hành danh mục lỗi (100% lọc nhóm, lỗi lớn, từ khóa tại SQL) */
export function ChiefErrorCatalogPage({ toast }) {
  const toastRef = useRef(toast);
  toastRef.current = toast;
  const [items, setItems] = useState([]);
  const [groupFilter, setGroupFilter] = useState("ALL");
  const [laLoiLonFilter, setLaLoiLonFilter] = useState(null);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);

  const [tenLoi, setTenLoi] = useState("");
  const [nhomLoi, setNhomLoi] = useState("ViPham");
  const [diemTru, setDiemTru] = useState("1.0");
  const [laLoiLon, setLaLoiLon] = useState(false);
  const [creating, setCreating] = useState(false);

  const [editing, setEditing] = useState(null);
  const [editTen, setEditTen] = useState("");
  const [editNhom, setEditNhom] = useState("ViPham");
  const [editDiem, setEditDiem] = useState("1.0");
  const [editLon, setEditLon] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(null);
  const [busy, setBusy] = useState(false);

  const loadCatalog = useCallback(
    async (signal) => {
      try {
        const list = await api.getErrorCatalog(
          {
            nhom_loi: groupFilter === "ALL" ? null : groupFilter,
            bao_gom_nvcn00: true,
            la_loi_lon: laLoiLonFilter,
            tu_khoa: tuKhoa || null,
          },
          signal
        );
        setItems(list || []);
      } catch (err) {
        if (err.name !== "AbortError") toastRef.current?.error(err.message);
      }
    },
    [groupFilter, laLoiLonFilter, tuKhoa]
  );

  useEffect(() => {
    const controller = new AbortController();
    loadCatalog(controller.signal);
    return () => controller.abort();
  }, [loadCatalog]);

  const handleCreate = async (e) => {
    e.preventDefault();
    setCreating(true);
    try {
      const res = await api.createErrorCatalogItem({
        ten_loi: tenLoi.trim(),
        nhom_loi: nhomLoi,
        diem_tru: Number(diemTru),
        la_loi_lon: laLoiLon,
      });
      toastRef.current?.success(res.ThongBao || "Đã ban hành lỗi mới.");
      setTenLoi("");
      setDiemTru("1.0");
      setLaLoiLon(false);
      await loadCatalog();
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setCreating(false);
    }
  };

  const handleSaveEdit = async (e) => {
    e.preventDefault();
    if (!editing) return;
    setBusy(true);
    try {
      const res = await api.updateErrorCatalogItem(editing.MaLoi, {
        ten_loi: editTen.trim(),
        nhom_loi: editNhom,
        diem_tru: Number(editDiem),
        la_loi_lon: editLon,
      });
      toastRef.current?.success(res.ThongBao || "Đã cập nhật danh mục lỗi.");
      setEditing(null);
      await loadCatalog();
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  const handleDelete = async () => {
    if (!confirmDelete) return;
    setBusy(true);
    try {
      const res = await api.deleteErrorCatalogItem(confirmDelete.MaLoi);
      toastRef.current?.success(res.ThongBao || "Đã xóa lỗi khỏi danh mục.");
      setConfirmDelete(null);
      await loadCatalog();
    } catch (err) {
      toastRef.current?.error(err.message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-5">
      <section className="lg-content-card p-6">
        <div className="flex items-center gap-2">
          <BookOpenCheck className="h-4.5 w-4.5 text-[var(--accent)]" />
          <h2 className="text-lg font-bold text-[var(--text-primary)]">
            Ban hành lỗi mới vào Danh mục chuẩn
          </h2>
        </div>
        <p className="mt-0.5 text-xs text-[var(--text-muted)]">
          Hệ thống tự động sinh mã quy chuẩn và phân cấp lỗi theo nhóm lỗi được chọn.
        </p>

        <form onSubmit={handleCreate} className="mt-4 grid gap-3 sm:grid-cols-12">
          <div className="sm:col-span-5">
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Tên lỗi vi phạm
            </label>
            <input
              type="text"
              required
              maxLength={100}
              value={tenLoi}
              onChange={(e) => setTenLoi(e.target.value)}
              placeholder="Nhập tên lỗi mới..."
              className="glass-input"
            />
          </div>

          <div className="sm:col-span-3">
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Nhóm lỗi
            </label>
            <select
              value={nhomLoi}
              onChange={(e) => setNhomLoi(e.target.value)}
              className="glass-input"
            >
              <option value="ViPham">Kỷ luật</option>
              <option value="NoiVuCaNhan">Nội vụ cá nhân</option>
              <option value="NoiVuTapThe">Nội vụ phòng</option>
            </select>
          </div>

          <div className="sm:col-span-2">
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Điểm trừ
            </label>
            <input
              type="number"
              step="0.5"
              min="0.5"
              required
              value={diemTru}
              onChange={(e) => setDiemTru(e.target.value)}
              className="glass-input tabular-nums"
            />
          </div>

          <div className="flex items-end sm:col-span-2">
            <label className="flex min-h-[42px] w-full cursor-pointer items-center justify-center gap-2 rounded-[14px] border border-black/10 bg-white px-3 text-xs font-semibold text-[var(--text-primary)]">
              <input
                type="checkbox"
                checked={laLoiLon}
                onChange={(e) => setLaLoiLon(e.target.checked)}
                className="h-4 w-4 accent-[var(--accent)]"
              />
              <span>Lỗi lớn</span>
            </label>
          </div>

          <div className="sm:col-span-12">
            <button type="submit" disabled={creating} className="btn-primary text-xs">
              <Plus className="h-4 w-4" />
              <span>{creating ? "Đang ban hành..." : "Ban hành lỗi mới"}</span>
            </button>
          </div>
        </form>
      </section>

      <section className="lg-content-card p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <h3 className="text-base font-bold text-[var(--text-primary)]">
            Danh mục lỗi chuẩn ({items.length})
          </h3>
          <div className="flex flex-wrap items-center gap-1.5">
            <div className="relative w-56">
              <Search
                aria-hidden="true"
                className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
              />
              <input
                type="text"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
                placeholder="Tìm tên lỗi trên SQL..."
                className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
              />
            </div>

            <button
              type="button"
              onClick={() =>
                setLaLoiLonFilter((prev) => (prev === true ? null : true))
              }
              className={laLoiLonFilter === true ? "btn-danger text-xs" : "btn-glass text-xs"}
            >
              Chỉ lỗi lớn
            </button>

            {[
              { id: "ALL", label: "Tất cả" },
              { id: "ViPham", label: "Kỷ luật" },
              { id: "NoiVuCaNhan", label: "Nội vụ cá nhân" },
              { id: "NoiVuTapThe", label: "Nội vụ phòng" },
            ].map((g) => (
              <button
                key={g.id}
                type="button"
                onClick={() => setGroupFilter(g.id)}
                className={groupFilter === g.id ? "btn-primary text-xs" : "btn-glass text-xs"}
              >
                {g.label}
              </button>
            ))}
          </div>
        </div>

        <div className="mt-4 overflow-x-auto">
          <table className="w-full min-w-[660px] text-left text-xs">
            <thead>
              <tr className="border-b border-black/10 text-[var(--text-muted)]">
                <th className="py-2.5 pr-3">STT</th>
                <th className="py-2.5 pr-3">Tên lỗi</th>
                <th className="py-2.5 pr-3">Nhóm lỗi</th>
                <th className="py-2.5 pr-3 text-right">Điểm trừ mặc định</th>
                <th className="py-2.5 pr-3">Mức độ</th>
                <th className="py-2.5 pr-3 text-right">Số lần phát sinh</th>
                <th className="py-2.5 text-right">Thao tác</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-black/[0.06]">
              {items.map((item, idx) => (
                <tr key={item.MaLoi} className="hover:bg-black/[0.015]">
                  <td className="py-2.5 pr-3 text-[var(--text-muted)] tabular-nums">
                    {idx + 1}
                  </td>
                  <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                    {item.TenLoi}
                  </td>
                  <td className="py-2.5 pr-3 text-[var(--text-secondary)]">
                    {item.TenNhomLoi}
                  </td>
                  <td className="py-2.5 pr-3 text-right font-bold text-[#A82020] tabular-nums">
                    -{item.DiemTru}đ
                  </td>
                  <td className="py-2.5 pr-3">
                    {item.LaLoiLon ? (
                      <StatusBadge variant="red" label="Lỗi lớn (cấm ngay)" />
                    ) : (
                      <StatusBadge variant="green" label="Thông thường" />
                    )}
                  </td>
                  <td className="py-2.5 pr-3 text-right text-[var(--text-secondary)] tabular-nums">
                    {item.SoLanSuDung}
                  </td>
                  <td className="py-2.5 text-right">
                    <div className="inline-flex items-center gap-1.5">
                      <button
                        type="button"
                        onClick={() => {
                          setEditing(item);
                          setEditTen(item.TenLoi);
                          setEditNhom(item.NhomLoi);
                          setEditDiem(String(item.DiemTru));
                          setEditLon(Boolean(item.LaLoiLon));
                        }}
                        className="btn-glass min-h-[30px] px-2.5 text-[11px]"
                      >
                        <Edit3 className="h-3 w-3" />
                        <span>Sửa</span>
                      </button>
                      <button
                        type="button"
                        disabled={!item.CoTheXoa}
                        onClick={() => setConfirmDelete(item)}
                        title={
                          item.CoTheXoa
                            ? "Xóa lỗi khỏi danh mục"
                            : "Không thể xóa lỗi đã phát sinh vi phạm hoặc lỗi quy ước hệ thống"
                        }
                        className="btn-glass min-h-[30px] px-2.5 text-[11px] text-[#A82020]"
                      >
                        {!item.CoTheXoa ? (
                          <Lock className="h-3 w-3" />
                        ) : (
                          <Trash2 className="h-3 w-3" />
                        )}
                        <span>Xóa</span>
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      <GlassModal
        open={Boolean(editing)}
        onClose={() => !busy && setEditing(null)}
        title="Cập nhật danh mục lỗi"
        subtitle="Các vi phạm lịch sử trước đó vẫn giữ nguyên mức điểm trừ đã áp dụng."
      >
        <form onSubmit={handleSaveEdit} className="space-y-3.5">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
              Tên lỗi
            </label>
            <input
              type="text"
              required
              maxLength={100}
              value={editTen}
              onChange={(e) => setEditTen(e.target.value)}
              className="glass-input"
            />
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Nhóm lỗi
              </label>
              <select
                value={editNhom}
                onChange={(e) => setEditNhom(e.target.value)}
                className="glass-input"
              >
                <option value="ViPham">Kỷ luật</option>
                <option value="NoiVuCaNhan">Nội vụ cá nhân</option>
                <option value="NoiVuTapThe">Nội vụ phòng</option>
              </select>
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                Điểm trừ mặc định
              </label>
              <input
                type="number"
                step="0.5"
                min="0.5"
                required
                value={editDiem}
                onChange={(e) => setEditDiem(e.target.value)}
                className="glass-input tabular-nums"
              />
            </div>
          </div>
          <label className="flex cursor-pointer items-center gap-2 text-xs font-semibold text-[var(--text-primary)]">
            <input
              type="checkbox"
              checked={editLon}
              onChange={(e) => setEditLon(e.target.checked)}
              className="h-4 w-4 accent-[var(--accent)]"
            />
            <span>Đánh dấu là lỗi vi phạm lớn (tự động cấm tranh thủ tuần)</span>
          </label>
          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              className="btn-glass"
              onClick={() => setEditing(null)}
              disabled={busy}
            >
              Hủy
            </button>
            <button type="submit" className="btn-primary" disabled={busy}>
              {busy ? "Đang lưu..." : "Lưu thay đổi"}
            </button>
          </div>
        </form>
      </GlassModal>

      <ConfirmModal
        open={Boolean(confirmDelete)}
        onClose={() => !busy && setConfirmDelete(null)}
        onConfirm={handleDelete}
        loading={busy}
        tone="danger"
        title="Xác nhận xóa lỗi khỏi danh mục"
        targets={
          confirmDelete
            ? [
                {
                  id: confirmDelete.MaLoi,
                  title: confirmDelete.TenLoi,
                  subtitle: `${confirmDelete.TenNhomLoi} • -${confirmDelete.DiemTru}đ`,
                },
              ]
            : []
        }
      />
    </div>
  );
}
