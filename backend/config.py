from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path
from typing import List


def _load_env_file(env_path: Path) -> None:
    """Load key=value pairs from .env without requiring external dependencies."""
    if not env_path.is_file():
        return
    try:
        from dotenv import load_dotenv  # type: ignore

        load_dotenv(dotenv_path=env_path, override=False)
        return
    except ImportError:
        pass

    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip()
        if (value.startswith('"') and value.endswith('"')) or (
            value.startswith("'") and value.endswith("'")
        ):
            value = value[1:-1]
        if key and key not in os.environ:
            os.environ[key] = value


BASE_DIR = Path(__file__).resolve().parent
_load_env_file(BASE_DIR / ".env")
_load_env_file(BASE_DIR.parent / ".env")


def _parse_cors_origins(raw: str) -> List[str]:
    items = [item.strip() for item in raw.split(",") if item.strip()]
    return items or ["http://localhost:5173"]


@dataclass(frozen=True)
class Settings:
    sql_server: str = os.getenv("SQL_SERVER", r"localhost")
    sql_database: str = os.getenv("SQL_DATABASE", "QuanLyRenLuyenNoiVu")
    odbc_driver: str = os.getenv("ODBC_DRIVER", "ODBC Driver 17 for SQL Server")
    odbc_fallback_driver: str = os.getenv(
        "ODBC_FALLBACK_DRIVER", "ODBC Driver 18 for SQL Server"
    )
    jwt_secret: str = os.getenv(
        "JWT_SECRET", "qlrl-noivu-dev-secret-key-change-in-production"
    )
    jwt_expire_minutes: int = int(os.getenv("JWT_EXPIRE_MINUTES", "720"))
    cookie_name: str = os.getenv("AUTH_COOKIE_NAME", "qlrl_access_token")
    cookie_secure: bool = os.getenv("COOKIE_SECURE", "false").lower() == "true"
    cors_origins: List[str] = field(
        default_factory=lambda: _parse_cors_origins(
            os.getenv("CORS_ORIGINS", "http://localhost:5173,http://127.0.0.1:5173")
        )
    )


settings = Settings()
