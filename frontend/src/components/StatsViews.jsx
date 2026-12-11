import { useCallback, useEffect, useState } from "react";
import { RefreshCw, Search, Trophy } from "lucide-react";
import { api } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useDebouncedValue } from "../hooks/useDebouncedValue";
import CascadingUnitFilters from "./CascadingUnitFilters";
import StatusBadge from "./StatusBadge";
import StudentDetailDrawer from "./StudentDetailDrawer";
import { SingleWeekSelect } from "./WeekFilters";

export function warningVariant(muc) {
  if (muc === 4) return "red";
  if (muc === 3) return "amber";
  if (muc === 2) return "yellow";
  return "green";
}

export function CompanyRankingView({
  canSync = false,
  toast,
  title = "Bảng xếp hạng Đại đội (mặt bằng 1x)",
  asDuty = false,
}) {
  const { weeks, currentWeekId } = useAuth();
  const [selectedWeekId, setSelectedWeekId] = useState(currentWeekId);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [rows, setRows] = useState([]);
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [syncing, setSyncing] = useState(false);

  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");

  useEffect(() => {
    if (!selectedWeekId && currentWeekId) {
      setSelectedWeekId(currentWeekId);
    }
  }, [selectedWeekId, currentWeekId]);

  const load = useCallback(
    async (signal) => {
      if (!selectedWeekId) return;
      try {
        const list = await api.getCompanyRanking(
          {
            ma_tuan: selectedWeekId,
            ds_ma_dai_doi: dsMaDaiDoiKey || null,
            tu_khoa: tuKhoa || null,
          },
          signal
        );
        setRows(list || []);
      } catch (err) {
        if (err.name !== "AbortError") setRows([]);
      }
    },
    [selectedWeekId, dsMaDaiDoiKey, tuKhoa]
  );

  useEffect(() => {
    const controller = new AbortController();
    load(controller.signal);
    return () => controller.abort();
  }, [load]);

  const handleSync = async () => {
    if (!selectedWeekId) return;
    setSyncing(true);
    try {
      const res = await api.syncStats(selectedWeekId);
      toast?.success(res.message);
      await load();
    } catch (err) {
      toast?.error(err.message);
    } finally {
      setSyncing(false);
    }
  };

  return (
    <section className="lg-content-card p-5 sm:p-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[var(--accent-soft)] text-[var(--accent)]">
            <Trophy className="h-4.5 w-4.5" />
          </span>
          <div>
            <h3 className="text-base font-bold text-[var(--text-primary)]">
              {title}
            </h3>
            <p className="text-xs text-[var(--text-muted)]">
              Tính công bằng theo lỗi cấp Tiểu đoàn với hệ số chuẩn 1x cho mọi Đại đội.
            </p>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <SingleWeekSelect
            weeks={weeks}
            value={selectedWeekId}
            onChange={setSelectedWeekId}
          />
          <CascadingUnitFilters
            daiDoiIds={unitFilters.daiDoiIds}
            lcnIds={unitFilters.lcnIds}
            phongIds={unitFilters.phongIds}
            onChangeFilters={setUnitFilters}
            showClass={false}
            showRoom={false}
            asDuty={asDuty}
            hasExtraFilters={
              Boolean(searchInput) ||
              (currentWeekId ? selectedWeekId !== currentWeekId : false)
            }
            onResetAll={() => {
              setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
              setSearchInput("");
              if (currentWeekId) setSelectedWeekId(currentWeekId);
            }}
          />

          <div className="relative w-52">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Tìm tên Đại đội..."
              className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
            />
          </div>

          {canSync && (
            <button
              type="button"
              disabled={syncing || !selectedWeekId}
              onClick={handleSync}
              className="btn-glass text-xs"
            >
              <RefreshCw
                className={`h-3.5 w-3.5 ${syncing ? "animate-spin" : ""}`}
              />
              <span>
                {syncing ? "Đang đồng bộ..." : "Đồng bộ thống kê tuần"}
              </span>
            </button>
          )}
        </div>
      </div>

      <div className="mt-4 overflow-x-auto">
        {rows.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-sm text-[var(--text-muted)]">
            Chưa có dữ liệu xếp hạng Đại đội phù hợp.
          </div>
        ) : (
          <table className="w-full min-w-[700px] text-left text-xs">
            <thead>
              <tr className="border-b border-black/10 text-[var(--text-muted)]">
                <th className="py-2.5 pr-3">Hạng TĐ</th>
                <th className="py-2.5 pr-3">Đại đội</th>
                <th className="py-2.5 pr-3 text-right">Quân số</th>
                <th className="py-2.5 pr-3 text-right">Điểm tập thể</th>
                <th className="py-2.5 pr-3 text-right">Điểm cá nhân</th>
                <th className="py-2.5 pr-3 text-right">Tổng trừ (1x)</th>
                <th className="py-2.5 pr-3 text-right">Điểm TB</th>
                <th className="py-2.5 text-right">HV đủ ĐK tranh thủ</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-black/[0.06]">
              {rows.map((r, idx) => (
                <tr key={idx} className="hover:bg-black/[0.015]">
                  <td className="py-2.5 pr-3">
                    <span className="status-badge status-badge--green tabular-nums">
                      Hạng {r.XepHangToanTieuDoan}
                    </span>
                  </td>
                  <td className="py-2.5 pr-3 font-semibold text-[var(--text-primary)]">
                    {r.TenDaiDoi}
                  </td>
                  <td className="py-2.5 pr-3 text-right tabular-nums">
                    {r.QuanSoThoiDiem}
                  </td>
                  <td className="py-2.5 pr-3 text-right tabular-nums">
                    {r.TongDiemTruTapThe}
                  </td>
                  <td className="py-2.5 pr-3 text-right tabular-nums">
                    {r.TongDiemTruCaNhan}
                  </td>
                  <td className="py-2.5 pr-3 text-right font-semibold text-[#A82020] tabular-nums">
                    {r.TongDiemTru}
                  </td>
                  <td className="py-2.5 pr-3 text-right font-bold text-[var(--text-primary)] tabular-nums">
                    {r.DiemTrungBinh}
                  </td>
                  <td className="py-2.5 text-right font-semibold text-[#0B6B49] tabular-nums">
                    {r.SoHVDuDieuKien}/{r.QuanSoThoiDiem}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </section>
  );
}

export function WarningsListView({
  maDaiDoi = null,
  maLcn = null,
  asDuty = false,
  title = "Bảng cảnh báo kỷ luật 04 mức",
}) {
  const { weeks, currentWeekId } = useAuth();
  const [selectedWeekId, setSelectedWeekId] = useState(currentWeekId);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [rows, setRows] = useState([]);
  const [mucCanhBao, setMucCanhBao] = useState(null); // null | 4 | 3 | 2 | 1
  const [tuMucCanhBao, setTuMucCanhBao] = useState(null); // null | 3
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [loading, setLoading] = useState(false);
  const [selectedHv, setSelectedHv] = useState(null);

  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");
  const dsMaLcnKey = unitFilters.lcnIds.join(",");
  const dsMaPhongKey = unitFilters.phongIds.join(",");

  useEffect(() => {
    if (!selectedWeekId && currentWeekId) {
      setSelectedWeekId(currentWeekId);
    }
  }, [selectedWeekId, currentWeekId]);

  useEffect(() => {
    if (!selectedWeekId) return;
    const controller = new AbortController();
    setLoading(true);
    api
      .getWarnings(
        {
          ma_tuan: selectedWeekId,
          ma_dai_doi: maDaiDoi,
          ds_ma_dai_doi: dsMaDaiDoiKey || null,
          ma_lcn: maLcn,
          ds_ma_lcn: dsMaLcnKey || null,
          ds_ma_phong: dsMaPhongKey || null,
          muc_canh_bao: mucCanhBao,
          tu_muc_canh_bao: tuMucCanhBao,
          tu_khoa: tuKhoa || null,
          as_duty: asDuty ? 1 : undefined,
        },
        controller.signal
      )
      .then((data) => {
        setRows(Array.isArray(data) ? data : data?.items || []);
      })
      .catch((err) => {
        if (err.name !== "AbortError") setRows([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false);
      });

    return () => controller.abort();
  }, [
    selectedWeekId,
    maDaiDoi,
    dsMaDaiDoiKey,
    maLcn,
    dsMaLcnKey,
    dsMaPhongKey,
    mucCanhBao,
    tuMucCanhBao,
    tuKhoa,
    asDuty,
  ]);

  const activePreset =
    tuMucCanhBao === 3
      ? "HIGH_PLUS"
      : mucCanhBao === null
        ? "ALL"
        : String(mucCanhBao);

  const selectPreset = (preset) => {
    if (preset === "ALL") {
      setMucCanhBao(null);
      setTuMucCanhBao(null);
    } else if (preset === "HIGH_PLUS") {
      setMucCanhBao(null);
      setTuMucCanhBao(3);
    } else {
      setTuMucCanhBao(null);
      setMucCanhBao(Number(preset));
    }
  };

  return (
    <>
      <section className="lg-content-card p-5 sm:p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <div className="flex items-center gap-2">
              <h3 className="text-base font-bold text-[var(--text-primary)]">
                {title}
              </h3>
              <span className="rounded-full bg-[var(--accent-soft)] px-2.5 py-0.5 text-xs font-semibold text-[var(--accent)] tabular-nums">
                {rows.length} học viên
              </span>
            </div>
            <p className="text-xs text-[var(--text-muted)]">
              Lọc trực tiếp tại SQL Server; bấm vào tên học viên để xem chi tiết lỗi tuần &amp; án phạt.
            </p>
          </div>

          <div className="flex flex-wrap gap-1.5">
            {[
              { id: "ALL", label: "Tất cả", cls: "btn-glass" },
              {
                id: "HIGH_PLUS",
                label: "Đỏ + Cam (Từ mức 3)",
                cls: "status-badge status-badge--red",
              },
              {
                id: "4",
                label: "Mức 4 - Đỏ",
                cls: "status-badge status-badge--red",
              },
              {
                id: "3",
                label: "Mức 3 - Cam",
                cls: "status-badge status-badge--amber",
              },
              {
                id: "2",
                label: "Mức 2 - Vàng",
                cls: "status-badge status-badge--yellow",
              },
              {
                id: "1",
                label: "Mức 1 - Xanh",
                cls: "status-badge status-badge--green",
              },
            ].map((item) => (
              <button
                key={item.id}
                type="button"
                onClick={() => selectPreset(item.id)}
                className={`cursor-pointer rounded-full px-3 py-1.5 text-xs font-semibold transition ${
                  activePreset === item.id
                    ? "ring-2 ring-[var(--accent)]"
                    : "opacity-85 hover:opacity-100"
                } ${item.cls}`}
              >
                {item.label}
              </button>
            ))}
          </div>
        </div>

        <div className="mt-3.5 flex flex-wrap items-center gap-2">
          <SingleWeekSelect
            weeks={weeks}
            value={selectedWeekId}
            onChange={setSelectedWeekId}
          />
          <CascadingUnitFilters
            daiDoiIds={unitFilters.daiDoiIds}
            lcnIds={unitFilters.lcnIds}
            phongIds={unitFilters.phongIds}
            onChangeFilters={setUnitFilters}
            asDuty={asDuty}
            hasExtraFilters={
              Boolean(searchInput) ||
              mucCanhBao !== null ||
              tuMucCanhBao !== null ||
              (currentWeekId ? selectedWeekId !== currentWeekId : false)
            }
            onResetAll={() => {
              setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
              setSearchInput("");
              setMucCanhBao(null);
              setTuMucCanhBao(null);
              if (currentWeekId) setSelectedWeekId(currentWeekId);
            }}
          />
          <div className="relative min-w-[220px] flex-1 max-w-md">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Tìm trên SQL theo tên, MaHV, lớp, Đại đội..."
              className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
            />
          </div>
        </div>

        <div className="mt-4 max-h-[440px] space-y-2 overflow-y-auto pr-1">
          {loading ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
              Đang truy vấn cảnh báo từ SQL Server...
            </div>
          ) : rows.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
              Không có học viên nào thuộc điều kiện lọc.
            </div>
          ) : (
            rows.map((r) => (
              <button
                key={r.MaHV}
                type="button"
                onClick={() => setSelectedHv(r.MaHV)}
                className="flex w-full flex-wrap items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-4 py-2.5 text-left transition hover:border-[var(--accent-ring)] hover:bg-[#FAFDFB]"
              >
                <div>
                  <div className="text-sm font-semibold text-[var(--text-primary)]">
                    {r.HoTen}
                    <span className="ml-1.5 text-xs font-normal text-[var(--text-muted)] tabular-nums">
                      • {r.MaHV}
                    </span>
                  </div>
                  <div className="text-xs text-[var(--text-muted)]">
                    {r.TenDaiDoi} • {r.TenLCN}
                    {r.TenPhong ? ` • ${r.TenPhong}` : ""} • {r.TongDiemTruTuan}/
                    {r.NguongDiemCam}đ ({r.TyLeSoVoiNguong}%) •{" "}
                    {r.ChiTietCanhBao}
                  </div>
                </div>
                <StatusBadge
                  variant={warningVariant(r.MucCanhBao)}
                  label={r.NhanCanhBao}
                />
              </button>
            ))
          )}
        </div>
      </section>

      <StudentDetailDrawer
        maHv={selectedHv}
        maTuan={selectedWeekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}

export function LeaveEvaluationView({
  maDaiDoi = null,
  maLcn = null,
  asDuty = false,
  title = "Đánh giá điều kiện tranh thủ tuần (Nhãn Xanh / Đỏ)",
}) {
  const { weeks, currentWeekId } = useAuth();
  const [selectedWeekId, setSelectedWeekId] = useState(currentWeekId);
  const [unitFilters, setUnitFilters] = useState({
    daiDoiIds: [],
    lcnIds: [],
    phongIds: [],
  });
  const [rows, setRows] = useState([]);
  const [biCam, setBiCam] = useState(null); // null | false | true
  const [searchInput, setSearchInput] = useState("");
  const tuKhoa = useDebouncedValue(searchInput, 280);
  const [loading, setLoading] = useState(false);
  const [selectedHv, setSelectedHv] = useState(null);

  const dsMaDaiDoiKey = unitFilters.daiDoiIds.join(",");
  const dsMaLcnKey = unitFilters.lcnIds.join(",");
  const dsMaPhongKey = unitFilters.phongIds.join(",");

  useEffect(() => {
    if (!selectedWeekId && currentWeekId) {
      setSelectedWeekId(currentWeekId);
    }
  }, [selectedWeekId, currentWeekId]);

  useEffect(() => {
    if (!selectedWeekId) return;
    const controller = new AbortController();
    setLoading(true);
    api
      .getLeaveEvaluation(
        {
          ma_tuan: selectedWeekId,
          ma_dai_doi: maDaiDoi,
          ds_ma_dai_doi: dsMaDaiDoiKey || null,
          ma_lcn: maLcn,
          ds_ma_lcn: dsMaLcnKey || null,
          ds_ma_phong: dsMaPhongKey || null,
          bi_cam: biCam,
          tu_khoa: tuKhoa || null,
          as_duty: asDuty ? 1 : undefined,
        },
        controller.signal
      )
      .then((list) => setRows(list || []))
      .catch((err) => {
        if (err.name !== "AbortError") setRows([]);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false);
      });

    return () => controller.abort();
  }, [
    selectedWeekId,
    maDaiDoi,
    dsMaDaiDoiKey,
    maLcn,
    dsMaLcnKey,
    dsMaPhongKey,
    biCam,
    tuKhoa,
    asDuty,
  ]);

  return (
    <>
      <section className="lg-content-card p-5 sm:p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <div className="flex items-center gap-2">
              <h3 className="text-base font-bold text-[var(--text-primary)]">
                {title}
              </h3>
              <span className="rounded-full bg-[var(--accent-soft)] px-2.5 py-0.5 text-xs font-semibold text-[var(--accent)] tabular-nums">
                {rows.length} học viên
              </span>
            </div>
            <p className="text-xs text-[var(--text-muted)]">
              Tổng hợp 05 tiêu chí tranh thủ trực tiếp trên SQL Server; bấm tên học viên xem chi tiết tuần.
            </p>
          </div>
          <div className="flex flex-wrap gap-2">
            <button
              type="button"
              onClick={() => setBiCam(null)}
              className={biCam === null ? "btn-primary text-xs" : "btn-glass text-xs"}
            >
              Tất cả
            </button>
            <button
              type="button"
              onClick={() => setBiCam(false)}
              className={biCam === false ? "btn-primary text-xs" : "btn-glass text-xs"}
            >
              Nhãn Xanh - Đủ điều kiện
            </button>
            <button
              type="button"
              onClick={() => setBiCam(true)}
              className={biCam === true ? "btn-danger text-xs" : "btn-glass text-xs"}
            >
              Nhãn Đỏ - Bị cấm
            </button>
          </div>
        </div>

        <div className="mt-3.5 flex flex-wrap items-center gap-2">
          <SingleWeekSelect
            weeks={weeks}
            value={selectedWeekId}
            onChange={setSelectedWeekId}
          />
          <CascadingUnitFilters
            daiDoiIds={unitFilters.daiDoiIds}
            lcnIds={unitFilters.lcnIds}
            phongIds={unitFilters.phongIds}
            onChangeFilters={setUnitFilters}
            asDuty={asDuty}
            hasExtraFilters={
              Boolean(searchInput) ||
              biCam !== null ||
              (currentWeekId ? selectedWeekId !== currentWeekId : false)
            }
            onResetAll={() => {
              setUnitFilters({ daiDoiIds: [], lcnIds: [], phongIds: [] });
              setSearchInput("");
              setBiCam(null);
              if (currentWeekId) setSelectedWeekId(currentWeekId);
            }}
          />
          <div className="relative min-w-[220px] flex-1 max-w-md">
            <Search
              aria-hidden="true"
              className="pointer-events-none absolute top-1/2 left-[14px] h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
            />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Tìm trên SQL theo tên, MaHV, lớp, phòng..."
              className="glass-input glass-input--with-icon min-h-[36px] py-1 text-xs"
            />
          </div>
        </div>

        <div className="mt-4 max-h-[440px] space-y-2 overflow-y-auto pr-1">
          {loading ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
              Đang đánh giá trên SQL Server...
            </div>
          ) : rows.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-black/10 py-8 text-center text-xs text-[var(--text-muted)]">
              Không có học viên nào phù hợp điều kiện lọc.
            </div>
          ) : (
            rows.map((r) => (
              <button
                key={r.MaHV}
                type="button"
                onClick={() => setSelectedHv(r.MaHV)}
                className="flex w-full flex-wrap items-center justify-between gap-3 rounded-2xl border border-black/[0.07] bg-white px-4 py-2.5 text-left transition hover:border-[var(--accent-ring)] hover:bg-[#FAFDFB]"
              >
                <div>
                  <div className="text-sm font-semibold text-[var(--text-primary)]">
                    {r.HoTen}
                    <span className="ml-1.5 text-xs font-normal text-[var(--text-muted)] tabular-nums">
                      • {r.MaHV}
                    </span>
                  </div>
                  <div className="text-xs text-[var(--text-muted)]">
                    {r.TenDaiDoi} • {r.TenLCN} • {r.TenPhong} •{" "}
                    {r.TongDiemTruTuan}/{r.NguongDiemCam}đ • {r.LyDoChiTiet}
                  </div>
                </div>
                <StatusBadge
                  variant={r.BiCam ? "red" : "green"}
                  label={r.NhanDanhGia}
                />
              </button>
            ))
          )}
        </div>
      </section>

      <StudentDetailDrawer
        maHv={selectedHv}
        maTuan={selectedWeekId}
        onClose={() => setSelectedHv(null)}
      />
    </>
  );
}
