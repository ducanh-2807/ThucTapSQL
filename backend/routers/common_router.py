from __future__ import annotations

from datetime import date
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, Query

from backend.auth import UserSession, apply_role_ceilings, get_current_user
from backend.db import exec_sp_read

router = APIRouter(prefix="/api", tags=["Danh mục & Bộ lọc chung"])


@router.get("/system/today")
def get_system_today(
    ngay_hien_tai: Optional[date] = Query(default=None),
) -> Dict[str, Any]:
    rows = exec_sp_read(
        "sp_Web_LayThongTinNgayHienTai",
        {"NgayHienTai": ngay_hien_tai},
    )
    return rows[0] if rows else {}


@router.get("/weeks")
def list_weeks(
    ngay_hien_tai: Optional[date] = Query(default=None),
    loai_tuan: Optional[str] = Query(default=None),
    chi_lay_tu_tuan_hien_tai: bool = Query(default=False),
    tu_khoa: Optional[str] = Query(default=None),
    _: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    return exec_sp_read(
        "sp_Web_LayDanhSachTuan",
        {
            "NgayHienTai": ngay_hien_tai,
            "LoaiTuan": loai_tuan,
            "ChiLayTuTuanHienTai": 1 if chi_lay_tu_tuan_hien_tai else 0,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/companies")
def list_companies(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_tuan: Optional[int] = Query(default=None),
    trang_thai_cam: Optional[bool] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    trang_thai_cam_bit = (
        None if trang_thai_cam is None else (1 if trang_thai_cam else 0)
    )
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        as_duty=as_duty,
    )
    return exec_sp_read(
        "sp_Web_LayDanhSachDaiDoi",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaTuan": ma_tuan,
            "VaiTroXem": user.VaiTroThucTe,
            "TrangThaiCam": trang_thai_cam_bit,
            "TuKhoa": tu_khoa,
            "NgayHienTai": None,
        },
    )


@router.get("/classes")
def list_classes(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        as_duty=as_duty,
        allow_company_classes=True,
        allow_active_duty=True,
    )
    return exec_sp_read(
        "sp_Web_LayDanhSachLop",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/rooms")
def list_rooms(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    chi_lay_phong_ghep: Optional[bool] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    phong_ghep_bit = (
        None if chi_lay_phong_ghep is None else (1 if chi_lay_phong_ghep else 0)
    )
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        as_duty=as_duty,
        allow_active_duty=True,
    )
    return exec_sp_read(
        "sp_Web_LayDanhSachPhong",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "ChiLayPhongGhep": phong_ghep_bit,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/students")
def list_students(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    trang_thai: Optional[str] = Query(default=None),
    chi_lay_vang_mat: bool = Query(default=False),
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
        allow_active_duty=True,
    )
    return exec_sp_read(
        "sp_Web_LayQuanSoHocVien",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "TrangThai": trang_thai,
            "ChiLayVangMat": 1 if chi_lay_vang_mat else 0,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/students/summary")
def get_students_summary(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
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
    rows = exec_sp_read(
        "sp_Web_LayTongHopQuanSo",
        {
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
        },
    )
    return (
        rows[0]
        if rows
        else {
            "TongQuanSo": 0,
            "SoCoMat": 0,
            "SoVangMat": 0,
            "SoTranhThu": 0,
            "SoDiVien": 0,
            "SoCongTac": 0,
            "SoNghiPhep": 0,
        }
    )


@router.get("/error-catalog")
def list_error_catalog(
    nhom_loi: Optional[str] = Query(default=None),
    bao_gom_nvcn00: bool = Query(default=False),
    la_loi_lon: Optional[bool] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    _: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    la_loi_lon_bit = None if la_loi_lon is None else (1 if la_loi_lon else 0)
    return exec_sp_read(
        "sp_Web_LayDanhMucLoi",
        {
            "NhomLoi": nhom_loi,
            "BaoGomNVCN00": 1 if bao_gom_nvcn00 else 0,
            "LaLoiLon": la_loi_lon_bit,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/duty-officers")
def list_duty_officers(
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    _: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    return exec_sp_read(
        "sp_Web_LayDanhSachCanBoTrucTD",
        {
            "MaDaiDoi": ma_dai_doi,
            "DsMaDaiDoi": ds_ma_dai_doi,
            "TuKhoa": tu_khoa,
        },
    )


@router.get("/bans/history")
def list_ban_history_alias(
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
