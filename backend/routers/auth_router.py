from __future__ import annotations

from datetime import date
from typing import Any, Dict, Optional

from fastapi import APIRouter, Depends, HTTPException, Response, status
from pydantic import AliasChoices, BaseModel, Field

from backend.auth import (
    UserSession,
    clear_auth_cookie,
    create_access_token,
    get_current_user,
    set_auth_cookie,
)
from backend.db import exec_sp_write

router = APIRouter(prefix="/api/auth", tags=["Xác thực & Tài khoản"])


class LoginRequest(BaseModel):
    ten_dang_nhap: str = Field(
        ...,
        min_length=1,
        max_length=10,
        validation_alias=AliasChoices("ten_dang_nhap", "TenDangNhap", "username"),
    )
    mat_khau: str = Field(
        ...,
        min_length=1,
        max_length=50,
        validation_alias=AliasChoices("mat_khau", "MatKhau", "password"),
    )
    ngay_hien_tai: Optional[date] = Field(
        default=None,
        validation_alias=AliasChoices("ngay_hien_tai", "NgayHienTai", "working_date"),
    )


class ChangePasswordRequest(BaseModel):
    mat_khau_cu: str = Field(
        ...,
        min_length=1,
        max_length=50,
        validation_alias=AliasChoices("mat_khau_cu", "MatKhauCu", "old_password"),
    )
    mat_khau_moi: str = Field(
        ...,
        min_length=1,
        max_length=50,
        validation_alias=AliasChoices("mat_khau_moi", "MatKhauMoi", "new_password"),
    )


@router.post("/login")
def login(payload: LoginRequest, response: Response) -> Dict[str, Any]:
    working_date = payload.ngay_hien_tai or date.today()
    rows = exec_sp_write(
        "sp_DangNhap",
        {
            "TenDangNhap": payload.ten_dang_nhap.strip(),
            "MatKhau": payload.mat_khau,
            "NgayHienTai": working_date,
        },
    )
    if not rows:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Không lấy được thông tin tài khoản sau khi đăng nhập.",
        )

    profile = dict(rows[0])
    profile["LaLopTruong"] = bool(profile.get("LaLopTruong"))
    profile["LaTrucBanDaiDoi"] = bool(profile.get("LaTrucBanDaiDoi"))
    profile["LaTrucBanTieuDoan"] = bool(profile.get("LaTrucBanTieuDoan"))
    profile["NgayLamViec"] = working_date.isoformat()

    session = UserSession(**profile)
    token = create_access_token(session.model_dump())
    set_auth_cookie(response, token)

    return {
        "access_token": token,
        "token_type": "bearer",
        "user": session.model_dump(),
    }


@router.get("/me")
def get_me(user: UserSession = Depends(get_current_user)) -> Dict[str, Any]:
    return user.model_dump()


@router.post("/change-password")
def change_password(
    payload: ChangePasswordRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_DoiMatKhau",
        {
            "TenDangNhap": user.TenDangNhap,
            "MatKhauCu": payload.mat_khau_cu,
            "MatKhauMoi": payload.mat_khau_moi,
        },
    )
    message = (
        rows[0].get("ThongBao") if rows else "Đổi mật khẩu thành công."
    )
    return {"message": message}


@router.post("/logout")
def logout(response: Response) -> Dict[str, str]:
    clear_auth_cookie(response)
    return {"message": "Đã đăng xuất thành công."}
