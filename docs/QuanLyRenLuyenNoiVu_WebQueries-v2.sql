/* =========================================================================
   LỚP TRUY VẤN ĐỌC & LỌC DỮ LIỆU 100% TẠI SQL SERVER (WEB READ LAYER — V2)
   Tệp: QuanLyRenLuyenNoiVu_WebQueries-v2.sql
   Đề tài: HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT, NỘI VỤ VÀ ĐÁNH GIÁ ĐIỀU KIỆN TRANH THỦ CỦA HỌC VIÊN
   Cơ sở dữ liệu: QuanLyRenLuyenNoiVu (Microsoft SQL Server)
   Điều kiện tiên quyết: Đã chạy Bai1-v2, Bai2-v3, Bai3-v2, Bai4 (và SeedData_Full-v2 nếu dùng bản full).

   NÂNG CẤP V2 (TRIỆT TIÊU 100% BỘ LỌC TRÊN FRONTEND & PYTHON):
   - Mọi ô tìm kiếm (@TuKhoa), bộ lọc đơn vị (@MaDaiDoi, @MaLCN, @MaPhong), bộ lọc trạng thái
     (@TrangThai, @TrangThaiCam, @BiCam, @MucCanhBao, @CapCham, @NhomLoi, @LaLoiLon, @ChiLayHieuLuc,
     @ChiLayPhongGhep, @LoaiNguoiDung) đều được xử lý hoàn toàn bằng mệnh đề WHERE trong SQL Server.
   - Bổ sung tham số lọc tùy chọn (= NULL, tương thích ngược 100% với Bài 3) cho 02 Cursor:
     + sp_TongHopDanhGiaTranhThuTuan: thêm @BiCam, @TuKhoa
     + sp_CanhBaoViPhamTuan: thêm @MucCanhBao, @TuKhoa
   - Frontend React và Backend FastAPI chỉ truyền tham số lọc xuống SQL Server, KHÔNG tự dùng
     .filter() trên mảng để lọc hay tìm kiếm dữ liệu.
   ========================================================================= */

USE [QuanLyRenLuyenNoiVu];
GO

/* =========================================================================
   NHÓM 1: DANH MỤC NGỮ CẢNH VÀ BỘ LỌC ĐƠN VỊ (SP 01 – SP 04)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 1. sp_Web_LayDanhSachTuan: Danh sách tuần công tác (hỗ trợ lọc @LoaiTuan & @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachTuan]
    @NgayHienTai date          = NULL,
    @LoaiTuan    varchar(15)   = NULL, -- 'BinhThuong' | 'CamTranhThu'
    @TuKhoa      nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    DECLARE @MaTuanHienTai int = (
        SELECT TOP 1 MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
          AND @NgayHienTai <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC
    );

    IF @MaTuanHienTai IS NULL
        SELECT TOP 1 @MaTuanHienTai = MaTuan FROM [dbo].[LichTuan] ORDER BY MaTuan DESC;

    SELECT
        lt.MaTuan,
        lt.TenTuan,
        lt.TuNgayGio,
        lt.DenNgayGio,
        lt.LoaiTuan,
        CASE WHEN lt.LoaiTuan = 'CamTranhThu' THEN N'Cấm tranh thủ toàn Tiểu đoàn' ELSE N'Bình thường' END AS TenLoaiTuan,
        ISNULL(lt.GhiChu, N'') AS GhiChu,
        CASE WHEN lt.MaTuan = @MaTuanHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS LaTuanHienTai
    FROM [dbo].[LichTuan] lt
    WHERE (@LoaiTuan IS NULL OR lt.LoaiTuan = @LoaiTuan)
      AND (
          @TuKhoa IS NULL
          OR lt.TenTuan LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(lt.GhiChu, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY lt.MaTuan DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 2. sp_Web_LayDanhSachDaiDoi: Lọc Đại đội theo @MaDaiDoi, @TrangThaiCam & @TuKhoa tại SQL
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachDaiDoi]
    @MaDaiDoi     varchar(7)    = NULL,
    @MaTuan       int           = NULL,
    @VaiTroXem    nvarchar(50)  = NULL,
    @TrangThaiCam bit           = NULL, -- 1 = Đang bị cấm riêng | 0 = Không bị cấm riêng
    @TuKhoa       nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        dd.MaDaiDoi,
        dd.TenDaiDoi,
        dd.MaTieuDoan,
        td.TenTieuDoan,
        dd.HeSoDiemCapTieuDoan,
        dd.NguongDiemCamTranhThu,
        ISNULL(qs.TongQuanSo, 0) AS TongQuanSo,
        ISNULL(qs.SoCoMat, 0)    AS SoCoMat,
        ISNULL(qs.SoVangMat, 0)  AS SoVangMat,
        CASE WHEN cdd.MaCamDD IS NOT NULL THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS DangBiCamRieng,
        ISNULL(cdd.LyDo, N'') AS LyDoCamRieng,
        cdd.NgayCapNhat       AS NgayCapNhatCam,
        cb.CapQuanLy          AS CapBanHanhCam,
        CASE
            WHEN cb.CapQuanLy = 'TieuDoan' THEN N'Thủ trưởng Tiểu đoàn'
            WHEN cb.CapQuanLy = 'DaiDoi'   THEN N'Chỉ huy Đại đội'
            ELSE NULL
        END AS TenCapBanHanhCam,
        CASE
            WHEN cb.MaCB IS NOT NULL THEN cb.CapBac + N' ' + cb.HoTen + N' (' + cb.ChucVu + N')'
            ELSE NULL
        END AS TenNguoiCam,
        CASE
            WHEN cdd.MaCamDD IS NULL THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND cb.CapQuanLy = 'DaiDoi' THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheGoCam,
        CASE
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND (cdd.MaCamDD IS NULL OR cb.CapQuanLy = 'DaiDoi') THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheBatCam
    FROM [dbo].[DaiDoi] dd
    INNER JOIN [dbo].[TieuDoan] td ON dd.MaTieuDoan = td.MaTieuDoan
    OUTER APPLY (
        SELECT
            COUNT(hv.MaHV) AS TongQuanSo,
            SUM(CASE WHEN hv.TrangThai = N'Có mặt'  THEN 1 ELSE 0 END) AS SoCoMat,
            SUM(CASE WHEN hv.TrangThai <> N'Có mặt' THEN 1 ELSE 0 END) AS SoVangMat
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE l.MaDaiDoi = dd.MaDaiDoi
    ) qs
    LEFT JOIN [dbo].[CamTranhThuDaiDoi] cdd
        ON cdd.MaDaiDoi = dd.MaDaiDoi AND @MaTuan IS NOT NULL AND cdd.MaTuan = @MaTuan
    LEFT JOIN [dbo].[CanBo] cb
        ON cdd.NguoiCam = cb.MaCB
    WHERE (@MaDaiDoi IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
      AND (
          @TrangThaiCam IS NULL
          OR (@TrangThaiCam = 1 AND cdd.MaCamDD IS NOT NULL)
          OR (@TrangThaiCam = 0 AND cdd.MaCamDD IS NULL)
      )
      AND (
          @TuKhoa IS NULL
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(cdd.LyDo, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY dd.MaDaiDoi;
END;
GO

-- -------------------------------------------------------------------------
-- 3. sp_Web_LayDanhSachLop: Danh sách Lớp chuyên ngành (lọc @MaDaiDoi, @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachLop]
    @MaDaiDoi varchar(7)    = NULL,
    @TuKhoa   nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        l.MaLCN,
        l.TenLCN,
        l.MaDaiDoi,
        dd.TenDaiDoi,
        l.MaLopTruong,
        ISNULL(lt.HoTen, N'Chưa chỉ định') AS TenLopTruong,
        COUNT(hv.MaHV) AS QuanSo,
        SUM(CASE WHEN hv.TrangThai = N'Có mặt'  THEN 1 ELSE 0 END) AS SoCoMat,
        SUM(CASE WHEN hv.TrangThai <> N'Có mặt' THEN 1 ELSE 0 END) AS SoVangMat
    FROM [dbo].[LopChuyenNganh] l
    INNER JOIN [dbo].[DaiDoi] dd  ON l.MaDaiDoi    = dd.MaDaiDoi
    LEFT  JOIN [dbo].[HocVien] lt ON l.MaLopTruong = lt.MaHV
    LEFT  JOIN [dbo].[HocVien] hv ON l.MaLCN       = hv.MaLCN
    WHERE (@MaDaiDoi IS NULL OR l.MaDaiDoi = @MaDaiDoi)
      AND (
          @TuKhoa IS NULL
          OR l.TenLCN LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(lt.HoTen, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    GROUP BY l.MaLCN, l.TenLCN, l.MaDaiDoi, dd.TenDaiDoi, l.MaLopTruong, lt.HoTen
    ORDER BY l.MaDaiDoi, l.TenLCN;
END;
GO

-- -------------------------------------------------------------------------
-- 4. sp_Web_LayDanhSachPhong: Danh sách Phòng ở (lọc @MaDaiDoi, @ChiLayPhongGhep, @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachPhong]
    @MaDaiDoi        varchar(7)    = NULL,
    @ChiLayPhongGhep bit           = NULL, -- 1 = Chỉ phòng ghép | 0 = Chỉ phòng đơn | NULL = Tất cả
    @TuKhoa          nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        p.MaPhong,
        p.TenPhong,
        p.MaDaiDoi,
        dd.TenDaiDoi,
        p.SucChua,
        COUNT(hv.MaHV)                                             AS TongQuanSo,
        SUM(CASE WHEN hv.TrangThai = N'Có mặt'  THEN 1 ELSE 0 END) AS SoCoMat,
        SUM(CASE WHEN hv.TrangThai <> N'Có mặt' THEN 1 ELSE 0 END) AS SoVangMat,
        COUNT(DISTINCT hv.MaLCN)                                   AS SoLopGhep,
        CASE WHEN COUNT(DISTINCT hv.MaLCN) > 1 THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS LaPhongGhep
    FROM [dbo].[PhongO] p
    INNER JOIN [dbo].[DaiDoi] dd  ON p.MaDaiDoi = dd.MaDaiDoi
    LEFT  JOIN [dbo].[HocVien] hv ON p.MaPhong  = hv.MaPhong
    WHERE (@MaDaiDoi IS NULL OR p.MaDaiDoi = @MaDaiDoi)
      AND (
          @TuKhoa IS NULL
          OR p.TenPhong   LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          OR EXISTS (
              SELECT 1 FROM [dbo].[HocVien] hv2
              WHERE hv2.MaPhong = p.MaPhong
                AND (hv2.HoTen LIKE N'%' + @TuKhoa + N'%' OR hv2.MaHV LIKE '%' + @TuKhoa + '%')
          )
      )
    GROUP BY p.MaPhong, p.TenPhong, p.MaDaiDoi, dd.TenDaiDoi, p.SucChua
    HAVING (
        @ChiLayPhongGhep IS NULL
        OR (@ChiLayPhongGhep = 1 AND COUNT(DISTINCT hv.MaLCN) > 1)
        OR (@ChiLayPhongGhep = 0 AND COUNT(DISTINCT hv.MaLCN) <= 1)
    )
    ORDER BY p.MaDaiDoi, p.MaPhong;
END;
GO


/* =========================================================================
   NHÓM 2: QUÂN SỐ VÀ HỒ SƠ CÁ NHÂN (SP 05 – SP 07)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 5. sp_Web_LayQuanSoHocVien: Lọc học viên theo ĐĐ/Lớp/Phòng/Trạng thái/Vắng mặt/Từ khóa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayQuanSoHocVien]
    @MaDaiDoi      varchar(7)    = NULL,
    @MaLCN         varchar(10)   = NULL,
    @MaPhong       varchar(5)    = NULL,
    @TrangThai     nvarchar(20)  = NULL,
    @ChiLayVangMat bit           = 0,    -- 1 = Chỉ lấy 4 trạng thái vắng mặt
    @TuKhoa        nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        hv.MaHV,
        hv.HoTen,
        hv.CapBac,
        hv.SoDienThoai,
        hv.TrangThai,
        CASE WHEN hv.TrangThai = N'Có mặt' THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS DangCoMat,
        hv.LaLopTruong,
        hv.LaTrucBanDaiDoi,
        CASE
            WHEN hv.LaLopTruong = 1 AND hv.LaTrucBanDaiDoi = 1 THEN N'Lớp trưởng • Trực ban Đại đội'
            WHEN hv.LaLopTruong = 1                            THEN N'Lớp trưởng'
            WHEN hv.LaTrucBanDaiDoi = 1                        THEN N'Trực ban Đại đội'
            ELSE N'Học viên'
        END AS VaiTroHienThi,
        l.MaLCN,
        l.TenLCN,
        p.MaPhong,
        p.TenPhong,
        dd.MaDaiDoi,
        dd.TenDaiDoi
    FROM [dbo].[HocVien] hv
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
    INNER JOIN [dbo].[PhongO] p         ON hv.MaPhong = p.MaPhong
    INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
    WHERE (@MaDaiDoi      IS NULL OR dd.MaDaiDoi  = @MaDaiDoi)
      AND (@MaLCN         IS NULL OR l.MaLCN      = @MaLCN)
      AND (@MaPhong       IS NULL OR p.MaPhong    = @MaPhong)
      AND (@TrangThai     IS NULL OR hv.TrangThai = @TrangThai)
      AND (@ChiLayVangMat = 0     OR hv.TrangThai <> N'Có mặt')
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen     LIKE N'%' + @TuKhoa + N'%'
          OR hv.MaHV      LIKE '%'  + @TuKhoa + '%'
          OR p.TenPhong   LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN     LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY dd.MaDaiDoi, l.TenLCN, hv.HoTen, hv.MaHV;
END;
GO

-- -------------------------------------------------------------------------
-- 6. sp_Web_LayTongHopQuanSo: Thẻ KPI quân số (hỗ trợ lọc theo @MaDaiDoi, @MaLCN, @MaPhong)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayTongHopQuanSo]
    @MaDaiDoi varchar(7)  = NULL,
    @MaLCN    varchar(10) = NULL,
    @MaPhong  varchar(5)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        COUNT(hv.MaHV)                                                          AS TongQuanSo,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Có mặt'    THEN 1 ELSE 0 END), 0) AS SoCoMat,
        ISNULL(SUM(CASE WHEN hv.TrangThai <> N'Có mặt'   THEN 1 ELSE 0 END), 0) AS SoVangMat,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Tranh thủ' THEN 1 ELSE 0 END), 0) AS SoTranhThu,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Đi viện'   THEN 1 ELSE 0 END), 0) AS SoDiVien,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Công tác'  THEN 1 ELSE 0 END), 0) AS SoCongTac,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Nghỉ phép' THEN 1 ELSE 0 END), 0) AS SoNghiPhep
    FROM [dbo].[HocVien] hv
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
    WHERE (@MaDaiDoi IS NULL OR l.MaDaiDoi = @MaDaiDoi)
      AND (@MaLCN    IS NULL OR hv.MaLCN   = @MaLCN)
      AND (@MaPhong  IS NULL OR hv.MaPhong = @MaPhong);
END;
GO

-- -------------------------------------------------------------------------
-- 7. sp_Web_LayHoSoTuanHocVien: Tổng quan tuần của 1 học viên
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayHoSoTuanHocVien]
    @MaHV   varchar(9),
    @MaTuan int
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        v.MaTuan,
        v.TenTuan,
        v.LoaiTuan,
        CASE WHEN v.LoaiTuan = 'CamTranhThu' THEN N'Cấm tranh thủ toàn Tiểu đoàn' ELSE N'Bình thường' END AS TenLoaiTuan,
        v.MaDaiDoi,
        v.TenDaiDoi,
        v.MaLCN,
        v.TenLCN,
        v.TenPhong,
        v.MaHV,
        v.HoTen,
        v.CapBac,
        v.TrangThai,
        v.SoLoiTrongTuan,
        v.TongDiemTruTuan,
        v.HeSoNoiBoDaiDoi,
        v.NguongDiemCamTranhThu,
        CAST(
            CASE
                WHEN v.NguongDiemCamTranhThu > 0
                THEN (v.TongDiemTruTuan * 100.0) / v.NguongDiemCamTranhThu
                ELSE 0
            END AS decimal(6,2)
        ) AS TyLeSoVoiNguong,
        v.BiCamToanTieuDoan,
        v.BiCamRiengDaiDoi,
        v.BiAnPhatCam,
        v.CoLoiLonTrongTuan,
        v.VuotNguongDiem,
        CASE WHEN v.KetQuaDanhGia = N'Bị cấm' THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS BiCam,
        v.KetQuaDanhGia,
        v.LyDoCam
    FROM [dbo].[vw_DanhGiaDieuKienTranhThuTuan] v
    WHERE v.MaHV   = @MaHV
      AND v.MaTuan = @MaTuan;
END;
GO


/* =========================================================================
   NHÓM 3: CHI TIẾT VI PHẠM VÀ NHẬT KÝ KÍP TRỰC (SP 08 – SP 09)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 8. sp_Web_LayChiTietViPhamCaNhan: Lọc đầy đủ tại SQL (thêm @MaPhong, @NhomLoi, @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayChiTietViPhamCaNhan]
    @MaTuan       int           = NULL,
    @MaDaiDoi     varchar(7)    = NULL,
    @MaLCN        varchar(10)   = NULL,
    @MaPhong      varchar(5)    = NULL,
    @MaHV         varchar(9)    = NULL,
    @CapCham      varchar(8)    = NULL,
    @NhomLoi      varchar(20)   = NULL, -- 'ViPham' | 'NoiVuCaNhan'
    @NguoiGhiNhan varchar(10)   = NULL,
    @NgayGhiNhan  date          = NULL,
    @ChiLayLoiGoc bit           = 0,
    @TuKhoa       nvarchar(100) = NULL,
    @NguoiXem     varchar(10)   = NULL,
    @VaiTroXem    nvarchar(50)  = NULL,
    @NgayHienTai  date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        vp.MaVP,
        vp.MaTuan,
        lt.TenTuan,
        vp.ThoiGianViPham,
        vp.MaHV,
        hv.HoTen,
        l.MaLCN,
        l.TenLCN,
        p.MaPhong,
        p.TenPhong,
        dd.MaDaiDoi,
        dd.TenDaiDoi,
        vp.MaLoi,
        dm.TenLoi,
        dm.NhomLoi,
        CASE
            WHEN dm.NhomLoi = 'ViPham'      THEN N'Kỷ luật'
            WHEN dm.NhomLoi = 'NoiVuCaNhan' THEN N'Nội vụ cá nhân'
            ELSE N'Nội vụ phòng'
        END AS TenNhomLoi,
        dm.LaLoiLon,
        vp.CapCham,
        CASE WHEN vp.CapCham = 'TieuDoan' THEN N'Cấp Tiểu đoàn' ELSE N'Cấp Đại đội' END AS TenCapCham,
        vp.DiemTruApDung       AS DiemTruGoc,
        dd.HeSoDiemCapTieuDoan AS HeSoNoiBoDaiDoi,
        CAST(
            CASE WHEN vp.CapCham = 'TieuDoan' THEN vp.DiemTruApDung * dd.HeSoDiemCapTieuDoan
                 ELSE vp.DiemTruApDung END
        AS decimal(8,2)) AS DiemTruQuyDoi,
        vp.MaVPPGoc,
        CASE WHEN vp.MaVPPGoc IS NOT NULL OR vp.MaLoi = 'NVCN00' THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS LaLoiLienDoi,
        vp.NguoiGhiNhan,
        COALESCE(cbGhi.CapBac + N' ' + cbGhi.HoTen, hvGhi.HoTen, vp.NguoiGhiNhan) AS TenNguoiGhiNhan,
        ISNULL(vp.GhiChu, N'') AS GhiChu,
        CASE WHEN EXISTS (SELECT 1 FROM [dbo].[AnPhatCam] ap WHERE ap.MaVP = vp.MaVP)
             THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS DaGanAnPhat,
        CASE
            WHEN vp.MaVPPGoc IS NOT NULL OR vp.MaLoi = 'NVCN00' THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' AND vp.CapCham = 'TieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND vp.CapCham = 'DaiDoi' THEN CAST(1 AS bit)
            WHEN @VaiTroXem IN (N'TrucBanDaiDoi', N'TrucBanTieuDoan')
                 AND vp.NguoiGhiNhan = @NguoiXem
                 AND CAST(vp.ThoiGianViPham AS date) = @NgayHienTai
                 AND (
                     (@VaiTroXem = N'TrucBanDaiDoi'   AND vp.CapCham = 'DaiDoi')
                     OR (@VaiTroXem = N'TrucBanTieuDoan' AND vp.CapCham = 'TieuDoan')
                 )
                 THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheSua,
        CASE
            WHEN vp.MaVPPGoc IS NOT NULL OR vp.MaLoi = 'NVCN00' THEN CAST(0 AS bit)
            WHEN EXISTS (SELECT 1 FROM [dbo].[AnPhatCam] ap WHERE ap.MaVP = vp.MaVP) THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' AND vp.CapCham = 'TieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND vp.CapCham = 'DaiDoi' THEN CAST(1 AS bit)
            WHEN @VaiTroXem IN (N'TrucBanDaiDoi', N'TrucBanTieuDoan')
                 AND vp.NguoiGhiNhan = @NguoiXem
                 AND CAST(vp.ThoiGianViPham AS date) = @NgayHienTai
                 AND (
                     (@VaiTroXem = N'TrucBanDaiDoi'   AND vp.CapCham = 'DaiDoi')
                     OR (@VaiTroXem = N'TrucBanTieuDoan' AND vp.CapCham = 'TieuDoan')
                 )
                 THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheXoa
    FROM [dbo].[ViPhamCaNhan] vp
    INNER JOIN [dbo].[HocVien] hv       ON vp.MaHV    = hv.MaHV
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
    INNER JOIN [dbo].[PhongO] p         ON hv.MaPhong = p.MaPhong
    INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
    INNER JOIN [dbo].[DanhMucLoi] dm    ON vp.MaLoi   = dm.MaLoi
    INNER JOIN [dbo].[LichTuan] lt      ON vp.MaTuan  = lt.MaTuan
    LEFT  JOIN [dbo].[CanBo] cbGhi      ON vp.NguoiGhiNhan = cbGhi.MaCB
    LEFT  JOIN [dbo].[HocVien] hvGhi    ON vp.NguoiGhiNhan = hvGhi.MaHV
    WHERE (@MaTuan       IS NULL OR vp.MaTuan       = @MaTuan)
      AND (@MaDaiDoi     IS NULL OR dd.MaDaiDoi     = @MaDaiDoi)
      AND (@MaLCN        IS NULL OR l.MaLCN         = @MaLCN)
      AND (@MaPhong      IS NULL OR p.MaPhong       = @MaPhong)
      AND (@MaHV         IS NULL OR vp.MaHV         = @MaHV)
      AND (@CapCham      IS NULL OR vp.CapCham      = @CapCham)
      AND (@NhomLoi      IS NULL OR dm.NhomLoi      = @NhomLoi)
      AND (@NguoiGhiNhan IS NULL OR vp.NguoiGhiNhan = @NguoiGhiNhan)
      AND (@NgayGhiNhan  IS NULL OR CAST(vp.ThoiGianViPham AS date) = @NgayGhiNhan)
      AND (@ChiLayLoiGoc = 0     OR (vp.MaVPPGoc IS NULL AND vp.MaLoi <> 'NVCN00'))
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen  LIKE N'%' + @TuKhoa + N'%'
          OR hv.MaHV   LIKE '%'  + @TuKhoa + '%'
          OR dm.TenLoi LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN  LIKE N'%' + @TuKhoa + N'%'
          OR p.TenPhong LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(vp.GhiChu, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY vp.ThoiGianViPham DESC, vp.MaVP DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 9. sp_Web_LayChiTietViPhamPhong: Lọc lỗi nội vụ phòng tại SQL (thêm @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayChiTietViPhamPhong]
    @MaTuan       int           = NULL,
    @MaDaiDoi     varchar(7)    = NULL,
    @MaPhong      varchar(5)    = NULL,
    @CapCham      varchar(8)    = NULL,
    @NguoiGhiNhan varchar(10)   = NULL,
    @NgayGhiNhan  date          = NULL,
    @TuKhoa       nvarchar(100) = NULL,
    @NguoiXem     varchar(10)   = NULL,
    @VaiTroXem    nvarchar(50)  = NULL,
    @NgayHienTai  date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        vpp.MaVPP,
        vpp.MaTuan,
        lt.TenTuan,
        vpp.ThoiGianCham,
        vpp.MaPhong,
        p.TenPhong,
        p.MaDaiDoi,
        dd.TenDaiDoi,
        vpp.MaLoi,
        dm.TenLoi,
        vpp.CapCham,
        CASE WHEN vpp.CapCham = 'TieuDoan' THEN N'Cấp Tiểu đoàn' ELSE N'Cấp Đại đội' END AS TenCapCham,
        vpp.DiemTruApDung,
        vpp.NguoiGhiNhan,
        COALESCE(cbGhi.CapBac + N' ' + cbGhi.HoTen, hvGhi.HoTen, vpp.NguoiGhiNhan) AS TenNguoiGhiNhan,
        ISNULL(ld.SoHocVienLienDoi, 0) AS SoHocVienLienDoi,
        CASE WHEN EXISTS (
            SELECT 1 FROM [dbo].[AnPhatCam] ap
            INNER JOIN [dbo].[ViPhamCaNhan] vp ON ap.MaVP = vp.MaVP
            WHERE vp.MaVPPGoc = vpp.MaVPP
        ) THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS CoLienDoiGanAnPhat,
        CASE
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' AND vpp.CapCham = 'TieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi'      AND vpp.CapCham = 'DaiDoi'   THEN CAST(1 AS bit)
            WHEN @VaiTroXem IN (N'TrucBanDaiDoi', N'TrucBanTieuDoan')
                 AND vpp.NguoiGhiNhan = @NguoiXem
                 AND CAST(vpp.ThoiGianCham AS date) = @NgayHienTai
                 AND (
                     (@VaiTroXem = N'TrucBanDaiDoi'   AND vpp.CapCham = 'DaiDoi')
                     OR (@VaiTroXem = N'TrucBanTieuDoan' AND vpp.CapCham = 'TieuDoan')
                 )
                 THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheSua,
        CASE
            WHEN EXISTS (
                SELECT 1 FROM [dbo].[AnPhatCam] ap
                INNER JOIN [dbo].[ViPhamCaNhan] vp ON ap.MaVP = vp.MaVP
                WHERE vp.MaVPPGoc = vpp.MaVPP
            ) THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' AND vpp.CapCham = 'TieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi'      AND vpp.CapCham = 'DaiDoi'   THEN CAST(1 AS bit)
            WHEN @VaiTroXem IN (N'TrucBanDaiDoi', N'TrucBanTieuDoan')
                 AND vpp.NguoiGhiNhan = @NguoiXem
                 AND CAST(vpp.ThoiGianCham AS date) = @NgayHienTai
                 AND (
                     (@VaiTroXem = N'TrucBanDaiDoi'   AND vpp.CapCham = 'DaiDoi')
                     OR (@VaiTroXem = N'TrucBanTieuDoan' AND vpp.CapCham = 'TieuDoan')
                 )
                 THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheXoa
    FROM [dbo].[ViPhamNoiVuPhong] vpp
    INNER JOIN [dbo].[PhongO] p      ON vpp.MaPhong = p.MaPhong
    INNER JOIN [dbo].[DaiDoi] dd     ON p.MaDaiDoi  = dd.MaDaiDoi
    INNER JOIN [dbo].[DanhMucLoi] dm ON vpp.MaLoi   = dm.MaLoi
    INNER JOIN [dbo].[LichTuan] lt   ON vpp.MaTuan  = lt.MaTuan
    LEFT  JOIN [dbo].[CanBo] cbGhi   ON vpp.NguoiGhiNhan = cbGhi.MaCB
    LEFT  JOIN [dbo].[HocVien] hvGhi ON vpp.NguoiGhiNhan = hvGhi.MaHV
    OUTER APPLY (
        SELECT COUNT(*) AS SoHocVienLienDoi
        FROM [dbo].[ViPhamCaNhan] vp
        WHERE vp.MaVPPGoc = vpp.MaVPP
    ) ld
    WHERE (@MaTuan       IS NULL OR vpp.MaTuan       = @MaTuan)
      AND (@MaDaiDoi     IS NULL OR p.MaDaiDoi       = @MaDaiDoi)
      AND (@MaPhong      IS NULL OR vpp.MaPhong      = @MaPhong)
      AND (@CapCham      IS NULL OR vpp.CapCham      = @CapCham)
      AND (@NguoiGhiNhan IS NULL OR vpp.NguoiGhiNhan = @NguoiGhiNhan)
      AND (@NgayGhiNhan  IS NULL OR CAST(vpp.ThoiGianCham AS date) = @NgayGhiNhan)
      AND (
          @TuKhoa IS NULL
          OR p.TenPhong   LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          OR dm.TenLoi    LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY vpp.ThoiGianCham DESC, vpp.MaVPP DESC;
END;
GO


/* =========================================================================
   NHÓM 4: THỐNG KÊ THI ĐUA (SP 10 – SP 11)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 10. sp_Web_LayBangXepHangDaiDoi: Xếp hạng Đại đội (hỗ trợ @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayBangXepHangDaiDoi]
    @MaTuan int,
    @TuKhoa nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    ;WITH BangXH AS (
        SELECT
            tk.MaTuan,
            lt.TenTuan,
            tk.MaDaiDoi,
            dd.TenDaiDoi,
            tk.QuanSoThoiDiem,
            tk.TongDiemTruTapThe,
            tk.TongDiemTruCaNhan,
            tk.TongDiemTru,
            tk.DiemTrungBinh,
            [dbo].[fn_DemSoHocVienDuDieuKien](tk.MaDaiDoi, tk.MaTuan) AS SoHVDuDieuKien,
            RANK() OVER (ORDER BY tk.DiemTrungBinh ASC) AS XepHangToanTieuDoan,
            tk.CapNhatLanCuoi
        FROM [dbo].[ThongKeDaiDoi] tk
        INNER JOIN [dbo].[DaiDoi] dd   ON tk.MaDaiDoi = dd.MaDaiDoi
        INNER JOIN [dbo].[LichTuan] lt ON tk.MaTuan   = lt.MaTuan
        WHERE tk.MaTuan = @MaTuan
    )
    SELECT *
    FROM BangXH
    WHERE (@TuKhoa IS NULL OR TenDaiDoi LIKE N'%' + @TuKhoa + N'%')
    ORDER BY XepHangToanTieuDoan, TenDaiDoi;
END;
GO

-- -------------------------------------------------------------------------
-- 11. sp_Web_LayBangXepHangLop: Xếp hạng nội bộ các Lớp (hỗ trợ @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayBangXepHangLop]
    @MaTuan   int,
    @MaDaiDoi varchar(7)    = NULL,
    @TuKhoa   nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT *
    FROM [dbo].[fn_BangXepHangThiDuaLop](@MaDaiDoi, @MaTuan)
    WHERE (
        @TuKhoa IS NULL
        OR TenLCN    LIKE N'%' + @TuKhoa + N'%'
        OR TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
    )
    ORDER BY MaDaiDoi, XepHangTrongDaiDoi, TenLCN;
END;
GO


/* =========================================================================
   NHÓM 5: LỊCH TRỰC BAN, ÁN PHẠT, LỆNH CẤM, DANH MỤC LỖI & TÀI KHOẢN (SP 12 – SP 17)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 12. sp_Web_LayLichTrucBan: Lịch trực ban 2 cấp (hỗ trợ @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayLichTrucBan]
    @CapTruc     varchar(8),
    @MaDaiDoi    varchar(7)    = NULL,
    @TuNgay      date          = NULL,
    @DenNgay     date          = NULL,
    @TuKhoa      nvarchar(100) = NULL,
    @NgayHienTai date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        ltb.MaLich,
        ltb.NgayTruc,
        ltb.CapTruc,
        CASE WHEN ltb.CapTruc = 'TieuDoan' THEN N'Trực ban Tiểu đoàn' ELSE N'Trực ban Đại đội' END AS TenCapTruc,
        ltb.MaDaiDoi,
        ISNULL(dd.TenDaiDoi, N'Toàn Tiểu đoàn') AS TenDonViTruc,
        ltb.MaHV,
        ltb.MaCB,
        COALESCE(ltb.MaHV, ltb.MaCB) AS MaNguoiTruc,
        COALESCE(hv.HoTen, cbTruc.CapBac + N' ' + cbTruc.HoTen) AS TenNguoiTruc,
        CASE
            WHEN ltb.CapTruc = 'DaiDoi' THEN l.TenLCN
            ELSE ISNULL(ddCB.TenDaiDoi, cbTruc.ChucVu)
        END AS DonViNguoiTruc,
        ltb.NguoiPhanCong,
        cbPC.CapBac + N' ' + cbPC.HoTen + N' (' + cbPC.ChucVu + N')' AS TenNguoiPhanCong,
        CASE WHEN ltb.NgayTruc = @NgayHienTai  THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS LaHomNay,
        CASE WHEN ltb.NgayTruc >= @NgayHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS CoTheChinhSua
    FROM [dbo].[LichTrucBan] ltb
    LEFT JOIN [dbo].[DaiDoi] dd         ON ltb.MaDaiDoi      = dd.MaDaiDoi
    LEFT JOIN [dbo].[HocVien] hv        ON ltb.MaHV          = hv.MaHV
    LEFT JOIN [dbo].[LopChuyenNganh] l  ON hv.MaLCN          = l.MaLCN
    LEFT JOIN [dbo].[CanBo] cbTruc      ON ltb.MaCB          = cbTruc.MaCB
    LEFT JOIN [dbo].[DaiDoi] ddCB       ON cbTruc.MaDaiDoi   = ddCB.MaDaiDoi
    INNER JOIN [dbo].[CanBo] cbPC       ON ltb.NguoiPhanCong = cbPC.MaCB
    WHERE ltb.CapTruc = @CapTruc
      AND (@CapTruc <> 'DaiDoi' OR @MaDaiDoi IS NULL OR ltb.MaDaiDoi = @MaDaiDoi)
      AND (@TuNgay  IS NULL OR ltb.NgayTruc >= @TuNgay)
      AND (@DenNgay IS NULL OR ltb.NgayTruc <= @DenNgay)
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen     LIKE N'%' + @TuKhoa + N'%'
          OR cbTruc.HoTen LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN     LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY ltb.NgayTruc ASC;
END;
GO

-- -------------------------------------------------------------------------
-- 13. sp_Web_LayDanhSachCanBoTrucTD: Danh sách cán bộ trực Tiểu đoàn (lọc @MaDaiDoi & @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachCanBoTrucTD]
    @MaDaiDoi varchar(7)    = NULL,
    @TuKhoa   nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        cb.MaCB,
        cb.HoTen,
        cb.CapBac,
        cb.ChucVu,
        cb.CapQuanLy,
        cb.MaDaiDoi,
        ISNULL(dd.TenDaiDoi, N'Ban Chỉ huy Tiểu đoàn') AS TenDonVi,
        cb.CapBac + N' ' + cb.HoTen + N' – ' + cb.ChucVu
            + CASE WHEN dd.TenDaiDoi IS NOT NULL THEN N' (' + dd.TenDaiDoi + N')' ELSE N'' END AS HienThiDayDu
    FROM [dbo].[CanBo] cb
    LEFT JOIN [dbo].[DaiDoi] dd ON cb.MaDaiDoi = dd.MaDaiDoi
    WHERE NOT (cb.CapQuanLy = 'TieuDoan' AND cb.ChucVu NOT LIKE N'%Trợ lý%')
      AND (@MaDaiDoi IS NULL OR cb.MaDaiDoi = @MaDaiDoi)
      AND (
          @TuKhoa IS NULL
          OR cb.HoTen     LIKE N'%' + @TuKhoa + N'%'
          OR cb.ChucVu    LIKE N'%' + @TuKhoa + N'%'
          OR cb.CapBac    LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY cb.CapQuanLy DESC, cb.MaDaiDoi, cb.HoTen;
END;
GO

-- -------------------------------------------------------------------------
-- 14. sp_Web_LayDanhSachAnPhat: Danh sách án phạt (thêm @TuKhoa lọc tại SQL)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachAnPhat]
    @MaDaiDoi      varchar(7)    = NULL,
    @MaLCN         varchar(10)   = NULL,
    @MaHV          varchar(9)    = NULL,
    @MaTuanHieuLuc int           = NULL,
    @ChiLayHieuLuc bit           = 0,
    @TuKhoa        nvarchar(100) = NULL,
    @NguoiXem      varchar(10)   = NULL,
    @VaiTroXem     nvarchar(50)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        ap.MaAnPhat,
        ap.MaHV,
        hv.HoTen,
        l.MaLCN,
        l.TenLCN,
        dd.MaDaiDoi,
        dd.TenDaiDoi,
        ap.MaVP,
        ISNULL(dm.TenLoi, N'Án phạt độc lập (không gắn lỗi cá nhân)') AS TenLoiGoc,
        ap.TuTuan,
        ltTu.TenTuan AS TenTuTuan,
        ap.SoTuanCam,
        (ap.TuTuan + ap.SoTuanCam - 1) AS DenTuan,
        ISNULL(ltDen.TenTuan, N'Tuần ' + CAST((ap.TuTuan + ap.SoTuanCam - 1) AS nvarchar(10))) AS TenDenTuan,
        ap.LyDo,
        ap.NguoiNhap,
        COALESCE(cbNhap.CapBac + N' ' + cbNhap.HoTen + N' (' + cbNhap.ChucVu + N')',
                 hvNhap.HoTen + N' (Lớp trưởng)', ap.NguoiNhap) AS TenNguoiNhap,
        CASE WHEN cbNhap.MaCB IS NOT NULL THEN N'Chỉ huy Đại đội' ELSE N'Lớp trưởng' END AS CapNguoiNhap,
        ap.NgayNhap,
        CASE
            WHEN @MaTuanHieuLuc IS NOT NULL
                 AND @MaTuanHieuLuc >= ap.TuTuan
                 AND @MaTuanHieuLuc < (ap.TuTuan + ap.SoTuanCam)
            THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS DangHieuLuc,
        CASE
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'LopTruong' AND ap.NguoiNhap = @NguoiXem THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheSua,
        CASE
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'LopTruong' AND ap.NguoiNhap = @NguoiXem THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheXoa
    FROM [dbo].[AnPhatCam] ap
    INNER JOIN [dbo].[HocVien] hv       ON ap.MaHV    = hv.MaHV
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
    INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
    INNER JOIN [dbo].[LichTuan] ltTu    ON ap.TuTuan  = ltTu.MaTuan
    LEFT  JOIN [dbo].[LichTuan] ltDen   ON (ap.TuTuan + ap.SoTuanCam - 1) = ltDen.MaTuan
    LEFT  JOIN [dbo].[ViPhamCaNhan] vp  ON ap.MaVP    = vp.MaVP
    LEFT  JOIN [dbo].[DanhMucLoi] dm    ON vp.MaLoi   = dm.MaLoi
    LEFT  JOIN [dbo].[CanBo] cbNhap     ON ap.NguoiNhap = cbNhap.MaCB
    LEFT  JOIN [dbo].[HocVien] hvNhap   ON ap.NguoiNhap = hvNhap.MaHV
    WHERE (@MaDaiDoi IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
      AND (@MaLCN    IS NULL OR l.MaLCN     = @MaLCN)
      AND (@MaHV     IS NULL OR ap.MaHV     = @MaHV)
      AND (
          @ChiLayHieuLuc = 0
          OR @MaTuanHieuLuc IS NULL
          OR (@MaTuanHieuLuc >= ap.TuTuan AND @MaTuanHieuLuc < (ap.TuTuan + ap.SoTuanCam))
      )
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen  LIKE N'%' + @TuKhoa + N'%'
          OR hv.MaHV   LIKE '%'  + @TuKhoa + '%'
          OR l.TenLCN  LIKE N'%' + @TuKhoa + N'%'
          OR ap.LyDo   LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(dm.TenLoi, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY ap.TuTuan DESC, ap.MaAnPhat DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 15. sp_Web_LayLichSuCamTranhThu: Lịch sử cấm riêng Đại đội (thêm @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayLichSuCamTranhThu]
    @MaDaiDoi  varchar(7)    = NULL,
    @MaTuan    int           = NULL,
    @TuKhoa    nvarchar(100) = NULL,
    @VaiTroXem nvarchar(50)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        cdd.MaCamDD,
        cdd.MaTuan,
        lt.TenTuan,
        cdd.MaDaiDoi,
        dd.TenDaiDoi,
        cdd.LyDo,
        cdd.NguoiCam,
        cb.CapBac + N' ' + cb.HoTen + N' (' + cb.ChucVu + N')' AS TenNguoiCam,
        cb.CapQuanLy AS CapBanHanh,
        CASE WHEN cb.CapQuanLy = 'TieuDoan' THEN N'Thủ trưởng Tiểu đoàn' ELSE N'Chỉ huy Đại đội' END AS TenCapBanHanh,
        cdd.NgayCapNhat,
        CASE
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND cb.CapQuanLy = 'DaiDoi' THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheGoCam
    FROM [dbo].[CamTranhThuDaiDoi] cdd
    INNER JOIN [dbo].[LichTuan] lt ON cdd.MaTuan   = lt.MaTuan
    INNER JOIN [dbo].[DaiDoi] dd   ON cdd.MaDaiDoi = dd.MaDaiDoi
    INNER JOIN [dbo].[CanBo] cb    ON cdd.NguoiCam = cb.MaCB
    WHERE (@MaDaiDoi IS NULL OR cdd.MaDaiDoi = @MaDaiDoi)
      AND (@MaTuan   IS NULL OR cdd.MaTuan   = @MaTuan)
      AND (
          @TuKhoa IS NULL
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          OR cdd.LyDo     LIKE N'%' + @TuKhoa + N'%'
          OR lt.TenTuan   LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY cdd.MaTuan DESC, cdd.NgayCapNhat DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 16. sp_Web_LayDanhMucLoi: Lọc danh mục lỗi theo @NhomLoi, @LaLoiLon & @TuKhoa tại SQL
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhMucLoi]
    @NhomLoi      varchar(20)   = NULL, -- 'ViPham' | 'NoiVuCaNhan' | 'NoiVuTapThe' | 'CaNhan'
    @BaoGomNVCN00 bit           = 0,
    @LaLoiLon     bit           = NULL, -- 1 = Chỉ lỗi lớn | 0 = Chỉ lỗi thường | NULL = Tất cả
    @TuKhoa       nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        dm.MaLoi,
        dm.TenLoi,
        dm.NhomLoi,
        CASE
            WHEN dm.NhomLoi = 'ViPham'      THEN N'Kỷ luật'
            WHEN dm.NhomLoi = 'NoiVuCaNhan' THEN N'Nội vụ cá nhân'
            ELSE N'Nội vụ phòng'
        END AS TenNhomLoi,
        dm.CapLoi,
        dm.DiemTru,
        dm.LaLoiLon,
        (
            (SELECT COUNT(*) FROM [dbo].[ViPhamCaNhan]     vp  WHERE vp.MaLoi  = dm.MaLoi)
          + (SELECT COUNT(*) FROM [dbo].[ViPhamNoiVuPhong] vpp WHERE vpp.MaLoi = dm.MaLoi)
        ) AS SoLanSuDung,
        CASE
            WHEN dm.MaLoi = 'NVCN00' THEN CAST(0 AS bit)
            WHEN EXISTS (SELECT 1 FROM [dbo].[ViPhamCaNhan]     vp  WHERE vp.MaLoi  = dm.MaLoi) THEN CAST(0 AS bit)
            WHEN EXISTS (SELECT 1 FROM [dbo].[ViPhamNoiVuPhong] vpp WHERE vpp.MaLoi = dm.MaLoi) THEN CAST(0 AS bit)
            ELSE CAST(1 AS bit)
        END AS CoTheXoa
    FROM [dbo].[DanhMucLoi] dm
    WHERE (@BaoGomNVCN00 = 1 OR dm.MaLoi <> 'NVCN00')
      AND (
          @NhomLoi IS NULL
          OR (@NhomLoi = 'CaNhan' AND dm.NhomLoi IN ('ViPham', 'NoiVuCaNhan'))
          OR dm.NhomLoi = @NhomLoi
      )
      AND (@LaLoiLon IS NULL OR dm.LaLoiLon = @LaLoiLon)
      AND (
          @TuKhoa IS NULL
          OR dm.TenLoi LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY
        CASE dm.NhomLoi WHEN 'ViPham' THEN 1 WHEN 'NoiVuCaNhan' THEN 2 ELSE 3 END,
        dm.LaLoiLon DESC,
        dm.DiemTru DESC,
        dm.TenLoi;
END;
GO

-- -------------------------------------------------------------------------
-- 17. sp_Web_LayDanhSachTaiKhoan: Lọc tài khoản theo ĐĐ/Loại/Trạng thái/Từ khóa tại SQL
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachTaiKhoan]
    @MaDaiDoi      varchar(7)    = NULL,
    @LoaiNguoiDung varchar(8)    = NULL, -- 'HocVien' | 'CanBo'
    @TrangThai     bit           = NULL, -- 1 = Đang mở | 0 = Đã khóa
    @TuKhoa        nvarchar(100) = NULL,
    @NguoiXem      varchar(10)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    SELECT
        tk.TenDangNhap,
        tk.LoaiNguoiDung,
        CASE WHEN tk.LoaiNguoiDung = 'CanBo' THEN N'Cán bộ' ELSE N'Học viên' END AS TenLoaiNguoiDung,
        COALESCE(hv.HoTen, cb.HoTen)   AS HoTen,
        COALESCE(hv.CapBac, cb.CapBac) AS CapBac,
        CASE
            WHEN tk.LoaiNguoiDung = 'CanBo' THEN cb.ChucVu
            WHEN hv.LaLopTruong = 1         THEN N'Lớp trưởng • ' + l.TenLCN
            ELSE l.TenLCN
        END AS DonViChucVu,
        COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi) AS MaDaiDoi,
        COALESCE(ddHV.TenDaiDoi, ddCB.TenDaiDoi, N'Ban Chỉ huy Tiểu đoàn') AS TenDaiDoi,
        tk.TrangThaiHoatDong,
        CASE WHEN tk.TrangThaiHoatDong = 1 THEN N'Đang hoạt động' ELSE N'Đã khóa' END AS TenTrangThai,
        CASE WHEN tk.TenDangNhap = @NguoiXem THEN CAST(0 AS bit) ELSE CAST(1 AS bit) END AS CoTheKhoa
    FROM [dbo].[TaiKhoan] tk
    LEFT JOIN [dbo].[HocVien] hv       ON tk.MaHV     = hv.MaHV
    LEFT JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN    = l.MaLCN
    LEFT JOIN [dbo].[DaiDoi] ddHV      ON l.MaDaiDoi  = ddHV.MaDaiDoi
    LEFT JOIN [dbo].[CanBo] cb         ON tk.MaCB     = cb.MaCB
    LEFT JOIN [dbo].[DaiDoi] ddCB      ON cb.MaDaiDoi = ddCB.MaDaiDoi
    WHERE (@MaDaiDoi      IS NULL OR COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi) = @MaDaiDoi)
      AND (@LoaiNguoiDung IS NULL OR tk.LoaiNguoiDung = @LoaiNguoiDung)
      AND (@TrangThai     IS NULL OR tk.TrangThaiHoatDong = @TrangThai)
      AND (
          @TuKhoa IS NULL
          OR tk.TenDangNhap LIKE '%'  + @TuKhoa + '%'
          OR hv.HoTen       LIKE N'%' + @TuKhoa + N'%'
          OR cb.HoTen       LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN       LIKE N'%' + @TuKhoa + N'%'
          OR cb.ChucVu      LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY
        CASE WHEN tk.LoaiNguoiDung = 'CanBo' THEN 0 ELSE 1 END,
        COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi, ''),
        COALESCE(hv.HoTen, cb.HoTen);
END;
GO


/* =========================================================================
   NHÓM 6: NÂNG CẤP BỘ LỌC SQL CHO 02 CURSOR NGHIỆP VỤ (TƯƠNG THÍCH NGƯỢC 100%)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 18. sp_TongHopDanhGiaTranhThuTuan (CURSOR 1 — bổ sung @BiCam & @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_TongHopDanhGiaTranhThuTuan]
    @MaTuan   int,
    @MaDaiDoi varchar(7)    = NULL,
    @MaLCN    varchar(10)   = NULL,
    @BiCam    bit           = NULL, -- 1 = Chỉ Bị cấm (Nhãn Đỏ) | 0 = Chỉ Đủ điều kiện (Nhãn Xanh) | NULL = Tất cả
    @TuKhoa   nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    DECLARE @TenTuan nvarchar(40), @LoaiTuan varchar(15), @GhiChuTuan nvarchar(200);
    SELECT @TenTuan = TenTuan, @LoaiTuan = LoaiTuan, @GhiChuTuan = GhiChu
    FROM [dbo].[LichTuan]
    WHERE MaTuan = @MaTuan;

    IF @TenTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    DECLARE @KetQua TABLE (
        MaTuan           int,
        TenTuan          nvarchar(40),
        MaDaiDoi         varchar(7),
        TenDaiDoi        nvarchar(30),
        MaLCN            varchar(10),
        TenLCN           nvarchar(30),
        MaPhong          varchar(5),
        TenPhong         nvarchar(30),
        MaHV             varchar(9),
        HoTen            nvarchar(30),
        TrangThaiQuanSo  nvarchar(20),
        SoLoiTrongTuan   int,
        TongDiemTruTuan  decimal(8,2),
        NguongDiemCam    decimal(4,2),
        BiCam            bit,
        NhanDanhGia      nvarchar(30),
        LyDoChiTiet      nvarchar(500)
    );

    DECLARE
        @cMaDaiDoi  varchar(7),  @cTenDaiDoi nvarchar(30),
        @cMaLCN     varchar(10), @cTenLCN    nvarchar(30),
        @cMaPhong   varchar(5),  @cTenPhong  nvarchar(30),
        @cMaHV      varchar(9),  @cHoTen     nvarchar(30),
        @cTrangThai nvarchar(20),@cHeSoDD    decimal(4,2),
        @cNguongCam decimal(4,2);

    DECLARE cur_DanhGiaTranhThu CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            dd.MaDaiDoi, dd.TenDaiDoi, l.MaLCN, l.TenLCN,
            hv.MaPhong, p.TenPhong, hv.MaHV, hv.HoTen, hv.TrangThai,
            dd.HeSoDiemCapTieuDoan, dd.NguongDiemCamTranhThu
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
        INNER JOIN [dbo].[PhongO] p         ON hv.MaPhong = p.MaPhong
        INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
        WHERE (@MaDaiDoi IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
          AND (@MaLCN    IS NULL OR l.MaLCN     = @MaLCN)
          AND (
              @TuKhoa IS NULL
              OR hv.HoTen   LIKE N'%' + @TuKhoa + N'%'
              OR hv.MaHV    LIKE '%'  + @TuKhoa + '%'
              OR l.TenLCN   LIKE N'%' + @TuKhoa + N'%'
              OR p.TenPhong LIKE N'%' + @TuKhoa + N'%'
          )
        ORDER BY dd.MaDaiDoi, l.MaLCN, hv.MaHV;

    OPEN cur_DanhGiaTranhThu;
    FETCH NEXT FROM cur_DanhGiaTranhThu INTO
        @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
        @cMaPhong, @cTenPhong, @cMaHV, @cHoTen, @cTrangThai,
        @cHeSoDD, @cNguongCam;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE @SoLoi       int           = 0;
        DECLARE @DiemDD      decimal(8,2)  = 0.00;
        DECLARE @DiemTDGoc   decimal(8,2)  = 0.00;
        DECLARE @TongQuyDoi  decimal(8,2)  = 0.00;
        DECLARE @CoLoiLon    bit           = 0;
        DECLARE @LyDoCamDD   nvarchar(200) = NULL;
        DECLARE @LyDoAnPhat  nvarchar(200) = NULL;
        DECLARE @LyDoTongHop nvarchar(500) = N'';
        DECLARE @LaBiCam     bit           = 0;

        SELECT
            @SoLoi     = COUNT(vp.MaVP),
            @DiemDD    = ISNULL(SUM(CASE WHEN vp.CapCham = 'DaiDoi'   THEN vp.DiemTruApDung ELSE 0 END), 0.00),
            @DiemTDGoc = ISNULL(SUM(CASE WHEN vp.CapCham = 'TieuDoan' THEN vp.DiemTruApDung ELSE 0 END), 0.00),
            @CoLoiLon  = ISNULL(MAX(CAST(dm.LaLoiLon AS INT)), 0)
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[DanhMucLoi] dm ON vp.MaLoi = dm.MaLoi
        WHERE vp.MaHV = @cMaHV AND vp.MaTuan = @MaTuan;

        SET @TongQuyDoi = CAST(@DiemDD + @DiemTDGoc * @cHeSoDD AS decimal(8,2));

        IF @LoaiTuan = 'CamTranhThu'
        BEGIN
            SET @LaBiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Cấm toàn Tiểu đoàn (' + ISNULL(@GhiChuTuan, N'Theo lịch tuần') + N')';
        END;

        SELECT @LyDoCamDD = LyDo
        FROM [dbo].[CamTranhThuDaiDoi]
        WHERE MaDaiDoi = @cMaDaiDoi AND MaTuan = @MaTuan;

        IF @LyDoCamDD IS NOT NULL
        BEGIN
            SET @LaBiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Đại đội cấm riêng (' + @LyDoCamDD + N')';
        END;

        SELECT TOP 1 @LyDoAnPhat = ISNULL(LyDo, N'Theo quyết định kỷ luật')
        FROM [dbo].[AnPhatCam]
        WHERE MaHV = @cMaHV
          AND @MaTuan >= TuTuan
          AND @MaTuan < (TuTuan + SoTuanCam)
        ORDER BY MaAnPhat DESC;

        IF @LyDoAnPhat IS NOT NULL
        BEGIN
            SET @LaBiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Đang chịu án phạt cấm (' + @LyDoAnPhat + N')';
        END;

        IF @CoLoiLon = 1
        BEGIN
            SET @LaBiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Phát sinh lỗi vi phạm lớn trong tuần';
        END;

        IF @TongQuyDoi > @cNguongCam
        BEGIN
            SET @LaBiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Vượt ngưỡng điểm tuần ('
                             + CAST(@TongQuyDoi AS nvarchar(10)) + N'/' + CAST(@cNguongCam AS nvarchar(10)) + N')';
        END;

        IF @BiCam IS NULL OR @LaBiCam = @BiCam
        BEGIN
            INSERT INTO @KetQua
            VALUES (
                @MaTuan, @TenTuan, @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
                @cMaPhong, @cTenPhong, @cMaHV, @cHoTen, @cTrangThai,
                @SoLoi, @TongQuyDoi, @cNguongCam, @LaBiCam,
                CASE WHEN @LaBiCam = 1 THEN N'Đỏ - Bị cấm' ELSE N'Xanh - Đủ điều kiện' END,
                CASE WHEN @LaBiCam = 1 THEN STUFF(@LyDoTongHop, 1, 2, N'') ELSE N'Đủ điều kiện tranh thủ' END
            );
        END;

        FETCH NEXT FROM cur_DanhGiaTranhThu INTO
            @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
            @cMaPhong, @cTenPhong, @cMaHV, @cHoTen, @cTrangThai,
            @cHeSoDD, @cNguongCam;
    END;

    CLOSE cur_DanhGiaTranhThu;
    DEALLOCATE cur_DanhGiaTranhThu;

    SELECT *
    FROM @KetQua
    ORDER BY BiCam DESC, TongDiemTruTuan DESC, MaLCN, MaHV;
END;
GO

-- -------------------------------------------------------------------------
-- 19. sp_CanhBaoViPhamTuan (CURSOR 2 — bổ sung @MucCanhBao, @TuMucCanhBao & @TuKhoa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_CanhBaoViPhamTuan]
    @MaTuan        int,
    @MaDaiDoi      varchar(7)    = NULL,
    @MaLCN         varchar(10)   = NULL,
    @MucCanhBao    tinyint       = NULL, -- Lọc đúng 1 mức: 4 (Đỏ) | 3 (Cam) | 2 (Vàng) | 1 (Xanh)
    @TuMucCanhBao  tinyint       = NULL, -- Lọc từ mức trở lên (ví dụ 3 = Đỏ + Cam 'Nguy cơ cao / Bị cấm')
    @TuKhoa        nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

    DECLARE @TenTuan nvarchar(40), @LoaiTuan varchar(15);
    SELECT @TenTuan = TenTuan, @LoaiTuan = LoaiTuan
    FROM [dbo].[LichTuan]
    WHERE MaTuan = @MaTuan;

    IF @TenTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    DECLARE @BangCanhBao TABLE (
        MaTuan           int,
        TenTuan          nvarchar(40),
        MaDaiDoi         varchar(7),
        TenDaiDoi        nvarchar(30),
        MaLCN            varchar(10),
        TenLCN           nvarchar(30),
        MaHV             varchar(9),
        HoTen            nvarchar(30),
        SoLoiTrongTuan   int,
        TongDiemTruTuan  decimal(8,2),
        NguongDiemCam    decimal(4,2),
        TyLeSoVoiNguong  decimal(6,2),
        MucCanhBao       tinyint,
        NhanCanhBao      nvarchar(30),
        ChiTietCanhBao   nvarchar(400)
    );

    DECLARE
        @cMaDaiDoi  varchar(7),  @cTenDaiDoi nvarchar(30),
        @cMaLCN     varchar(10), @cTenLCN    nvarchar(30),
        @cMaHV      varchar(9),  @cHoTen     nvarchar(30),
        @cHeSoDD    decimal(4,2),@cNguongCam decimal(4,2);

    DECLARE cur_CanhBaoViPham CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            dd.MaDaiDoi, dd.TenDaiDoi, l.MaLCN, l.TenLCN,
            hv.MaHV, hv.HoTen, dd.HeSoDiemCapTieuDoan, dd.NguongDiemCamTranhThu
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
        INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
        WHERE (@MaDaiDoi IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
          AND (@MaLCN    IS NULL OR l.MaLCN     = @MaLCN)
          AND (
              @TuKhoa IS NULL
              OR hv.HoTen     LIKE N'%' + @TuKhoa + N'%'
              OR hv.MaHV      LIKE '%'  + @TuKhoa + '%'
              OR l.TenLCN     LIKE N'%' + @TuKhoa + N'%'
              OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          )
        ORDER BY dd.MaDaiDoi, l.MaLCN, hv.MaHV;

    OPEN cur_CanhBaoViPham;
    FETCH NEXT FROM cur_CanhBaoViPham INTO
        @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
        @cMaHV, @cHoTen, @cHeSoDD, @cNguongCam;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE @SoLoi       int          = 0;
        DECLARE @DiemDD      decimal(8,2) = 0.00;
        DECLARE @DiemTDGoc   decimal(8,2) = 0.00;
        DECLARE @TongQuyDoi  decimal(8,2) = 0.00;
        DECLARE @CoLoiLon    bit          = 0;
        DECLARE @CoAnPhat    bit          = 0;
        DECLARE @BiCamDD     bit          = 0;
        DECLARE @TyLe        decimal(6,2) = 0.00;
        DECLARE @Muc         tinyint      = 1;
        DECLARE @Nhan        nvarchar(30) = N'Mức 1 - Xanh (Tốt)';
        DECLARE @ChiTiet     nvarchar(400)= N'Không phát sinh vi phạm trong tuần';

        SELECT
            @SoLoi     = COUNT(vp.MaVP),
            @DiemDD    = ISNULL(SUM(CASE WHEN vp.CapCham = 'DaiDoi'   THEN vp.DiemTruApDung ELSE 0 END), 0.00),
            @DiemTDGoc = ISNULL(SUM(CASE WHEN vp.CapCham = 'TieuDoan' THEN vp.DiemTruApDung ELSE 0 END), 0.00),
            @CoLoiLon  = ISNULL(MAX(CAST(dm.LaLoiLon AS INT)), 0)
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[DanhMucLoi] dm ON vp.MaLoi = dm.MaLoi
        WHERE vp.MaHV = @cMaHV AND vp.MaTuan = @MaTuan;

        SET @TongQuyDoi = CAST(@DiemDD + @DiemTDGoc * @cHeSoDD AS decimal(8,2));
        SET @TyLe       = CAST((@TongQuyDoi * 100.0) / @cNguongCam AS decimal(6,2));

        IF EXISTS (SELECT 1 FROM [dbo].[AnPhatCam] WHERE MaHV = @cMaHV AND @MaTuan >= TuTuan AND @MaTuan < (TuTuan + SoTuanCam))
            SET @CoAnPhat = 1;

        IF EXISTS (SELECT 1 FROM [dbo].[CamTranhThuDaiDoi] WHERE MaDaiDoi = @cMaDaiDoi AND MaTuan = @MaTuan)
            SET @BiCamDD = 1;

        IF @LoaiTuan = 'CamTranhThu' OR @BiCamDD = 1 OR @CoAnPhat = 1 OR @CoLoiLon = 1 OR @TongQuyDoi > @cNguongCam
        BEGIN
            SET @Muc  = 4;
            SET @Nhan = N'Mức 4 - Đỏ (Bị cấm)';
            SET @ChiTiet = CASE
                WHEN @CoLoiLon = 1             THEN N'Phát sinh lỗi lớn trong tuần (' + CAST(@TongQuyDoi AS nvarchar(10)) + N'đ)'
                WHEN @TongQuyDoi > @cNguongCam THEN N'Vượt ngưỡng điểm cấm (' + CAST(@TongQuyDoi AS nvarchar(10)) + N'/' + CAST(@cNguongCam AS nvarchar(10)) + N'đ)'
                WHEN @CoAnPhat = 1             THEN N'Đang trong thời gian chịu án phạt cấm tranh thủ'
                WHEN @BiCamDD = 1              THEN N'Đại đội đang áp dụng lệnh cấm riêng tuần này'
                ELSE N'Tuần cấm tranh thủ toàn Tiểu đoàn'
            END;
        END
        ELSE IF @TyLe >= 70.00
        BEGIN
            SET @Muc     = 3;
            SET @Nhan    = N'Mức 3 - Cam (Nguy cơ cao)';
            SET @ChiTiet = N'Điểm trừ đạt ' + CAST(@TyLe AS nvarchar(10)) + N'% ngưỡng cấm ('
                         + CAST(@TongQuyDoi AS nvarchar(10)) + N'/' + CAST(@cNguongCam AS nvarchar(10)) + N'đ), cần chấn chỉnh ngay';
        END
        ELSE IF @TongQuyDoi > 0
        BEGIN
            SET @Muc     = 2;
            SET @Nhan    = N'Mức 2 - Vàng (Nhắc nhở)';
            SET @ChiTiet = N'Có ' + CAST(@SoLoi AS nvarchar(10)) + N' lỗi vi phạm nhẹ (' + CAST(@TongQuyDoi AS nvarchar(10)) + N'đ)';
        END;

        IF (@MucCanhBao   IS NULL OR @Muc = @MucCanhBao)
           AND (@TuMucCanhBao IS NULL OR @Muc >= @TuMucCanhBao)
        BEGIN
            INSERT INTO @BangCanhBao
            VALUES (
                @MaTuan, @TenTuan, @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
                @cMaHV, @cHoTen, @SoLoi, @TongQuyDoi, @cNguongCam, @TyLe, @Muc, @Nhan, @ChiTiet
            );
        END;

        FETCH NEXT FROM cur_CanhBaoViPham INTO
            @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
            @cMaHV, @cHoTen, @cHeSoDD, @cNguongCam;
    END;

    CLOSE cur_CanhBaoViPham;
    DEALLOCATE cur_CanhBaoViPham;

    SELECT *
    FROM @BangCanhBao
    ORDER BY MucCanhBao DESC, TongDiemTruTuan DESC, MaLCN, MaHV;
END;
GO

/* =========================================================================
   CẤP LẠI QUYỀN EXECUTE CHO 05 ROLE (AN TOÀN KHI CHẠY ĐÈ)
   ========================================================================= */
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachTuan]         TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachDaiDoi]       TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachLop]          TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachPhong]        TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayQuanSoHocVien]        TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayTongHopQuanSo]        TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayHoSoTuanHocVien]      TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayChiTietViPhamCaNhan]  TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayChiTietViPhamPhong]   TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayBangXepHangDaiDoi]    TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayBangXepHangLop]       TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayLichTrucBan]          TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachCanBoTrucTD]  TO [Role_TroLyTieuDoan], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachAnPhat]       TO [Role_HocVien], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayLichSuCamTranhThu]    TO [Role_HocVien], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhMucLoi]           TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_Web_LayDanhSachTaiKhoan]     TO [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_TongHopDanhGiaTranhThuTuan]  TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_CanhBaoViPhamTuan]           TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GO
