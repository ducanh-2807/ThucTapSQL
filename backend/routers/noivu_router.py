from __future__ import annotations

from datetime import date, datetime
from typing import Any, Dict, List, Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import AliasChoices, BaseModel, Field

from backend.auth import (
    UserSession,
    apply_role_ceilings,
    get_current_user,
    resolve_view_role,
)
from backend.db import exec_batch_transaction, exec_sp_read, exec_sp_write

router = APIRouter(prefix="/api/violations", tags=["Chấm nội vụ & Nhật ký kíp trực"])


class BatchPersonalViolationRequest(BaseModel):
    hv_ids: List[str] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("hv_ids", "MaHVs"),
    )
    loi_ids: List[str] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("loi_ids", "MaLois"),
    )
    ma_tuan: Optional[int] = Field(
        default=None,
        validation_alias=AliasChoices("ma_tuan", "MaTuan"),
    )
    cap_cham: Literal["DaiDoi", "TieuDoan"] = Field(
        ...,
        validation_alias=AliasChoices("cap_cham", "CapCham"),
    )
    thoi_gian: Optional[datetime] = Field(
        default=None,
        validation_alias=AliasChoices("thoi_gian", "ThoiGian"),
    )
    diem_tru_ap_dung: Optional[float] = Field(
        default=None,
        gt=0,
        validation_alias=AliasChoices("diem_tru_ap_dung", "DiemTruApDung"),
    )
    ghi_chu: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ghi_chu", "GhiChu"),
    )


class BatchRoomViolationRequest(BaseModel):
    phong_ids: List[str] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("phong_ids", "MaPhongs"),
    )
    loi_ids: List[str] = Field(
        ...,
        min_length=1,
        validation_alias=AliasChoices("loi_ids", "MaLois"),
    )
    ma_tuan: Optional[int] = Field(
        default=None,
        validation_alias=AliasChoices("ma_tuan", "MaTuan"),
    )
    cap_cham: Literal["DaiDoi", "TieuDoan"] = Field(
        ...,
        validation_alias=AliasChoices("cap_cham", "CapCham"),
    )
    thoi_gian: Optional[datetime] = Field(
        default=None,
        validation_alias=AliasChoices("thoi_gian", "ThoiGian"),
    )
    diem_tru_ap_dung: Optional[float] = Field(
        default=None,
        gt=0,
        validation_alias=AliasChoices("diem_tru_ap_dung", "DiemTruApDung"),
    )


class UpdateViolationRequest(BaseModel):
    ma_hv_moi: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices("ma_hv_moi", "MaHVMoi"),
    )
    ma_loi_moi: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices("ma_loi_moi", "MaLoiMoi"),
    )
    ghi_chu_moi: Optional[str] = Field(
        default=None,
        max_length=200,
        validation_alias=AliasChoices("ghi_chu_moi", "GhiChuMoi"),
    )
    cap_cham: Optional[Literal["DaiDoi", "TieuDoan"]] = Field(
        default=None,
        validation_alias=AliasChoices("cap_cham", "CapCham"),
    )


class BatchDeleteViolationItem(BaseModel):
    loai_bang: Literal["CaNhan", "Phong"] = Field(
        ...,
        validation_alias=AliasChoices("loai_bang", "LoaiBang"),
    )
    ma_ban_ghi: int = Field(
        ...,
        validation_alias=AliasChoices("ma_ban_ghi", "MaBanGhi"),
    )


class BatchDeleteViolationRequest(BaseModel):
    loai_bang: Optional[Literal["CaNhan", "Phong"]] = Field(
        default=None,
        validation_alias=AliasChoices("loai_bang", "LoaiBang"),
    )
    ids: List[int] = Field(
        default_factory=list,
        validation_alias=AliasChoices("ids", "ma_ban_ghis"),
    )
    items: List[BatchDeleteViolationItem] = Field(default_factory=list)
    cap_cham: Optional[Literal["DaiDoi", "TieuDoan"]] = Field(
        default=None,
        validation_alias=AliasChoices("cap_cham", "CapCham"),
    )


def _default_record_time(user: UserSession) -> datetime:
    now_time = datetime.now().time().replace(microsecond=0)
    return datetime.combine(user.ngay_lam_viec_date, now_time)


@router.post("/personal/batch")
def batch_record_personal_violations(
    payload: BatchPersonalViolationRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    hv_list = list(dict.fromkeys([hv.strip() for hv in payload.hv_ids if hv.strip()]))
    loi_list = list(dict.fromkeys([loi.strip() for loi in payload.loi_ids if loi.strip()]))
    if not hv_list or not loi_list:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một học viên và một mã lỗi.",
        )

    thoi_gian = payload.thoi_gian
    operations = [
        (
            "sp_GhiNhanViPhamCaNhan",
            {
                "MaHV": ma_hv,
                "MaLoi": ma_loi,
                "MaTuan": payload.ma_tuan,
                "ThoiGian": thoi_gian,
                "CapCham": payload.cap_cham,
                "DiemTruApDung": payload.diem_tru_ap_dung,
                "NguoiGhiNhan": user.actor_id,
                "GhiChu": payload.ghi_chu,
            },
        )
        for ma_hv in hv_list
        for ma_loi in loi_list
    ]

    session_ctx = (
        resolve_view_role(user, payload.cap_cham, as_duty=True),
        user.actor_id,
        None,
    )
    results = exec_batch_transaction(operations, session_ctx=session_ctx)
    created = [res[0] for res in results if res]
    return {
        "count": len(operations),
        "items": created,
        "message": f"Đã ghi nhận {len(operations)} lượt vi phạm cá nhân ({len(hv_list)} học viên × {len(loi_list)} lỗi).",
    }


@router.post("/room/batch")
@router.post("/rooms/batch")
def batch_record_room_violations(
    payload: BatchRoomViolationRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    phong_list = list(dict.fromkeys([p.strip() for p in payload.phong_ids if p.strip()]))
    loi_list = list(dict.fromkeys([loi.strip() for loi in payload.loi_ids if loi.strip()]))
    if not phong_list or not loi_list:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một phòng và một mã lỗi phòng.",
        )

    thoi_gian = payload.thoi_gian
    operations = [
        (
            "sp_GhiNhanViPhamPhong",
            {
                "MaPhong": ma_phong,
                "MaLoi": ma_loi,
                "MaTuan": payload.ma_tuan,
                "ThoiGian": thoi_gian,
                "CapCham": payload.cap_cham,
                "DiemTruApDung": payload.diem_tru_ap_dung,
                "NguoiGhiNhan": user.actor_id,
            },
        )
        for ma_phong in phong_list
        for ma_loi in loi_list
    ]

    session_ctx = (
        resolve_view_role(user, payload.cap_cham, as_duty=True),
        user.actor_id,
        None,
    )
    results = exec_batch_transaction(operations, session_ctx=session_ctx)
    created = [res[0] for res in results if res]
    return {
        "count": len(operations),
        "items": created,
        "message": f"Đã ghi nhận {len(operations)} lượt lỗi nội vụ phòng ({len(phong_list)} phòng × {len(loi_list)} lỗi).",
    }


@router.put("/{loai_bang}/{ma_ban_ghi}")
def update_violation(
    loai_bang: Literal["CaNhan", "Phong"],
    ma_ban_ghi: int,
    payload: UpdateViolationRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    session_ctx = (
        resolve_view_role(user, payload.cap_cham, as_duty=True),
        user.actor_id,
        None,
    )
    rows = exec_sp_write(
        "sp_SuaViPhamTrongKipTruc",
        {
            "LoaiBang": loai_bang,
            "MaBanGhi": ma_ban_ghi,
            "MaHVMoi": payload.ma_hv_moi,
            "MaLoiMoi": payload.ma_loi_moi,
            "GhiChuMoi": payload.ghi_chu_moi,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
        session_ctx=session_ctx,
    )
    return rows[0] if rows else {"ThongBao": "Đã cập nhật bản ghi vi phạm."}


@router.delete("/{loai_bang}/{ma_ban_ghi}")
def delete_violation(
    loai_bang: Literal["CaNhan", "Phong"],
    ma_ban_ghi: int,
    cap_cham: Optional[Literal["DaiDoi", "TieuDoan"]] = Query(default=None),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    session_ctx = (
        resolve_view_role(user, cap_cham, as_duty=True),
        user.actor_id,
        None,
    )
    rows = exec_sp_write(
        "sp_XoaViPhamTrongKipTruc",
        {
            "LoaiBang": loai_bang,
            "MaBanGhi": ma_ban_ghi,
            "NguoiThaoTac": user.actor_id,
            "NgayHienTai": None,
        },
        session_ctx=session_ctx,
    )
    return rows[0] if rows else {"ThongBao": "Đã xóa bản ghi vi phạm."}


@router.post("/batch-delete")
def batch_delete_violations(
    payload: BatchDeleteViolationRequest,
    user: UserSession = Depends(get_current_user),
) -> Dict[str, Any]:
    targets: List[BatchDeleteViolationItem] = list(payload.items)
    if payload.loai_bang and payload.ids:
        for record_id in payload.ids:
            targets.append(
                BatchDeleteViolationItem(
                    loai_bang=payload.loai_bang, ma_ban_ghi=record_id
                )
            )

    if not targets:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vui lòng chọn ít nhất một bản ghi vi phạm để xóa.",
        )

    # Loại bỏ trùng lặp giữ nguyên thứ tự
    seen = set()
    unique_targets: List[BatchDeleteViolationItem] = []
    for item in targets:
        key = (item.loai_bang, item.ma_ban_ghi)
        if key not in seen:
            seen.add(key)
            unique_targets.append(item)

    operations = [
        (
            "sp_XoaViPhamTrongKipTruc",
            {
                "LoaiBang": item.loai_bang,
                "MaBanGhi": item.ma_ban_ghi,
                "NguoiThaoTac": user.actor_id,
                "NgayHienTai": None,
            },
        )
        for item in unique_targets
    ]
    session_ctx = (
        resolve_view_role(user, payload.cap_cham, as_duty=True),
        user.actor_id,
        None,
    )
    exec_batch_transaction(operations, session_ctx=session_ctx)
    return {
        "count": len(unique_targets),
        "message": f"Đã xóa {len(unique_targets)} bản ghi vi phạm trong kíp trực.",
    }


@router.get("/personal")
def list_personal_violations(
    ma_tuan: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    ma_hv: Optional[str] = Query(default=None),
    cap_cham: Optional[str] = Query(default=None),
    nhom_loi: Optional[str] = Query(default=None),
    nguoi_ghi_nhan: Optional[str] = Query(default=None),
    ngay_ghi_nhan: Optional[date] = Query(default=None),
    chi_lay_loi_goc: bool = Query(default=False),
    tu_khoa: Optional[str] = Query(default=None),
    chi_cua_toi: bool = Query(default=False),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    effective_as_duty = as_duty or chi_cua_toi
    effective_recorder = user.actor_id if chi_cua_toi else nguoi_ghi_nhan
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        ma_hv=ma_hv,
        as_duty=effective_as_duty,
        cap_cham=cap_cham,
        lock_self_student=(user.VaiTroThucTe == "HocVien" and not effective_as_duty and not user.CapTrucBanHomNay),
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
            "NguoiGhiNhan": effective_recorder,
            "NgayGhiNhan": ngay_ghi_nhan,
            "ChiLayLoiGoc": 1 if chi_lay_loi_goc else 0,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": resolve_view_role(user, cap_cham, as_duty=effective_as_duty),
            "NgayHienTai": None,
        },
    )


@router.get("/room")
@router.get("/rooms")
def list_room_violations(
    ma_tuan: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    cap_cham: Optional[str] = Query(default=None),
    nguoi_ghi_nhan: Optional[str] = Query(default=None),
    ngay_ghi_nhan: Optional[date] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    chi_cua_toi: bool = Query(default=False),
    as_duty: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    effective_as_duty = as_duty or chi_cua_toi
    effective_recorder = user.actor_id if chi_cua_toi else nguoi_ghi_nhan
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        as_duty=effective_as_duty,
        cap_cham=cap_cham,
    )
    return exec_sp_read(
        "sp_Web_LayChiTietViPhamPhong",
        {
            "MaTuan": ma_tuan,
            "DsMaTuan": ds_ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "CapCham": cap_cham,
            "NguoiGhiNhan": effective_recorder,
            "NgayGhiNhan": ngay_ghi_nhan,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": resolve_view_role(user, cap_cham, as_duty=effective_as_duty),
            "NgayHienTai": None,
        },
    )


@router.get("/duty-log")
def get_duty_log(
    ma_tuan: Optional[int] = Query(default=None),
    ds_ma_tuan: Optional[str] = Query(default=None),
    ma_dai_doi: Optional[str] = Query(default=None),
    ds_ma_dai_doi: Optional[str] = Query(default=None),
    ma_lcn: Optional[str] = Query(default=None),
    ds_ma_lcn: Optional[str] = Query(default=None),
    ma_phong: Optional[str] = Query(default=None),
    ds_ma_phong: Optional[str] = Query(default=None),
    cap_cham: Optional[str] = Query(default=None),
    ngay_ghi_nhan: Optional[date] = Query(default=None),
    tu_khoa: Optional[str] = Query(default=None),
    chi_cua_toi: bool = Query(default=False),
    user: UserSession = Depends(get_current_user),
) -> Dict[str, List[Dict[str, Any]]]:
    effective_recorder = user.actor_id if chi_cua_toi else None
    effective_role = resolve_view_role(user, cap_cham, as_duty=True)
    scoped = apply_role_ceilings(
        user,
        ma_dai_doi=ma_dai_doi,
        ds_ma_dai_doi=ds_ma_dai_doi,
        ma_lcn=ma_lcn,
        ds_ma_lcn=ds_ma_lcn,
        ma_phong=ma_phong,
        ds_ma_phong=ds_ma_phong,
        as_duty=True,
        cap_cham=cap_cham,
    )
    personal = exec_sp_read(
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
            "MaHV": None,
            "CapCham": cap_cham,
            "NhomLoi": None,
            "NguoiGhiNhan": effective_recorder,
            "NgayGhiNhan": ngay_ghi_nhan,
            "ChiLayLoiGoc": 1,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": effective_role,
            "NgayHienTai": None,
        },
    )
    room = exec_sp_read(
        "sp_Web_LayChiTietViPhamPhong",
        {
            "MaTuan": ma_tuan,
            "DsMaTuan": ds_ma_tuan,
            "MaDaiDoi": scoped["ma_dai_doi"],
            "DsMaDaiDoi": scoped["ds_ma_dai_doi"],
            "MaLCN": scoped["ma_lcn"],
            "DsMaLCN": scoped["ds_ma_lcn"],
            "MaPhong": scoped["ma_phong"],
            "DsMaPhong": scoped["ds_ma_phong"],
            "CapCham": cap_cham,
            "NguoiGhiNhan": effective_recorder,
            "NgayGhiNhan": ngay_ghi_nhan,
            "TuKhoa": tu_khoa,
            "NguoiXem": user.actor_id,
            "VaiTroXem": effective_role,
            "NgayHienTai": None,
        },
    )
    return {"personal": personal, "room": room}
