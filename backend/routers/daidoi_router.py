from __future__ import annotations

from typing import Any, Dict, List, Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import AliasChoices, BaseModel, Field

from backend.auth import UserSession, apply_role_ceilings, get_current_user
from backend.db import exec_batch_transaction, exec_sp_read, exec_sp_write

router = APIRouter(prefix="/api/company", tags=["Quân số, Tham số & Cấm Đại đội"])


class SingleAttendanceRequest(BaseModel):
    ma_hv: str = Field(
        ...,
        min_length=1,
        max_length=9,
        validation_alias=AliasChoices("ma_hv", "MaHV"),
    )
    trang_thai: str = Field(
        ...,
        min_length=1,
        max_length=20,
        validation_alias=AliasChoices("trang_thai", "TrangThai"),
    )


class BatchAttendanceRequest(BaseModel):
    hv_ids: List[str] = Field(
        default_factory=list,
        validation_alias=AliasChoices("hv_ids", "MaHVs"),
    )
    trang_thai: Optional[str] = Field(
        default=None,
        max_length=20,
        validation_alias=AliasChoices("trang_thai", "TrangThai"),
    )
    updates: List[SingleAttendanceRequest] = Field(default_factory=list)


class CompanyConfigRequest(BaseModel):
    ma_dai_doi: Optional[str] = Field(
        default=None,
        max_length=7,
        validation_alias=AliasChoices("ma_dai_doi", "MaDaiDoi"),
    )
    he_so_diem: Optional[float] = Field(
        default=None,
        validation_alias=AliasChoices("he_so_diem", "HeSoDiem"),
    )
    nguong_diem_cam: Optional[float] = Field(
        default=None,
        validation_alias=AliasChoices("nguong_diem_cam", "NguongDiemCam"),
    )


class CompanyBanRequest(BaseModel):
    ma_dai_doi: Optional[str] = Field(
        default=None,
        max_length=7,
        validation_alias=AliasChoices("ma_dai_doi", "MaDaiDoi"),
    )
    ma_tuan: int = Field(
        ...,
        validation_alias=AliasChoices("ma_tuan", "MaTuan"),
    )
    hanh_dong: Literal["Bat", "Go"] = Field(
        ...,
        validation_alias=AliasChoices("hanh_dong", "HanhDong"),
    )
    ly_do: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ly_do", "LyDo"),
    )


class BatchCompanyBanRequest(BaseModel):
    dai_doi_ids: List[str] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("dai_doi_ids", "MaDaiDois"),
    )
    ma_tuan: int = Field(
        ...,
        validation_alias=AliasChoices("ma_tuan", "MaTuan"),
    )
    hanh_dong: Literal["Bat", "Go"] = Field(
        ...,
        validation_alias=AliasChoices("hanh_dong", "HanhDong"),
    )
    ly_do: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ly_do", "LyDo"),
    )


@router.put("/attendance/single")
def update_single_attendance(
    payload: SingleAttendanceRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_CapNhatQuanSoHocVien",
        {
            "MaHV": payload.ma_hv.strip(),
            "TrangThai": payload.trang_thai.strip(),
            "DatMacDinhCaDaiDoi": 0,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã cập nhật trạng thái quân số."}


@router.put("/attendance/batch")
def batch_update_attendance(
    payload: BatchAttendanceRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    items: List[SingleAttendanceRequest] = list(payload.updates)
    if not items and payload.hv_ids:
        if not payload.trang_thai:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Vui lòng chọn trạng thái quân số cần áp dụng hàng loạt.",
            )
        for ma_hv in dict.fromkeys([hv.strip() for hv in payload.hv_ids if hv.strip()]):
            items.append(
                SingleAttendanceRequest(
                    ma_hv=ma_hv, trang_thai=payload.trang_thai.strip()
                )
            )

    if not items:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một học viên để cập nhật quân số.",
        )

    operations = [
        (
            "sp_CapNhatQuanSoHocVien",
            {
                "MaHV": item.ma_hv.strip(),
                "TrangThai": item.trang_thai.strip(),
                "DatMacDinhCaDaiDoi": 0,
                "NguoiThaoTac": user.actor_id,
            },
        )
        for item in items
    ]
    exec_batch_transaction(operations)
    return {
        "count": len(operations),
        "message": f"Đã cập nhật trạng thái quân số cho {len(operations)} học viên.",
    }


@router.post("/attendance/reset-all")
def reset_all_attendance(
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_CapNhatQuanSoHocVien",
        {
            "MaHV": None,
            "TrangThai": None,
            "DatMacDinhCaDaiDoi": 1,
            "NguoiThaoTac": user.actor_id,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã đặt toàn bộ quân số về trạng thái Có mặt."}


@router.put("/config")
def update_company_config(
    payload: CompanyConfigRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_dd = payload.ma_dai_doi or user.MaDaiDoi
    if not target_dd:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chỉ định mã Đại đội cần cấu hình.",
        )
    rows = exec_sp_write(
        "sp_CauHinhThamSoDaiDoi",
        {
            "MaDaiDoi": target_dd,
            "HeSoDiem": payload.he_so_diem,
            "NguongDiemCam": payload.nguong_diem_cam,
            "NguoiCapNhat": user.actor_id,
        },
    )
    return rows[0] if rows else {"MaDaiDoi": target_dd}


@router.post("/bans")
def manage_company_ban(
    payload: CompanyBanRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_dd = payload.ma_dai_doi or user.MaDaiDoi
    if not target_dd:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chỉ định mã Đại đội.",
        )
    rows = exec_sp_write(
        "sp_QuanLyCamTranhThuDaiDoi",
        {
            "MaDaiDoi": target_dd,
            "MaTuan": payload.ma_tuan,
            "HanhDong": payload.hanh_dong,
            "LyDo": payload.ly_do,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã cập nhật lệnh cấm Đại đội."}


@router.post("/bans/batch")
def batch_manage_company_bans(
    payload: BatchCompanyBanRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    dd_ids = list(dict.fromkeys([dd.strip() for dd in payload.dai_doi_ids if dd.strip()]))
    if not dd_ids:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một Đại đội.",
        )
    operations = [
        (
            "sp_QuanLyCamTranhThuDaiDoi",
            {
                "MaDaiDoi": dd,
                "MaTuan": payload.ma_tuan,
                "HanhDong": payload.hanh_dong,
                "LyDo": payload.ly_do,
                "NguoiThaoTac": user.actor_id,
                "NgayHienTai": None,
            },
        )
        for dd in dd_ids
    ]
    results = exec_batch_transaction(operations)
    items = [res[0] for res in results if res]
    action_label = "ban hành lệnh cấm" if payload.hanh_dong == "Bat" else "gỡ lệnh cấm"
    return {
        "count": len(dd_ids),
        "items": items,
        "message": f"Đã {action_label} cho {len(dd_ids)} Đại đội.",
    }


@router.get("/bans/history")
def list_company_ban_history(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_tuan: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        as_duty=as_duty,
    )
    return exec_sp_read(
        "sp_Web_LayLichSuCamTranhThu",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaTuan": ma_tuan,
            "DsMaTuan": ds_ma_tuan,
            "TuKhoa": tu_khoa,
            "VaiTroXem": user.VaiTroThucTe,
            "NgayHienTai": None,
        },
    )
