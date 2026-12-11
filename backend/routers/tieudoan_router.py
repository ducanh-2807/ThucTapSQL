from __future__ import annotations

from datetime import date, datetime
from typing import Any, Dict, Literal, Optional

from fastapi import APIRouter, Depends, Query
from pydantic import AliasChoices, BaseModel, Field

from backend.auth import UserSession, get_current_user
from backend.db import exec_sp_write

router = APIRouter(prefix="/api/battalion", tags=["Quản trị Tiểu đoàn"])


class WeekCreateRequest(BaseModel):
    ten_tuan: str = Field(
        ...,
        min_length=1,
        max_length=40,
        validation_alias=AliasChoices("ten_tuan", "TenTuan"),
    )
    tu_ngay_gio: datetime = Field(
        ...,
        validation_alias=AliasChoices("tu_ngay_gio", "TuNgayGio"),
    )
    den_ngay_gio: datetime = Field(
        ...,
        validation_alias=AliasChoices("den_ngay_gio", "DenNgayGio"),
    )
    loai_tuan: Literal["BinhThuong", "CamTranhThu"] = Field(
        default="BinhThuong",
        validation_alias=AliasChoices("loai_tuan", "LoaiTuan"),
    )
    ghi_chu: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ghi_chu", "GhiChu"),
    )


class WeekUpdateRequest(BaseModel):
    ten_tuan: Optional[str] = Field(
        default=None,
        max_length=40,
        validation_alias=AliasChoices("ten_tuan", "TenTuan"),
    )
    tu_ngay_gio: Optional[datetime] = Field(
        default=None,
        validation_alias=AliasChoices("tu_ngay_gio", "TuNgayGio"),
    )
    den_ngay_gio: Optional[datetime] = Field(
        default=None,
        validation_alias=AliasChoices("den_ngay_gio", "DenNgayGio"),
    )
    loai_tuan: Literal["BinhThuong", "CamTranhThu"] = Field(
        default="BinhThuong",
        validation_alias=AliasChoices("loai_tuan", "LoaiTuan"),
    )
    ghi_chu: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ghi_chu", "GhiChu"),
    )


class ErrorCatalogCreateRequest(BaseModel):
    ten_loi: str = Field(
        ...,
        min_length=1,
        max_length=100,
        validation_alias=AliasChoices("ten_loi", "TenLoi"),
    )
    nhom_loi: Literal["ViPham", "NoiVuCaNhan", "NoiVuTapThe"] = Field(
        ...,
        validation_alias=AliasChoices("nhom_loi", "NhomLoi"),
    )
    diem_tru: float = Field(
        ...,
        gt=0,
        validation_alias=AliasChoices("diem_tru", "DiemTru"),
    )
    la_loi_lon: bool = Field(
        default=False,
        validation_alias=AliasChoices("la_loi_lon", "LaLoiLon"),
    )


class ErrorCatalogUpdateRequest(BaseModel):
    ten_loi: Optional[str] = Field(
        default=None,
        max_length=100,
        validation_alias=AliasChoices("ten_loi", "TenLoi"),
    )
    nhom_loi: Optional[Literal["ViPham", "NoiVuCaNhan", "NoiVuTapThe"]] = Field(
        default=None,
        validation_alias=AliasChoices("nhom_loi", "NhomLoi"),
    )
    cap_loi: Optional[Literal["Lop", "DaiDoi", "TieuDoan", "HocVien"]] = Field(
        default=None,
        validation_alias=AliasChoices("cap_loi", "CapLoi"),
    )
    diem_tru: Optional[float] = Field(
        default=None,
        gt=0,
        validation_alias=AliasChoices("diem_tru", "DiemTru"),
    )
    la_loi_lon: Optional[bool] = Field(
        default=None,
        validation_alias=AliasChoices("la_loi_lon", "LaLoiLon"),
    )


@router.post("/weeks")
def create_week(
    payload: WeekCreateRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyLichTuan",
        {
            "MaTuan": None,
            "TenTuan": payload.ten_tuan,
            "TuNgayGio": payload.tu_ngay_gio,
            "DenNgayGio": payload.den_ngay_gio,
            "LoaiTuan": payload.loai_tuan,
            "GhiChu": payload.ghi_chu,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã tạo tuần công tác mới."}


@router.put("/weeks/{ma_tuan}")
def update_week(
    ma_tuan: int,
    payload: WeekUpdateRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyLichTuan",
        {
            "MaTuan": ma_tuan,
            "TenTuan": payload.ten_tuan,
            "TuNgayGio": payload.tu_ngay_gio,
            "DenNgayGio": payload.den_ngay_gio,
            "LoaiTuan": payload.loai_tuan,
            "GhiChu": payload.ghi_chu,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
    )
    return rows[0] if rows else {"MaTuan": ma_tuan, "ThongBao": "Đã cập nhật tuần công tác."}


@router.post("/error-catalog")
def create_error_catalog_item(
    payload: ErrorCatalogCreateRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    # Truyền @MaLoi=None, @CapLoi=None khi thêm mới để SQL Server tự sinh mã & gán cấp lỗi
    rows = exec_sp_write(
        "sp_QuanLyDanhMucLoi",
        {
            "HanhDong": "Them",
            "MaLoi": None,
            "TenLoi": payload.ten_loi,
            "NhomLoi": payload.nhom_loi,
            "CapLoi": None,
            "DiemTru": payload.diem_tru,
            "LaLoiLon": 1 if payload.la_loi_lon else 0,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã ban hành lỗi mới."}


@router.put("/error-catalog/{ma_loi}")
def update_error_catalog_item(
    ma_loi: str,
    payload: ErrorCatalogUpdateRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    la_loi_lon_bit = None if payload.la_loi_lon is None else (1 if payload.la_loi_lon else 0)
    rows = exec_sp_write(
        "sp_QuanLyDanhMucLoi",
        {
            "HanhDong": "Sua",
            "MaLoi": ma_loi,
            "TenLoi": payload.ten_loi,
            "NhomLoi": payload.nhom_loi,
            "CapLoi": payload.cap_loi,
            "DiemTru": payload.diem_tru,
            "LaLoiLon": la_loi_lon_bit,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"MaLoi": ma_loi, "ThongBao": "Đã cập nhật danh mục lỗi."}


@router.delete("/error-catalog/{ma_loi}")
def delete_error_catalog_item(
    ma_loi: str,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyDanhMucLoi",
        {
            "HanhDong": "Xoa",
            "MaLoi": ma_loi,
            "TenLoi": None,
            "NhomLoi": None,
            "CapLoi": None,
            "DiemTru": None,
            "LaLoiLon": None,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"MaLoi": ma_loi, "ThongBao": "Đã xóa mã lỗi."}


@router.post("/sync-calendar")
def sync_system_calendar(
    ngay_hien_tai: Optional[date] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_date = ngay_hien_tai or user.ngay_lam_viec_date
    exec_sp_write("sp_DongBoLichHeThong", {"NgayHienTai": target_date})
    return {
        "NgayHienTai": target_date.isoformat(),
        "message": f"Đã đồng bộ lịch tuần và cờ trực ban ngày {target_date.isoformat()}.",
    }
