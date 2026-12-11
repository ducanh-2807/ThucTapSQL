from __future__ import annotations

from datetime import date
from typing import Any, Dict, List, Literal, Optional

from fastapi import APIRouter, Body, Depends, HTTPException, Query, status
from pydantic import AliasChoices, BaseModel, Field

from backend.auth import UserSession, apply_role_ceilings, get_current_user
from backend.db import exec_sp_read, exec_sp_write

router = APIRouter(prefix="/api", tags=["Thống kê thi đua, Đánh giá & Lịch trực ban"])


class SyncStatsRequest(BaseModel):
    ma_tuan: int = Field(
        ...,
        validation_alias=AliasChoices("ma_tuan", "MaTuan"),
    )


class DutyScheduleManageRequest(BaseModel):
    hanh_dong: Literal["Them", "Sua", "Xoa"] = Field(
        default="Them",
        validation_alias=AliasChoices("hanh_dong", "HanhDong"),
    )
    ngay_truc: date = Field(
        ...,
        validation_alias=AliasChoices("ngay_truc", "NgayTruc"),
    )
    cap_truc: Literal["DaiDoi", "TieuDoan"] = Field(
        ...,
        validation_alias=AliasChoices("cap_truc", "CapTruc"),
    )
    ma_dai_doi: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices("ma_dai_doi", "MaDaiDoi"),
    )
    ma_hv: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices("ma_hv", "MaHV"),
    )
    ma_cb: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices("ma_cb", "MaCB"),
    )
    ngay_hien_tai: Optional[date] = Field(
        default=None,
        validation_alias=AliasChoices("ngay_hien_tai", "NgayHienTai"),
    )


@router.get("/stats/company-ranking")
@router.get("/rankings/companies")
def get_company_ranking(
    ma_tuan: int = Query(...),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    _: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    effective_ds = ds_ma_dai_doi or (ma_dai_doi.strip() if isinstance(ma_dai_doi, str) and ma_dai_doi.strip() else None)
    return exec_sp_read(
        "sp_Web_LayBangXepHangDaiDoi",
        {
            "MaTuan": ma_tuan,
            "DsMaDaiDoi": effective_ds,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/stats/class-ranking")
@router.get("/rankings/classes")
def get_class_ranking(
    ma_tuan: int = Query(...),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ds_ma_lcn=ds_ma_lcn,
        as_duty=as_duty,
        allow_company_classes=True,
    )
    return exec_sp_read(
        "sp_Web_LayBangXepHangLop",
        {
            "MaTuan": ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "TuKhoa": tu_khoa,
        },
    )


@router.post("/stats/sync")
def sync_weekly_stats(
    ma_tuan: Optional[int] = Query(default=None),
    payload: Optional[SyncStatsRequest] = Body(default=None),
    _: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    target_week = payload.ma_tuan if payload is not None else ma_tuan
    if target_week is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng cung cấp @MaTuan để đồng bộ thống kê.",
        )
    exec_sp_write("sp_CapNhatThongKeTuan", {"MaTuan": target_week})
    return {
        "MaTuan": target_week,
        "message": f"Đã đồng bộ thống kê thi đua Tuần {target_week}.",
    }


@router.get("/stats/leave-evaluation")
@router.get("/evaluations")
def get_leave_evaluation(
    ma_tuan: int = Query(...),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    bi_cam: Optional[bool] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    bi_cam_bit = None if bi_cam is None else (1 if bi_cam else 0)
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        as_duty=as_duty,
    )
    return exec_sp_read(
        "sp_TongHopDanhGiaTranhThuTuan",
        {
            "MaTuan": ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "BiCam": bi_cam_bit,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/stats/warnings")
@router.get("/warnings")
def get_weekly_warnings(
    ma_tuan: int = Query(...),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    muc_canh_bao: Optional[int] = Query(default=None, ge=1, le=4),
    tu_muc_canh_bao: Optional[int] = Query(default=None, ge=1, le=4),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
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
        as_duty=as_duty,
    )
    return exec_sp_read(
        "sp_CanhBaoViPhamTuan",
        {
            "MaTuan": ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "MucCanhBao": muc_canh_bao,
            "TuMucCanhBao": tu_muc_canh_bao,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/duty-schedule")
def get_duty_schedule(
    cap_truc: Literal["DaiDoi", "TieuDoan"] = Query(...),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    tu_ngay: Optional[date] = Query(default=None),
    den_ngay: Optional[date] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    ngay_hien_tai: Optional[date] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    if cap_truc == "DaiDoi":
        scoped = apply_role_ceilings(
            user,
            ma_dai_doi=ma_dai_doi,
            ds_ma_dai_doi=ds_ma_dai_doi,
            ds_ma_lcn=ds_ma_lcn,
            as_duty=as_duty,
            allow_company_classes=True,
        )
        eff_dd = scoped["ma_dai_doi"]
        eff_ds_dd = scoped["ds_ma_dai_doi"]
        eff_ds_lcn = scoped["ds_ma_lcn"]
    else:
        eff_dd = ma_dai_doi
        eff_ds_dd = ds_ma_dai_doi
        eff_ds_lcn = ds_ma_lcn
    return exec_sp_read(
        "sp_Web_LayLichTrucBan",
        {
            "CapTruc": cap_truc,
            "MaDaiDoi": eff_dd,
            "DsMaDaiDoi": eff_ds_dd,
            "DsMaLCN": eff_ds_lcn,
            "TuNgay": tu_ngay,
            "DenNgay": den_ngay,
            "TuKhoa": tu_khoa,
            "NgayHienTai": ngay_hien_tai,
        },
    )


@router.post("/duty-schedule")
@router.put("/duty-schedule")
def manage_duty_schedule(
    payload: DutyScheduleManageRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyLichTrucBan",
        {
            "HanhDong": payload.hanh_dong,
            "NgayTruc": payload.ngay_truc,
            "CapTruc": payload.cap_truc,
            "MaDaiDoi": payload.ma_dai_doi,
            "MaHV": payload.ma_hv,
            "MaCB": payload.ma_cb,
            "NguoiPhanCong": user.actor_id,
            "NgayHienTai": payload.ngay_hien_tai,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã cập nhật lịch trực ban."}


@router.delete("/duty-schedule")
def delete_duty_schedule(
    ngay_truc: date = Query(...),
    cap_truc: Literal["DaiDoi", "TieuDoan"] = Query(...),
    ma_dai_doi: Optional[str] = Query(default=None),
    ngay_hien_tai: Optional[date] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    rows = exec_sp_write(
        "sp_QuanLyLichTrucBan",
        {
            "HanhDong": "Xoa",
            "NgayTruc": ngay_truc,
            "CapTruc": cap_truc,
            "MaDaiDoi": ma_dai_doi,
            "MaHV": None,
            "MaCB": None,
            "NguoiPhanCong": user.actor_id,
            "NgayHienTai": ngay_hien_tai,
        },
    )
    return rows[0] if rows else {"ThongBao": "Đã xóa ca trực ban."}
