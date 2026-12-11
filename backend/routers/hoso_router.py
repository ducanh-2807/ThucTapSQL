from __future__ import annotations

from datetime import date
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import AliasChoices, BaseModel, Field

from backend.auth import (
    UserSession,
    apply_role_ceilings,
    get_current_user,
    resolve_view_role,
)
from backend.db import exec_batch_transaction, exec_sp_read, exec_sp_write

router = APIRouter(prefix="/api", tags=["Hồ sơ cá nhân, Án phạt & Tài khoản"])


class PenaltyCreateRequest(BaseModel):
    hv_ids: List[str] = Field(
        default_factory=list,
        validation_alias=AliasChoices("hv_ids", "MaHVs"),
    )
    ma_hv: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices("ma_hv", "MaHV"),
    )
    ma_vp: Optional[int] = Field(
        default=None,
        validation_alias=AliasChoices("ma_vp", "MaVP"),
    )
    tu_tuan: int = Field(
        ...,
        validation_alias=AliasChoices("tu_tuan", "TuTuan"),
    )
    so_tuan_cam: int = Field(
        ...,
        ge=1,
        validation_alias=AliasChoices("so_tuan_cam", "SoTuanCam"),
    )
    ly_do: str = Field(
        ...,
        min_length=1,
        max_length=200,
        validation_alias=AliasChoices("ly_do", "LyDo"),
    )


class PenaltyUpdateRequest(BaseModel):
    tu_tuan: Optional[int] = Field(
        default=None,
        validation_alias=AliasChoices("tu_tuan", "TuTuan"),
    )
    so_tuan_cam: Optional[int] = Field(
        default=None,
        ge=1,
        validation_alias=AliasChoices("so_tuan_cam", "SoTuanCam"),
    )
    ly_do: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ly_do", "LyDo"),
    )


class PenaltyBatchDeleteRequest(BaseModel):
    ma_an_phat_ids: List[int] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("ma_an_phat_ids", "ids"),
    )


class AccountSingleActionRequest(BaseModel):
    ten_dang_nhap: str = Field(
        ...,
        min_length=1,
        max_length=10,
        validation_alias=AliasChoices("ten_dang_nhap", "TenDangNhap"),
    )


class AccountLockSingleRequest(AccountSingleActionRequest):
    trang_thai_moi: bool = Field(
        ...,
        validation_alias=AliasChoices("trang_thai_moi", "TrangThaiMoi"),
    )


class AccountBatchResetRequest(BaseModel):
    usernames: List[str] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("usernames", "ten_dang_nhaps"),
    )


class AccountBatchLockRequest(AccountBatchResetRequest):
    trang_thai_moi: bool = Field(
        ...,
        validation_alias=AliasChoices("trang_thai_moi", "TrangThaiMoi"),
    )


@router.get("/profile/weekly")
def get_my_weekly_profile(
    ma_tuan: int = Query(...),
    ma_hv: Optional[str] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_hv = user.MaHV if user.VaiTroThucTe == "HocVien" else (ma_hv or user.MaHV)
    if not target_hv:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng cung cấp mã học viên cần tra cứu hồ sơ tuần.",
        )
    rows = exec_sp_read(
        "sp_Web_LayHoSoTuanHocVien",
        {"MaHV": target_hv, "MaTuan": ma_tuan},
    )
    if not rows:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Không tìm thấy hồ sơ tuần của học viên.",
        )
    return rows[0]


@router.get("/students/{ma_hv}/weekly-profile")
def get_student_weekly_profile(
    ma_hv: str,
    ma_tuan: int = Query(...),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_hv = user.MaHV if user.VaiTroThucTe == "HocVien" else ma_hv
    rows = exec_sp_read(
        "sp_Web_LayHoSoTuanHocVien",
        {"MaHV": target_hv, "MaTuan": ma_tuan},
    )
    if not rows:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Không tìm thấy hồ sơ tuần của học viên.",
        )
    return rows[0]


@router.get("/profile/violations")
def get_my_personal_violations(
    ma_tuan: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    ma_hv: Optional[str] = Query(default=None),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    cap_cham: Optional[str] = Query(default=None),
    nhom_loi: Optional[str] = Query(default=None),
    nguoi_ghi_nhan: Optional[str] = Query(default=None),
    ngay_ghi_nhan: Optional[date] = Query(default=None),
    chi_lay_loi_goc: bool = Query(default=False),
    tu_khoa: Optional[str] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    is_student_self = user.VaiTroThucTe in ("HocVien", "LopTruong")
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        ma_hv=user.MaHV if is_student_self else (ma_hv or user.MaHV),
        lock_self_student=is_student_self,
    )
    target_hv = scoped["ma_hv"] or user.MaHV
    if not target_hv:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng cung cấp mã học viên cần xem chi tiết vi phạm.",
        )
    return exec_sp_read(
        "sp_Web_LayChiTietViPhamCaNhan",
        {
            "MaTuan": ma_tuan,
            "DsMaTuan": ds_ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "MaHV": target_hv,
            "CapCham": cap_cham,
            "NhomLoi": nhom_loi,
            "NguoiGhiNhan": nguoi_ghi_nhan,
            "NgayGhiNhan": ngay_ghi_nhan,
            "ChiLayLoiGoc": 1 if chi_lay_loi_goc else 0,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": resolve_view_role(user, cap_cham),
            "NgayHienTai": None,
        },
    )


@router.get("/students/{ma_hv}/violations")
def get_student_violations(
    ma_hv: str,
    ma_tuan: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    cap_cham: Optional[str] = Query(default=None),
    nhom_loi: Optional[str] = Query(default=None),
    nguoi_ghi_nhan: Optional[str] = Query(default=None),
    ngay_ghi_nhan: Optional[date] = Query(default=None),
    chi_lay_loi_goc: bool = Query(default=False),
    tu_khoa: Optional[str] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        ma_hv=ma_hv,
        cap_cham=cap_cham,
        lock_self_student=(user.VaiTroThucTe == "HocVien" and not user.CapTrucBanHomNay),
    )
    return exec_sp_read(
        "sp_Web_LayChiTietViPhamCaNhan",
        {
            "MaTuan": ma_tuan,
            "DsMaTuan": ds_ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "MaHV": scoped["ma_hv"],
            "CapCham": cap_cham,
            "NhomLoi": nhom_loi,
            "NguoiGhiNhan": nguoi_ghi_nhan,
            "NgayGhiNhan": ngay_ghi_nhan,
            "ChiLayLoiGoc": 1 if chi_lay_loi_goc else 0,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": resolve_view_role(user, cap_cham),
            "NgayHienTai": None,
        },
    )


@router.get("/penalties")
def list_penalties(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    ma_hv: Optional[str] = Query(default=None),
    ma_tuan_hieu_luc: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    chi_lay_hieu_luc: bool = Query(default=False),
    tu_khoa: Optional[str] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        ma_hv=ma_hv,
        lock_self_student=(user.VaiTroThucTe == "HocVien"),
    )
    return exec_sp_read(
        "sp_Web_LayDanhSachAnPhat",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "MaHV": scoped["ma_hv"],
            "MaTuanHieuLuc": ma_tuan_hieu_luc,
            "DsMaTuan": ds_ma_tuan,
            "ChiLayHieuLuc": 1 if chi_lay_hieu_luc else 0,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": user.VaiTroThucTe,
            "NgayHienTai": None,
        },
    )


@router.post("/penalties")
def create_penalties(
    payload: PenaltyCreateRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_ids = list(dict.fromkeys([hv.strip() for hv in payload.hv_ids if hv.strip()]))
    if not target_ids and payload.ma_hv:
        target_ids = [payload.ma_hv.strip()]

    if not target_ids:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một học viên để áp dụng án phạt.",
        )

    # Quy tắc nghiệp vụ: 1 HV cho phép gắn MaVP tùy chọn; >= 2 HV bắt buộc MaVP = None
    ma_vp_effective = payload.ma_vp if len(target_ids) == 1 else None

    operations = [
        (
            "sp_QuanLyAnPhatCam",
            {
                "HanhDong": "Them",
                "MaAnPhat": None,
                "MaHV": ma_hv,
                "MaVP": ma_vp_effective,
                "TuTuan": payload.tu_tuan,
                "SoTuanCam": payload.so_tuan_cam,
                "LyDo": payload.ly_do,
                "NguoiThaoTac": user.actor_id,
                "NgayHienTai": None,
            },
        )
        for ma_hv in target_ids
    ]

    results = exec_batch_transaction(operations)
    created = [res[0] for res in results if res]
    return {
        "count": len(operations),
        "items": created,
        "message": f"Đã nhập án phạt cấm tranh thủ cho {len(operations)} học viên.",
    }


@router.put("/penalties/{ma_an_phat}")
def update_penalty(
    ma_an_phat: int,
    payload: PenaltyUpdateRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyAnPhatCam",
        {
            "HanhDong": "Sua",
            "MaAnPhat": ma_an_phat,
            "MaHV": None,
            "MaVP": None,
            "TuTuan": payload.tu_tuan,
            "SoTuanCam": payload.so_tuan_cam,
            "LyDo": payload.ly_do,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
    )
    return rows[0] if rows else {"MaAnPhat": ma_an_phat, "ThongBao": "Đã cập nhật án phạt."}


@router.delete("/penalties/{ma_an_phat}")
def delete_penalty(
    ma_an_phat: int,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyAnPhatCam",
        {
            "HanhDong": "Xoa",
            "MaAnPhat": ma_an_phat,
            "MaHV": None,
            "MaVP": None,
            "TuTuan": None,
            "SoTuanCam": None,
            "LyDo": None,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
    )
    return rows[0] if rows else {"MaAnPhat": ma_an_phat, "ThongBao": "Đã xóa án phạt."}


@router.post("/penalties/batch-delete")
def batch_delete_penalties(
    payload: PenaltyBatchDeleteRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    unique_ids = list(dict.fromkeys(payload.ma_an_phat_ids))
    operations = [
        (
            "sp_QuanLyAnPhatCam",
            {
                "HanhDong": "Xoa",
                "MaAnPhat": ma_ap,
                "MaHV": None,
                "MaVP": None,
                "TuTuan": None,
                "SoTuanCam": None,
                "LyDo": None,
                "NguoiThaoTac": user.actor_id,
                "NgayHienTai": None,
            },
        )
        for ma_ap in unique_ids
    ]
    exec_batch_transaction(operations)
    return {
        "count": len(unique_ids),
        "message": f"Đã xóa {len(unique_ids)} án phạt cấm tranh thủ.",
    }


@router.get("/accounts")
def list_accounts(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    loai_nguoi_dung: Optional[str] = Query(default=None),
    trang_thai: Optional[bool] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    trang_thai_bit = None if trang_thai is None else (1 if trang_thai else 0)
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
    )
    return exec_sp_read(
        "sp_Web_LayDanhSachTaiKhoan",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "LoaiNguoiDung": loai_nguoi_dung,
            "TrangThai": trang_thai_bit,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.TenDangNhap,
        },
    )


@router.post("/accounts/reset-password")
def reset_account_password(
    payload: AccountSingleActionRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyTaiKhoan",
        {
            "TenDangNhapMucTieu": payload.ten_dang_nhap.strip(),
            "HanhDong": "ResetMatKhau",
            "TrangThaiMoi": None,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã cấp lại mật khẩu mặc định."}


@router.post("/accounts/batch-reset-password")
def batch_reset_account_passwords(
    payload: AccountBatchResetRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    usernames = list(dict.fromkeys([u.strip() for u in payload.usernames if u.strip()]))
    if not usernames:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một tài khoản để reset mật khẩu.",
        )
    operations = [
        (
            "sp_QuanLyTaiKhoan",
            {
                "TenDangNhapMucTieu": username,
                "HanhDong": "ResetMatKhau",
                "TrangThaiMoi": None,
                "NguoiThaoTac": user.actor_id,
            },
        )
        for username in usernames
    ]
    exec_batch_transaction(operations)
    return {
        "count": len(usernames),
        "message": f"Đã cấp lại mật khẩu mặc định cho {len(usernames)} tài khoản.",
    }


@router.post("/accounts/lock")
def lock_or_unlock_account(
    payload: AccountLockSingleRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyTaiKhoan",
        {
            "TenDangNhapMucTieu": payload.ten_dang_nhap.strip(),
            "HanhDong": "KhoaMoTaiKhoan",
            "TrangThaiMoi": 1 if payload.trang_thai_moi else 0,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã cập nhật trạng thái tài khoản."}


@router.post("/accounts/batch-lock")
def batch_lock_or_unlock_accounts(
    payload: AccountBatchLockRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    usernames = list(dict.fromkeys([u.strip() for u in payload.usernames if u.strip()]))
    if not usernames:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một tài khoản.",
        )
    trang_thai_bit = 1 if payload.trang_thai_moi else 0
    operations = [
        (
            "sp_QuanLyTaiKhoan",
            {
                "TenDangNhapMucTieu": username,
                "HanhDong": "KhoaMoTaiKhoan",
                "TrangThaiMoi": trang_thai_bit,
                "NguoiThaoTac": user.actor_id,
            },
        )
        for username in usernames
    ]
    exec_batch_transaction(operations)
    action_label = "mở khóa" if payload.trang_thai_moi else "khóa"
    return {
        "count": len(usernames),
        "message": f"Đã {action_label} {len(usernames)} tài khoản thành công.",
    }
