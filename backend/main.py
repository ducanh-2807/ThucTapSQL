from __future__ import annotations

import sys
from pathlib import Path
from typing import Dict

_PROJECT_ROOT = str(Path(__file__).resolve().parent.parent)
if _PROJECT_ROOT not in sys.path:
    sys.path.insert(0, _PROJECT_ROOT)

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from backend.config import BASE_DIR, settings
from backend.routers import (
    auth_router,
    common_router,
    daidoi_router,
    hoso_router,
    noivu_router,
    thongke_router,
    tieudoan_router,
)

app = FastAPI(
    title="Hệ thống Quản lý Rèn luyện Kỷ luật & Nội vụ Học viên",
    version="1.0.0",
    description="Backend FastAPI 100% Stored Procedure (0 dòng SQL viết tay) kết nối SQL Server qua Windows Authentication.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth_router.router)
app.include_router(common_router.router)
app.include_router(hoso_router.router)
app.include_router(noivu_router.router)
app.include_router(daidoi_router.router)
app.include_router(thongke_router.router)
app.include_router(tieudoan_router.router)


@app.get("/api/health", tags=["Hệ thống"])
def health_check() -> Dict[str, str]:
    return {
        "status": "ok",
        "database": settings.sql_database,
        "server": settings.sql_server,
    }


static_dir: Path = BASE_DIR / "static"
if static_dir.is_dir():
    assets_dir = static_dir / "assets"
    if assets_dir.is_dir():
        app.mount("/assets", StaticFiles(directory=str(assets_dir)), name="assets")

    @app.get("/{full_path:path}", include_in_schema=False)
    def serve_frontend_spa(full_path: str) -> FileResponse:
        if full_path.startswith("api/") or full_path == "api":
            raise HTTPException(status_code=404, detail="API endpoint không tồn tại.")

        static_root = static_dir.resolve()
        if full_path:
            candidate = (static_root / full_path).resolve()
            if candidate.is_file() and static_root in candidate.parents:
                return FileResponse(candidate)

        index_file = static_root / "index.html"
        if index_file.is_file():
            return FileResponse(index_file)

        raise HTTPException(status_code=404, detail="Không tìm thấy tài nguyên tĩnh.")
