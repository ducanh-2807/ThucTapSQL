from __future__ import annotations

from datetime import date
from typing import Any, Dict, Optional

from fastapi import Depends, HTTPException, Request, status
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer
from pydantic import BaseModel

from backend.config import settings

_serializer = URLSafeTimedSerializer(settings.jwt_secret, salt="qlrl-noivu-auth-v1")


class UserSession(BaseModel):
    TenDangNhap: str
    LoaiNguoiDung: str
    MaHV: Optional[str] = None
    MaCB: Optional[str] = None
    HoTen: str
    CapBac: Optional[str] = None
    ChucVu: Optional[str] = None
    MaTieuDoan: Optional[str] = None
    MaDaiDoi: Optional[str] = None
    TenDaiDoi: Optional[str] = None
    MaLCN: Optional[str] = None
    TenLCN: Optional[str] = None
    MaPhong: Optional[str] = None
    LaLopTruong: bool = False
    LaTrucBanDaiDoi: bool = False
    LaTrucBanTieuDoan: bool = False
    TrangThai: Optional[str] = None
    VaiTroThucTe: str
    CapTrucBanHomNay: Optional[str] = None
    NgayLamViec: str

    @property
    def actor_id(self) -> str:
        return self.MaCB or self.MaHV or self.TenDangNhap

    @property
    def ngay_lam_viec_date(self) -> date:
        return date.fromisoformat(self.NgayLamViec)


def create_access_token(payload: Dict[str, Any]) -> str:
    return _serializer.dumps(payload)


def decode_access_token(token: str) -> UserSession:
    try:
        data = _serializer.loads(token, max_age=settings.jwt_expire_minutes * 60)
        return UserSession(**data)
    except SignatureExpired as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.",
        ) from exc
    except (BadSignature, Exception) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Phiên đăng nhập không hợp lệ. Vui lòng đăng nhập lại.",
        ) from exc


def _extract_bearer_token(request: Request) -> Optional[str]:
    """Đọc JWT độc lập theo từng tab trình duyệt từ header Authorization: Bearer <token>."""
    auth_header = request.headers.get("Authorization")
    if auth_header and auth_header.lower().startswith("bearer "):
        token = auth_header[7:].strip()
        return token or None
    return None


def get_current_user(request: Request) -> UserSession:
    token = _extract_bearer_token(request)
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Bạn chưa đăng nhập.",
        )
    return decode_access_token(token)


def resolve_view_role(
    user: UserSession,
    cap_cham: Optional[str] = None,
    as_duty: bool = False,
) -> str:
    """
    Ánh xạ VaiTroThucTe + CapTrucBanHomNay sang @VaiTroXem chuẩn của SQL WebQueries:
    'ThuTruongTieuDoan' | 'ChiHuyDaiDoi' | 'TrucBanDaiDoi' | 'TrucBanTieuDoan' | 'TroLyTieuDoan' | 'LopTruong' | 'HocVien'
    """
    if cap_cham == "TieuDoan" and user.CapTrucBanHomNay == "TieuDoan":
        return "TrucBanTieuDoan"
    if cap_cham == "DaiDoi" and user.CapTrucBanHomNay == "DaiDoi":
        return "TrucBanDaiDoi"

    if user.CapTrucBanHomNay == "DaiDoi":
        return "TrucBanDaiDoi"
    if user.CapTrucBanHomNay == "TieuDoan" and (
        as_duty or user.VaiTroThucTe == "TroLyTieuDoan"
    ):
        return "TrucBanTieuDoan"

    return user.VaiTroThucTe


def apply_role_ceilings(
    user: UserSession,
    *,
    ma_dai_doi: Optional[str] = None,
    ds_ma_dai_doi: Optional[str] = None,
    ma_lcn: Optional[str] = None,
    ds_ma_lcn: Optional[str] = None,
    ma_phong: Optional[str] = None,
    ds_ma_phong: Optional[str] = None,
    ma_hv: Optional[str] = None,
    as_duty: bool = False,
    cap_cham: Optional[str] = None,
    allow_all_companies: bool = False,
    allow_company_classes: bool = False,
    lock_self_student: bool = False,
    allow_active_duty: bool = False,
) -> Dict[str, Optional[str]]:
    """
    Khóa cứng trần phân quyền ở tầng Backend trước khi chuyển tham số lọc xuống SQL Server.
    """
    clean_dd = ma_dai_doi.strip() if isinstance(ma_dai_doi, str) and ma_dai_doi.strip() else None
    clean_ds_dd = ds_ma_dai_doi.strip() if isinstance(ds_ma_dai_doi, str) and ds_ma_dai_doi.strip() else None
    clean_lcn = ma_lcn.strip() if isinstance(ma_lcn, str) and ma_lcn.strip() else None
    clean_ds_lcn = ds_ma_lcn.strip() if isinstance(ds_ma_lcn, str) and ds_ma_lcn.strip() else None
    clean_phong = ma_phong.strip() if isinstance(ma_phong, str) and ma_phong.strip() else None
    clean_ds_phong = ds_ma_phong.strip() if isinstance(ds_ma_phong, str) and ds_ma_phong.strip() else None
    clean_hv = ma_hv.strip() if isinstance(ma_hv, str) and ma_hv.strip() else None

    if allow_all_companies:
        return {
            "ma_dai_doi": clean_dd,
            "ds_ma_dai_doi": clean_ds_dd,
            "ma_lcn": clean_lcn,
            "ds_ma_lcn": clean_ds_lcn,
            "ma_phong": clean_phong,
            "ds_ma_phong": clean_ds_phong,
            "ma_hv": clean_hv,
        }

    # Xác định vai trò hiệu lực theo ngữ cảnh (thường vs đang làm nhiệm vụ Trực ban)
    is_bat_duty = (
        user.CapTrucBanHomNay == "TieuDoan"
        and (
            as_duty
            or cap_cham == "TieuDoan"
            or user.VaiTroThucTe == "TroLyTieuDoan"
            or (allow_active_duty and clean_dd is None and clean_ds_dd is None)
        )
    )
    if is_bat_duty or user.VaiTroThucTe in ("ThuTruongTieuDoan", "TroLyTieuDoan"):
        return {
            "ma_dai_doi": clean_dd,
            "ds_ma_dai_doi": clean_ds_dd,
            "ma_lcn": clean_lcn,
            "ds_ma_lcn": clean_ds_lcn,
            "ma_phong": clean_phong,
            "ds_ma_phong": clean_ds_phong,
            "ma_hv": clean_hv,
        }

    is_co_duty = (
        user.CapTrucBanHomNay == "DaiDoi"
        and (as_duty or cap_cham == "DaiDoi" or allow_active_duty)
    )
    if is_co_duty or user.VaiTroThucTe == "ChiHuyDaiDoi":
        return {
            "ma_dai_doi": user.MaDaiDoi or clean_dd,
            "ds_ma_dai_doi": None,
            "ma_lcn": clean_lcn,
            "ds_ma_lcn": clean_ds_lcn,
            "ma_phong": clean_phong,
            "ds_ma_phong": clean_ds_phong,
            "ma_hv": clean_hv,
        }

    if user.VaiTroThucTe == "LopTruong":
        if allow_company_classes:
            return {
                "ma_dai_doi": user.MaDaiDoi or clean_dd,
                "ds_ma_dai_doi": None,
                "ma_lcn": clean_lcn,
                "ds_ma_lcn": clean_ds_lcn,
                "ma_phong": clean_phong,
                "ds_ma_phong": clean_ds_phong,
                "ma_hv": clean_hv,
            }
        return {
            "ma_dai_doi": user.MaDaiDoi or clean_dd,
            "ds_ma_dai_doi": None,
            "ma_lcn": user.MaLCN or clean_lcn,
            "ds_ma_lcn": None,
            "ma_phong": clean_phong,
            "ds_ma_phong": clean_ds_phong,
            "ma_hv": clean_hv,
        }

    # Học viên bình thường
    if lock_self_student:
        return {
            "ma_dai_doi": user.MaDaiDoi,
            "ds_ma_dai_doi": None,
            "ma_lcn": user.MaLCN,
            "ds_ma_lcn": None,
            "ma_phong": None,
            "ds_ma_phong": None,
            "ma_hv": user.MaHV,
        }

    return {
        "ma_dai_doi": user.MaDaiDoi or clean_dd,
        "ds_ma_dai_doi": None,
        "ma_lcn": clean_lcn if allow_company_classes else (user.MaLCN or clean_lcn),
        "ds_ma_lcn": clean_ds_lcn if allow_company_classes else None,
        "ma_phong": clean_phong,
        "ds_ma_phong": clean_ds_phong,
        "ma_hv": user.MaHV or clean_hv,
    }
