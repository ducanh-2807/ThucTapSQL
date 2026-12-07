from __future__ import annotations

from datetime import date
from typing import Any, Dict, Optional

from fastapi import Depends, HTTPException, Request, Response, status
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


def set_auth_cookie(response: Response, token: str) -> None:
    response.set_cookie(
        key=settings.cookie_name,
        value=token,
        httponly=True,
        samesite="lax",
        secure=settings.cookie_secure,
        max_age=settings.jwt_expire_minutes * 60,
        path="/",
    )


def clear_auth_cookie(response: Response) -> None:
    response.delete_cookie(key=settings.cookie_name, path="/")


def _extract_token(request: Request) -> Optional[str]:
    auth_header = request.headers.get("Authorization")
    if auth_header and auth_header.lower().startswith("bearer "):
        return auth_header[7:].strip()
    cookie_token = request.cookies.get(settings.cookie_name)
    if cookie_token:
        return cookie_token
    return None


def get_current_user(request: Request) -> UserSession:
    token = _extract_token(request)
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
