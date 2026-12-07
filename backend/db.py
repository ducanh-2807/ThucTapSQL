from __future__ import annotations

import re
from datetime import date, datetime, time
from decimal import Decimal
from typing import Any, Dict, Iterable, List, Optional, Sequence, Tuple, Union

import pyodbc
from fastapi import HTTPException

from backend.config import settings


def clean_sql_error(exc: Exception) -> str:
    """Trích gọn thông báo lỗi tiếng Việt từ pyodbc, loại bỏ prefix ODBC/SQL Server."""
    raw = ""
    args = getattr(exc, "args", ())
    if len(args) > 1 and isinstance(args[1], str):
        raw = args[1]
    elif args:
        raw = str(args[0])
    else:
        raw = str(exc)

    msg = raw.strip()
    if "[SQL Server]" in msg:
        parts = [p.strip() for p in msg.split("[SQL Server]") if p.strip()]
        msg = parts[-1] if parts else msg

    # Loại bỏ các tiền tố dạng [Microsoft][ODBC Driver ...][42000]
    msg = re.sub(r"^(?:\s*\[[^\]]+\]\s*)+", "", msg)
    # Loại bỏ hậu tố mã lỗi SQL và tên hàm ODBC ở cuối chuỗi: (50067) (SQLExecDirectW)
    msg = re.sub(
        r"\s*\(\d+\)\s*(?:\([A-Za-z0-9_]+\))?\s*$",
        "",
        msg,
    )
    msg = re.sub(r"\s*\(SQL[A-Za-z0-9_]+\)\s*$", "", msg)
    msg = msg.strip()
    return msg or "Lỗi thao tác cơ sở dữ liệu."


def _build_conn_str(driver: str) -> str:
    parts = [
        f"DRIVER={{{driver}}}",
        f"SERVER={settings.sql_server}",
        f"DATABASE={settings.sql_database}",
        "Trusted_Connection=yes",
    ]
    if "18" in driver:
        parts.append("TrustServerCertificate=yes")
    return ";".join(parts) + ";"


def _is_driver_missing_error(exc: pyodbc.Error) -> bool:
    text = str(exc)
    return (
        "IM002" in text
        or "Data source name not found" in text
        or "Specified driver could not be loaded" in text
    )


def get_connection(autocommit: bool = False) -> pyodbc.Connection:
    """Mở kết nối SQL Server bằng Windows Authentication (ưu tiên Driver 17, fallback Driver 18)."""
    installed = set(pyodbc.drivers())
    primary = settings.odbc_driver
    fallback = settings.odbc_fallback_driver

    candidate_drivers: List[str] = []
    if primary in installed or not installed:
        candidate_drivers.append(primary)
    if fallback not in candidate_drivers and (fallback in installed or not installed):
        candidate_drivers.append(fallback)
    if not candidate_drivers:
        candidate_drivers = [primary, fallback]

    last_exc: Optional[Exception] = None
    for idx, driver in enumerate(candidate_drivers):
        try:
            return pyodbc.connect(_build_conn_str(driver), autocommit=autocommit, timeout=10)
        except pyodbc.Error as exc:
            last_exc = exc
            if idx < len(candidate_drivers) - 1 and _is_driver_missing_error(exc):
                continue
            break

    raise HTTPException(
        status_code=503,
        detail=f"Không thể kết nối SQL Server ({settings.sql_server}/{settings.sql_database}): {clean_sql_error(last_exc or Exception('Connection error'))}",
    )


def _normalize_param(value: Any) -> Any:
    if isinstance(value, datetime):
        return value.replace(tzinfo=None, microsecond=0)
    if isinstance(value, time):
        return value.replace(tzinfo=None, microsecond=0)
    return value


def _serialize_value(value: Any) -> Any:
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, (datetime, date, time)):
        return value.isoformat()
    return value


def _build_exec_sql(
    sp_name: str, params: Optional[Dict[str, Any]] = None
) -> Tuple[str, List[Any]]:
    if not re.fullmatch(r"[A-Za-z0-9_]+", sp_name):
        raise ValueError(f"Tên Stored Procedure không hợp lệ: {sp_name}")

    if not params:
        return f"EXEC [dbo].[{sp_name}];", []

    assignments: List[str] = []
    values: List[Any] = []
    for key, val in params.items():
        if not re.fullmatch(r"[A-Za-z0-9_]+", key):
            raise ValueError(f"Tên tham số không hợp lệ: {key}")
        assignments.append(f"@{key} = ?")
        values.append(_normalize_param(val))

    return f"EXEC [dbo].[{sp_name}] {', '.join(assignments)};", values


def _cursor_fetchall_dicts(cursor: pyodbc.Cursor) -> List[Dict[str, Any]]:
    rows: List[Dict[str, Any]] = []
    while True:
        if cursor.description is not None:
            columns = [col[0] for col in cursor.description]
            rows = [
                {col: _serialize_value(val) for col, val in zip(columns, row)}
                for row in cursor.fetchall()
            ]
            while cursor.nextset():
                pass
            return rows
        if not cursor.nextset():
            return rows


def set_session_context(
    cursor: pyodbc.Cursor,
    vai_tro: Optional[str],
    nguoi_thao_tac: Optional[str],
    ngay_kip_truc: Optional[Union[date, datetime, str]],
) -> None:
    """Gọi sp_set_session_context cho 03 khóa VaiTroThaoTac, NguoiThaoTac, NgayKipTruc."""
    if isinstance(ngay_kip_truc, datetime):
        ngay_str: Optional[str] = ngay_kip_truc.date().isoformat()
    elif isinstance(ngay_kip_truc, date):
        ngay_str = ngay_kip_truc.isoformat()
    else:
        ngay_str = str(ngay_kip_truc) if ngay_kip_truc else None

    cursor.execute(
        "EXEC sys.sp_set_session_context @key = N'VaiTroThaoTac', @value = ?;",
        (vai_tro,),
    )
    cursor.execute(
        "EXEC sys.sp_set_session_context @key = N'NguoiThaoTac', @value = ?;",
        (nguoi_thao_tac,),
    )
    cursor.execute(
        "EXEC sys.sp_set_session_context @key = N'NgayKipTruc', @value = ?;",
        (ngay_str,),
    )


def exec_sp_read(
    sp_name: str,
    params: Optional[Dict[str, Any]] = None,
) -> List[Dict[str, Any]]:
    """Thực thi Stored Procedure đọc dữ liệu (100% qua EXEC dbo.sp_...)."""
    sql, values = _build_exec_sql(sp_name, params)
    conn = get_connection(autocommit=True)
    cursor = conn.cursor()
    try:
        cursor.execute(sql, values)
        return _cursor_fetchall_dicts(cursor)
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=clean_sql_error(exc)) from exc
    finally:
        try:
            cursor.close()
        finally:
            conn.close()


def exec_sp_write(
    sp_name: str,
    params: Optional[Dict[str, Any]] = None,
    session_ctx: Optional[
        Tuple[Optional[str], Optional[str], Optional[Union[date, datetime, str]]]
    ] = None,
) -> List[Dict[str, Any]]:
    """Thực thi 1 Stored Procedure ghi dữ liệu trong giao dịch an toàn."""
    sql, values = _build_exec_sql(sp_name, params)
    conn = get_connection(autocommit=False)
    cursor = conn.cursor()
    try:
        if session_ctx is not None:
            set_session_context(cursor, *session_ctx)
        cursor.execute(sql, values)
        result = _cursor_fetchall_dicts(cursor)
        conn.commit()
        return result
    except pyodbc.Error as exc:
        try:
            conn.rollback()
        except pyodbc.Error:
            pass
        raise HTTPException(status_code=400, detail=clean_sql_error(exc)) from exc
    finally:
        try:
            cursor.close()
        finally:
            conn.close()


def exec_batch_transaction(
    operations: Sequence[Tuple[str, Optional[Dict[str, Any]]]],
    session_ctx: Optional[
        Tuple[Optional[str], Optional[str], Optional[Union[date, datetime, str]]]
    ] = None,
) -> List[List[Dict[str, Any]]]:
    """
    Thực thi lô nhiều Stored Procedure theo nguyên tắc All-or-Nothing (autocommit=False).
    Nếu bất kỳ lệnh nào bị SQL Server THROW lỗi -> ROLLBACK toàn bộ lô và trả HTTP 400.
    """
    if not operations:
        return []

    conn = get_connection(autocommit=False)
    cursor = conn.cursor()
    results: List[List[Dict[str, Any]]] = []
    try:
        if session_ctx is not None:
            set_session_context(cursor, *session_ctx)

        for sp_name, params in operations:
            sql, values = _build_exec_sql(sp_name, params)
            cursor.execute(sql, values)
            results.append(_cursor_fetchall_dicts(cursor))

        conn.commit()
        return results
    except pyodbc.Error as exc:
        try:
            conn.rollback()
        except pyodbc.Error:
            pass
        raise HTTPException(status_code=400, detail=clean_sql_error(exc)) from exc
    finally:
        try:
            cursor.close()
        finally:
            conn.close()
