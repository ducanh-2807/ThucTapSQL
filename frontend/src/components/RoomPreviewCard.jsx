import { useEffect, useLayoutEffect, useRef, useState } from "react";
import gsap from "gsap";
import { Flip } from "gsap/Flip";
import { Check, ChevronDown, ChevronUp, Users } from "lucide-react";
import { api } from "../api/client";

gsap.registerPlugin(Flip);

/**
 * Thẻ phòng tích chọn nhiều cho chấm nội vụ phòng:
 * - Mặc định chỉ hiện Tên phòng (nhãn Phòng ghép nếu LaPhongGhep = true) + Có mặt / Vắng mặt
 * - Chỉ khi bấm "Xem thành viên" mới gọi API & dùng GSAP Flip mở rộng mượt danh sách học viên
 */
export default function RoomPreviewCard({
  room,
  selected = false,
  onToggleSelect,
  onLoadMembers,
  asDuty = false,
  scopeKey = "",
}) {
  const [expanded, setExpanded] = useState(false);
  const [members, setMembers] = useState(null);
  const [loadingMembers, setLoadingMembers] = useState(false);
  const cardRef = useRef(null);
  const flipStateRef = useRef(null);

  useEffect(() => {
    setMembers(null);
    setExpanded(false);
  }, [room.MaPhong, asDuty, scopeKey]);

  useLayoutEffect(() => {
    if (!flipStateRef.current || !cardRef.current) return;
    const prefersReduced = window.matchMedia(
      "(prefers-reduced-motion: reduce)"
    ).matches;
    const state = flipStateRef.current;
    flipStateRef.current = null;
    if (prefersReduced) return;

    Flip.from(state, {
      duration: 0.26,
      ease: "power2.out",
      nested: true,
      prune: true,
    });
  }, [expanded, members]);

  const handleToggleExpand = async (e) => {
    e.stopPropagation();
    if (cardRef.current) {
      flipStateRef.current = Flip.getState(cardRef.current);
    }

    if (expanded) {
      setExpanded(false);
      return;
    }

    setExpanded(true);
    if (members === null) {
      setLoadingMembers(true);
      try {
        const list = onLoadMembers
          ? await onLoadMembers(room.MaPhong)
          : await api.getStudents({
              ma_phong: room.MaPhong,
              as_duty: asDuty ? 1 : undefined,
            });
        if (cardRef.current) {
          flipStateRef.current = Flip.getState(cardRef.current);
        }
        setMembers(list || []);
      } catch {
        setMembers([]);
      } finally {
        setLoadingMembers(false);
      }
    }
  };

  return (
    <div
      ref={cardRef}
      onClick={() => onToggleSelect?.(room)}
      className={`lg-content-card cursor-pointer overflow-hidden p-4 transition-all duration-150 ${
        selected
          ? "border-[rgba(23,73,54,0.34)] bg-[linear-gradient(135deg,rgba(23,73,54,0.10),rgba(126,232,208,0.10))] shadow-[inset_0_1px_0_rgba(255,255,255,0.88),0_6px_16px_-8px_rgba(23,73,54,0.2)]"
          : "hover:border-[var(--accent-ring)]"
      }`}
    >
      <div className="flex flex-wrap items-center justify-between gap-3">
        {/* Checkbox + Tên phòng */}
        <div className="flex items-center gap-3">
          <span
            className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-md border transition ${
              selected
                ? "border-[var(--accent)] bg-[var(--accent)] text-white"
                : "border-black/20 bg-white"
            }`}
          >
            {selected && <Check className="h-3.5 w-3.5 stroke-[2.6]" />}
          </span>

          <div>
            <div className="flex flex-wrap items-center gap-2">
              <span className="text-[15px] font-bold text-[var(--text-primary)]">
                {room.TenPhong}
              </span>
              {room.LaPhongGhep && (
                <span className="status-badge status-badge--amber">
                  Phòng ghép
                </span>
              )}
            </div>
            <div className="mt-1 flex flex-wrap items-center gap-3 text-xs text-[var(--text-secondary)] tabular-nums">
              <span>
                Có mặt:{" "}
                <strong className="text-[#0B6B49]">{room.SoCoMat ?? 0}</strong>
              </span>
              <span>
                Vắng mặt:{" "}
                <strong className="text-[#9A4E04]">
                  {room.SoVangMat ?? 0}
                </strong>
              </span>
            </div>
          </div>
        </div>

        {/* Nút Xem thành viên */}
        <button
          type="button"
          onClick={handleToggleExpand}
          className="btn-glass text-xs"
        >
          <Users className="h-3.5 w-3.5" />
          <span>{expanded ? "Thu gọn" : "Xem thành viên"}</span>
          {expanded ? (
            <ChevronUp className="h-3.5 w-3.5" />
          ) : (
            <ChevronDown className="h-3.5 w-3.5" />
          )}
        </button>
      </div>

      {expanded && (
        <div className="mt-3.5 border-t border-black/10 pt-3">
          {loadingMembers ? (
            <div className="py-3 text-center text-xs text-[var(--text-muted)]">
              Đang tải danh sách thành viên phòng...
            </div>
          ) : !members || members.length === 0 ? (
            <div className="py-3 text-center text-xs text-[var(--text-muted)]">
              Phòng hiện chưa có học viên được phân bổ.
            </div>
          ) : (
            <ul className="space-y-1.5" onClick={(e) => e.stopPropagation()}>
              {members.map((hv) => {
                const isPresent = hv.TrangThai === "Có mặt";
                return (
                  <li
                    key={hv.MaHV}
                    className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-black/[0.06] bg-white/90 px-3 py-2 text-xs"
                  >
                    <div className="flex flex-wrap items-center gap-1.5">
                      <span className="font-semibold text-[var(--text-primary)]">
                        {hv.HoTen}
                      </span>
                      <span className="text-[var(--text-muted)] tabular-nums">
                        • {hv.MaHV}
                      </span>
                      <span className="text-[var(--text-muted)]">|</span>
                      <span className="text-[var(--text-secondary)]">
                        {hv.TenLCN}
                      </span>
                    </div>

                    <div className="flex items-center gap-2">
                      <span
                        className={`status-badge ${
                          isPresent
                            ? "status-badge--green"
                            : "status-badge--yellow"
                        }`}
                      >
                        {hv.TrangThai}
                      </span>
                      <span className="text-[11px] text-[var(--text-muted)]">
                        {isPresent ? "Chịu liên đới" : "Miễn liên đới"}
                      </span>
                    </div>
                  </li>
                );
              })}
            </ul>
          )}
        </div>
      )}
    </div>
  );
}
