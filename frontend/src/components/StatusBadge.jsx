import { AlertTriangle, Ban, CheckCircle2, Info } from "lucide-react";

/**
 * 4 huy hiệu trạng thái chuẩn của hệ thống:
 * - green: Xanh ngọc (Đủ điều kiện / Tốt)
 * - red: Đỏ son (Bị cấm / Mức 4)
 * - amber: Cam hổ phách (Nguy cơ cao >= 70% / Mức 3)
 * - yellow: Vàng mật (Nhắc nhở / Mức 2)
 */
export default function StatusBadge({ variant = "green", label }) {
  const config = {
    green: { cls: "status-badge--green", Icon: CheckCircle2 },
    red: { cls: "status-badge--red", Icon: Ban },
    amber: { cls: "status-badge--amber", Icon: AlertTriangle },
    yellow: { cls: "status-badge--yellow", Icon: Info },
  }[variant] || { cls: "status-badge--green", Icon: CheckCircle2 };

  const { cls, Icon } = config;
  return (
    <span className={`status-badge ${cls}`}>
      <Icon className="h-3.5 w-3.5 shrink-0" />
      <span>{label}</span>
    </span>
  );
}
