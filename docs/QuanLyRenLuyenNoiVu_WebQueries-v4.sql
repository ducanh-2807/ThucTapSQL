/* =========================================================================
   LỚP TRUY VẤN ĐỌC & LỌC ĐA CẤP 100% TẠI SQL SERVER (WEB READ LAYER — V4)
   Tệp: QuanLyRenLuyenNoiVu_WebQueries-v4.sql
   Đề tài: HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT, NỘI VỤ VÀ ĐÁNH GIÁ ĐIỀU KIỆN TRANH THỦ CỦA HỌC VIÊN
   Cơ sở dữ liệu: QuanLyRenLuyenNoiVu (Microsoft SQL Server)
   Điều kiện tiên quyết: Đã chạy Bai1-v2, Bai2-v3, Bai3-v2, Bai4 và Patch_Bai3_Bai4_KhoaTuanQua.

   NÂNG CẤP V4 (BỘ LỌC PHÂN TẦNG ĐA CHỌN TÁCH RIÊNG 100% TẠI SQL + KHÓA PHÂN QUYỀN):
   1. Hỗ trợ tích chọn NHIỀU Đại đội (@DsMaDaiDoi), NHIỀU Lớp (@DsMaLCN), NHIỀU Phòng (@DsMaPhong)
      và NHIỀU Tuần (@DsMaTuan) qua STRING_SPLIT trên toàn bộ các màn hình nghiệp vụ.
   2. Hỗ trợ lọc liên kết phân tầng (Cascading) hoàn toàn qua SQL:
      - Chọn @DsMaDaiDoi -> sp_Web_LayDanhSachLop chỉ trả về các Lớp thuộc các Đại đội đó.
      - Chọn @DsMaDaiDoi + @DsMaLCN -> sp_Web_LayDanhSachPhong chỉ trả về các Phòng thuộc các ĐĐ đó
        và có học viên thuộc các Lớp đã chọn.
   3. Bảo mật phân tầng kép (Ceiling + Filter):
      - Giữ nguyên các tham số đơn (@MaDaiDoi, @MaLCN, @MaPhong) làm TRẦN PHÂN QUYỀN bắt buộc từ Backend
        (Chỉ huy ĐĐ bị khóa @MaDaiDoi; Lớp trưởng bị khóa @MaLCN), kết hợp giao (AND) với các tham số
        đa chọn (@DsMaDaiDoi, @DsMaLCN, @DsMaPhong) nên không thể vượt quyền bằng tham số URL.
   4. Giữ nguyên bộ lọc đơn (single-select) cho các thuộc tính nghiệp vụ đặc thù từng trang
      (@TrangThai, @MucCanhBao, @TuMucCanhBao, @BiCam, @CapCham, @NhomLoi, @LaLoiLon, @ChiLayPhongGhep,
      @LoaiNguoiDung, @TrangThaiCam, @LoaiTuan) và giữ nguyên 100% cơ chế khóa tuần đã qua từ v3.
   ========================================================================= */

USE [QuanLyRenLuyenNoiVu];
GO

/* =========================================================================
   NHÓM 1: NGÀY HIỆN TẠI, NGỮ CẢNH VÀ BỘ LỌC ĐƠN VỊ PHÂN TẦNG (SP 00 – SP 04)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 0. sp_Web_LayThongTinNgayHienTai: Trả ngày hiện tại & tuần hiện tại cho Topbar
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayThongTinNgayHienTai]
    @NgayHienTai date = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

    IF NOT EXISTS (
        SELECT 1 FROM [dbo].[LichTuan]
        WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
          AND @NgayHienTai <= CAST(DenNgayGio AS date)
    )
        EXEC [dbo].[sp_DongBoLichHeThong] @NgayHienTai = @NgayHienTai;

    DECLARE @ChiSoThu int = (DATEPART(WEEKDAY, @NgayHienTai) + @@DATEFIRST - 2) % 7;
    DECLARE @ThuTiengViet nvarchar(20) = CASE @ChiSoThu
        WHEN 0 THEN N'Thứ Hai'
        WHEN 1 THEN N'Thứ Ba'
        WHEN 2 THEN N'Thứ Tư'
        WHEN 3 THEN N'Thứ Năm'
        WHEN 4 THEN N'Thứ Sáu'
        WHEN 5 THEN N'Thứ Bảy'
        ELSE        N'Chủ Nhật'
    END;

    DECLARE @MaTuanHienTai int, @TenTuanHienTai nvarchar(40), @LoaiTuanHienTai varchar(15);
    SELECT TOP 1
        @MaTuanHienTai   = MaTuan,
        @TenTuanHienTai  = TenTuan,
        @LoaiTuanHienTai = LoaiTuan
    FROM [dbo].[LichTuan]
    WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
      AND @NgayHienTai <= CAST(DenNgayGio AS date)
    ORDER BY MaTuan DESC;

    IF @MaTuanHienTai IS NULL
        SELECT TOP 1
            @MaTuanHienTai   = MaTuan,
            @TenTuanHienTai  = TenTuan,
            @LoaiTuanHienTai = LoaiTuan
        FROM [dbo].[LichTuan]
        ORDER BY MaTuan DESC;

    SELECT
        @NgayHienTai                                               AS NgayHienTai,
        @ThuTiengViet                                              AS ThuTiengViet,
        @ThuTiengViet + N', ' + FORMAT(@NgayHienTai, 'dd/MM/yyyy') AS NgayHienThi,
        @MaTuanHienTai                                             AS MaTuanHienTai,
        @TenTuanHienTai                                            AS TenTuanHienTai,
        @LoaiTuanHienTai                                           AS LoaiTuanHienTai;
END;
GO

-- -------------------------------------------------------------------------
-- 1. sp_Web_LayDanhSachTuan: Danh sách tuần + cờ LaTuanHienTai, DaQua, CoTheChinhSua
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachTuan]
    @NgayHienTai         date          = NULL,
    @LoaiTuan            varchar(15)   = NULL,
    @ChiLayTuTuanHienTai bit           = 0,
    @TuKhoa              nvarchar(100) = NULL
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
        CASE WHEN lt.MaTuan = @MaTuanHienTai                  THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS LaTuanHienTai,
        CASE WHEN CAST(lt.DenNgayGio AS date) <  @NgayHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS DaQua,
        CASE WHEN CAST(lt.DenNgayGio AS date) >= @NgayHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS CoTheChinhSua
    FROM [dbo].[LichTuan] lt
    WHERE (@LoaiTuan IS NULL OR lt.LoaiTuan = @LoaiTuan)
      AND (@ChiLayTuTuanHienTai = 0 OR CAST(lt.DenNgayGio AS date) >= @NgayHienTai)
      AND (
          @TuKhoa IS NULL
          OR lt.TenTuan LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(lt.GhiChu, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY lt.MaTuan DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 2. sp_Web_LayDanhSachDaiDoi: Hỗ trợ @MaDaiDoi (trần quyền) + @DsMaDaiDoi + @TuKhoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachDaiDoi]
    @MaDaiDoi     varchar(7)    = NULL,
    @DsMaDaiDoi   varchar(200)  = NULL,
    @MaTuan       int           = NULL,
    @VaiTroXem    nvarchar(50)  = NULL,
    @TrangThaiCam bit           = NULL,
    @TuKhoa       nvarchar(100) = NULL,
    @NgayHienTai  date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');

    DECLARE @DDLoc TABLE (Ma varchar(7) PRIMARY KEY);
    IF @DsMaDaiDoi IS NOT NULL
    BEGIN
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7)
        FROM STRING_SPLIT(@DsMaDaiDoi, ',')
        WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    END;
    DECLARE @CoLocDD bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc) THEN 1 ELSE 0 END;

    DECLARE @TuanDaQua bit = 0;
    IF @MaTuan IS NOT NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan AND CAST(DenNgayGio AS date) < @NgayHienTai)
            SET @TuanDaQua = 1;
    END;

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
        @TuanDaQua               AS TuanDaQua,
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
            WHEN @TuanDaQua = 1 OR cdd.MaCamDD IS NULL THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND cb.CapQuanLy = 'DaiDoi' THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheGoCam,
        CASE
            WHEN @TuanDaQua = 1 THEN CAST(0 AS bit)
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
      AND (@CoLocDD  = 0     OR EXISTS (SELECT 1 FROM @DDLoc x WHERE x.Ma = dd.MaDaiDoi))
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
-- 3. sp_Web_LayDanhSachLop: Lọc liên kết theo @MaDaiDoi / @DsMaDaiDoi + @TuKhoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachLop]
    @MaDaiDoi   varchar(7)    = NULL,
    @DsMaDaiDoi varchar(200)  = NULL,
    @TuKhoa     nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');

    DECLARE @DDLoc TABLE (Ma varchar(7) PRIMARY KEY);
    IF @DsMaDaiDoi IS NOT NULL
    BEGIN
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7)
        FROM STRING_SPLIT(@DsMaDaiDoi, ',')
        WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    END;
    DECLARE @CoLocDD bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc) THEN 1 ELSE 0 END;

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
      AND (@CoLocDD  = 0     OR EXISTS (SELECT 1 FROM @DDLoc x WHERE x.Ma = l.MaDaiDoi))
      AND (
          @TuKhoa IS NULL
          OR l.TenLCN    LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(lt.HoTen, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    GROUP BY l.MaLCN, l.TenLCN, l.MaDaiDoi, dd.TenDaiDoi, l.MaLopTruong, lt.HoTen
    ORDER BY l.MaDaiDoi, l.TenLCN;
END;
GO

-- -------------------------------------------------------------------------
-- 4. sp_Web_LayDanhSachPhong: Lọc liên kết theo @DsMaDaiDoi + @DsMaLCN + @TuKhoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachPhong]
    @MaDaiDoi        varchar(7)    = NULL,
    @DsMaDaiDoi      varchar(200)  = NULL,
    @MaLCN           varchar(10)   = NULL,
    @DsMaLCN         varchar(500)  = NULL,
    @ChiLayPhongGhep bit           = NULL,
    @TuKhoa          nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');

    DECLARE @DDLoc  TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc TABLE (Ma varchar(10) PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7)
        FROM STRING_SPLIT(@DsMaDaiDoi, ',')
        WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10)
        FROM STRING_SPLIT(@DsMaLCN, ',')
        WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD  bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)  THEN 1 ELSE 0 END;
    DECLARE @CoLocLop bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc) THEN 1 ELSE 0 END;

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
      AND (@CoLocDD  = 0     OR EXISTS (SELECT 1 FROM @DDLoc x WHERE x.Ma = p.MaDaiDoi))
      AND (
          @MaLCN IS NULL
          OR EXISTS (SELECT 1 FROM [dbo].[HocVien] hvL WHERE hvL.MaPhong = p.MaPhong AND hvL.MaLCN = @MaLCN)
      )
      AND (
          @CoLocLop = 0
          OR EXISTS (
              SELECT 1 FROM [dbo].[HocVien] hvL2
              INNER JOIN @LopLoc lp ON hvL2.MaLCN = lp.Ma
              WHERE hvL2.MaPhong = p.MaPhong
          )
      )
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
-- 5. sp_Web_LayQuanSoHocVien: Hỗ trợ đa chọn ĐĐ, Lớp, Phòng + lọc đơn Trạng thái
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayQuanSoHocVien]
    @MaDaiDoi      varchar(7)    = NULL,
    @DsMaDaiDoi    varchar(200)  = NULL,
    @MaLCN         varchar(10)   = NULL,
    @DsMaLCN       varchar(500)  = NULL,
    @MaPhong       varchar(5)    = NULL,
    @DsMaPhong     varchar(500)  = NULL,
    @TrangThai     nvarchar(20)  = NULL,
    @ChiLayVangMat bit           = 0,
    @TuKhoa        nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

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
      AND (@CoLocDD       = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x WHERE x.Ma = dd.MaDaiDoi))
      AND (@MaLCN         IS NULL OR l.MaLCN      = @MaLCN)
      AND (@CoLocLop      = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x WHERE x.Ma = l.MaLCN))
      AND (@MaPhong       IS NULL OR p.MaPhong    = @MaPhong)
      AND (@CoLocPhong    = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x WHERE x.Ma = p.MaPhong))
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
-- 6. sp_Web_LayTongHopQuanSo: KPI quân số tự tính lại khớp bộ lọc đa chọn ĐĐ/Lớp/Phòng
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayTongHopQuanSo]
    @MaDaiDoi   varchar(7)   = NULL,
    @DsMaDaiDoi varchar(200) = NULL,
    @MaLCN      varchar(10)  = NULL,
    @DsMaLCN    varchar(500) = NULL,
    @MaPhong    varchar(5)   = NULL,
    @DsMaPhong  varchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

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
    WHERE (@MaDaiDoi   IS NULL OR l.MaDaiDoi = @MaDaiDoi)
      AND (@CoLocDD    = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x WHERE x.Ma = l.MaDaiDoi))
      AND (@MaLCN      IS NULL OR hv.MaLCN   = @MaLCN)
      AND (@CoLocLop   = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x WHERE x.Ma = hv.MaLCN))
      AND (@MaPhong    IS NULL OR hv.MaPhong = @MaPhong)
      AND (@CoLocPhong = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x WHERE x.Ma = hv.MaPhong));
END;
GO

-- -------------------------------------------------------------------------
-- 7. sp_Web_LayHoSoTuanHocVien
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
   NHÓM 3: CHI TIẾT VI PHẠM & NHẬT KÝ KÍP TRỰC (ĐA CHỌN TUẦN + ĐĐ + LỚP + PHÒNG)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 8. sp_Web_LayChiTietViPhamCaNhan
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayChiTietViPhamCaNhan]
    @MaTuan       int           = NULL,
    @DsMaTuan     varchar(200)  = NULL,
    @MaDaiDoi     varchar(7)    = NULL,
    @DsMaDaiDoi   varchar(200)  = NULL,
    @MaLCN        varchar(10)   = NULL,
    @DsMaLCN      varchar(500)  = NULL,
    @MaPhong      varchar(5)    = NULL,
    @DsMaPhong    varchar(500)  = NULL,
    @MaHV         varchar(9)    = NULL,
    @CapCham      varchar(8)    = NULL,
    @NhomLoi      varchar(20)   = NULL,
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
    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaTuan   = NULLIF(LTRIM(RTRIM(@DsMaTuan)), '');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @TuanLoc  TABLE (MaTuan int PRIMARY KEY);
    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan)
        SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS int) FROM STRING_SPLIT(@DsMaTuan, ',') WHERE TRY_CAST(LTRIM(RTRIM(value)) AS int) IS NOT NULL;
    ELSE IF @MaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan) VALUES (@MaTuan);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocTuan  bit = CASE WHEN EXISTS (SELECT 1 FROM @TuanLoc)  THEN 1 ELSE 0 END;
    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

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
        CASE WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS TuanDaQua,
        CASE
            WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(0 AS bit)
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
            WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(0 AS bit)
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
    WHERE (@CoLocTuan    = 0     OR EXISTS (SELECT 1 FROM @TuanLoc  tl WHERE tl.MaTuan = vp.MaTuan))
      AND (@MaDaiDoi     IS NULL OR dd.MaDaiDoi     = @MaDaiDoi)
      AND (@CoLocDD      = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x  WHERE x.Ma      = dd.MaDaiDoi))
      AND (@MaLCN        IS NULL OR l.MaLCN         = @MaLCN)
      AND (@CoLocLop     = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x  WHERE x.Ma      = l.MaLCN))
      AND (@MaPhong      IS NULL OR p.MaPhong       = @MaPhong)
      AND (@CoLocPhong   = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x  WHERE x.Ma      = p.MaPhong))
      AND (@MaHV         IS NULL OR vp.MaHV         = @MaHV)
      AND (@CapCham      IS NULL OR vp.CapCham      = @CapCham)
      AND (@NhomLoi      IS NULL OR dm.NhomLoi      = @NhomLoi)
      AND (@NguoiGhiNhan IS NULL OR vp.NguoiGhiNhan = @NguoiGhiNhan)
      AND (@NgayGhiNhan  IS NULL OR CAST(vp.ThoiGianViPham AS date) = @NgayGhiNhan)
      AND (@ChiLayLoiGoc = 0     OR (vp.MaVPPGoc IS NULL AND vp.MaLoi <> 'NVCN00'))
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen   LIKE N'%' + @TuKhoa + N'%'
          OR hv.MaHV    LIKE '%'  + @TuKhoa + '%'
          OR dm.TenLoi  LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN   LIKE N'%' + @TuKhoa + N'%'
          OR p.TenPhong LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(vp.GhiChu, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY vp.ThoiGianViPham DESC, vp.MaVP DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 9. sp_Web_LayChiTietViPhamPhong
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayChiTietViPhamPhong]
    @MaTuan       int           = NULL,
    @DsMaTuan     varchar(200)  = NULL,
    @MaDaiDoi     varchar(7)    = NULL,
    @DsMaDaiDoi   varchar(200)  = NULL,
    @MaLCN        varchar(10)   = NULL,
    @DsMaLCN      varchar(500)  = NULL,
    @MaPhong      varchar(5)    = NULL,
    @DsMaPhong    varchar(500)  = NULL,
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
    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaTuan   = NULLIF(LTRIM(RTRIM(@DsMaTuan)), '');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @TuanLoc  TABLE (MaTuan int PRIMARY KEY);
    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan)
        SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS int) FROM STRING_SPLIT(@DsMaTuan, ',') WHERE TRY_CAST(LTRIM(RTRIM(value)) AS int) IS NOT NULL;
    ELSE IF @MaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan) VALUES (@MaTuan);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocTuan  bit = CASE WHEN EXISTS (SELECT 1 FROM @TuanLoc)  THEN 1 ELSE 0 END;
    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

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
        CASE WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS TuanDaQua,
        CASE
            WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(0 AS bit)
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
            WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(0 AS bit)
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
    WHERE (@CoLocTuan    = 0     OR EXISTS (SELECT 1 FROM @TuanLoc  tl WHERE tl.MaTuan = vpp.MaTuan))
      AND (@MaDaiDoi     IS NULL OR p.MaDaiDoi       = @MaDaiDoi)
      AND (@CoLocDD      = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x  WHERE x.Ma      = p.MaDaiDoi))
      AND (
          @MaLCN IS NULL
          OR EXISTS (SELECT 1 FROM [dbo].[HocVien] hvL WHERE hvL.MaPhong = vpp.MaPhong AND hvL.MaLCN = @MaLCN)
      )
      AND (
          @CoLocLop = 0
          OR EXISTS (
              SELECT 1 FROM [dbo].[HocVien] hvL2
              INNER JOIN @LopLoc lp ON hvL2.MaLCN = lp.Ma
              WHERE hvL2.MaPhong = vpp.MaPhong
          )
      )
      AND (@MaPhong      IS NULL OR vpp.MaPhong      = @MaPhong)
      AND (@CoLocPhong   = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x  WHERE x.Ma      = vpp.MaPhong))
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
   NHÓM 4: THỐNG KÊ THI ĐUA (CHỌN 1 TUẦN + ĐA CHỌN ĐĐ / LỚP — SP 10 – SP 11)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 10. sp_Web_LayBangXepHangDaiDoi: Tính hạng toàn Tiểu đoàn trước, sau đó lọc @DsMaDaiDoi
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayBangXepHangDaiDoi]
    @MaTuan     int,
    @DsMaDaiDoi varchar(200)  = NULL,
    @TuKhoa     nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');

    DECLARE @DDLoc TABLE (Ma varchar(7) PRIMARY KEY);
    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    DECLARE @CoLocDD bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc) THEN 1 ELSE 0 END;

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
    WHERE (@CoLocDD = 0 OR EXISTS (SELECT 1 FROM @DDLoc x WHERE x.Ma = BangXH.MaDaiDoi))
      AND (@TuKhoa IS NULL OR TenDaiDoi LIKE N'%' + @TuKhoa + N'%')
    ORDER BY XepHangToanTieuDoan, TenDaiDoi;
END;
GO

-- -------------------------------------------------------------------------
-- 11. sp_Web_LayBangXepHangLop: Bảo toàn XepHangTrongDaiDoi + lọc đa chọn ĐĐ & Lớp
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayBangXepHangLop]
    @MaTuan     int,
    @MaDaiDoi   varchar(7)    = NULL,
    @DsMaDaiDoi varchar(200)  = NULL,
    @DsMaLCN    varchar(500)  = NULL,
    @TuKhoa     nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');

    DECLARE @DDLoc  TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc TABLE (Ma varchar(10) PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD  bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)  THEN 1 ELSE 0 END;
    DECLARE @CoLocLop bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc) THEN 1 ELSE 0 END;

    SELECT *
    FROM [dbo].[fn_BangXepHangThiDuaLop](@MaDaiDoi, @MaTuan) f
    WHERE (@CoLocDD  = 0 OR EXISTS (SELECT 1 FROM @DDLoc  x WHERE x.Ma = f.MaDaiDoi))
      AND (@CoLocLop = 0 OR EXISTS (SELECT 1 FROM @LopLoc x WHERE x.Ma = f.MaLCN))
      AND (
          @TuKhoa IS NULL
          OR f.TenLCN    LIKE N'%' + @TuKhoa + N'%'
          OR f.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY f.MaDaiDoi, f.XepHangTrongDaiDoi, f.TenLCN;
END;
GO


/* =========================================================================
   NHÓM 5: LỊCH TRỰC BAN, ÁN PHẠT, LỆNH CẤM, DANH MỤC LỖI & TÀI KHOẢN (SP 12 – SP 17)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 12. sp_Web_LayLichTrucBan
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayLichTrucBan]
    @CapTruc     varchar(8),
    @MaDaiDoi    varchar(7)    = NULL,
    @DsMaDaiDoi  varchar(200)  = NULL,
    @DsMaLCN     varchar(500)  = NULL,
    @TuNgay      date          = NULL,
    @DenNgay     date          = NULL,
    @TuKhoa      nvarchar(100) = NULL,
    @NgayHienTai date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');

    DECLARE @DDLoc  TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc TABLE (Ma varchar(10) PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD  bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)  THEN 1 ELSE 0 END;
    DECLARE @CoLocLop bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc) THEN 1 ELSE 0 END;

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
      AND (@CoLocDD  = 0 OR EXISTS (SELECT 1 FROM @DDLoc  x WHERE x.Ma = COALESCE(ltb.MaDaiDoi, cbTruc.MaDaiDoi)))
      AND (@CoLocLop = 0 OR EXISTS (SELECT 1 FROM @LopLoc x WHERE x.Ma = l.MaLCN))
      AND (@TuNgay   IS NULL OR ltb.NgayTruc >= @TuNgay)
      AND (@DenNgay  IS NULL OR ltb.NgayTruc <= @DenNgay)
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
-- 13. sp_Web_LayDanhSachCanBoTrucTD
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachCanBoTrucTD]
    @MaDaiDoi   varchar(7)    = NULL,
    @DsMaDaiDoi varchar(200)  = NULL,
    @TuKhoa     nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');

    DECLARE @DDLoc TABLE (Ma varchar(7) PRIMARY KEY);
    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    DECLARE @CoLocDD bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc) THEN 1 ELSE 0 END;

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
      AND (@CoLocDD  = 0     OR EXISTS (SELECT 1 FROM @DDLoc x WHERE x.Ma = cb.MaDaiDoi))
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
-- 14. sp_Web_LayDanhSachAnPhat: Đa chọn Tuần, ĐĐ, Lớp, Phòng + khóa án phạt hết hạn
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachAnPhat]
    @MaDaiDoi      varchar(7)    = NULL,
    @DsMaDaiDoi    varchar(200)  = NULL,
    @MaLCN         varchar(10)   = NULL,
    @DsMaLCN       varchar(500)  = NULL,
    @MaPhong       varchar(5)    = NULL,
    @DsMaPhong     varchar(500)  = NULL,
    @MaHV          varchar(9)    = NULL,
    @MaTuanHieuLuc int           = NULL,
    @DsMaTuan      varchar(200)  = NULL,
    @ChiLayHieuLuc bit           = 0,
    @TuKhoa        nvarchar(100) = NULL,
    @NguoiXem      varchar(10)   = NULL,
    @VaiTroXem     nvarchar(50)  = NULL,
    @NgayHienTai   date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaTuan   = NULLIF(LTRIM(RTRIM(@DsMaTuan)), '');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @MaTuanHienTai int = (
        SELECT TOP 1 MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
          AND @NgayHienTai <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC
    );
    IF @MaTuanHienTai IS NULL
        SELECT TOP 1 @MaTuanHienTai = MaTuan FROM [dbo].[LichTuan] ORDER BY MaTuan DESC;

    IF @MaTuanHieuLuc IS NULL
        SET @MaTuanHieuLuc = @MaTuanHienTai;

    DECLARE @TuanLoc  TABLE (MaTuan int PRIMARY KEY);
    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan)
        SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS int) FROM STRING_SPLIT(@DsMaTuan, ',') WHERE TRY_CAST(LTRIM(RTRIM(value)) AS int) IS NOT NULL;
    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocTuan  bit = CASE WHEN EXISTS (SELECT 1 FROM @TuanLoc)  THEN 1 ELSE 0 END;
    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

    SELECT
        ap.MaAnPhat,
        ap.MaHV,
        hv.HoTen,
        l.MaLCN,
        l.TenLCN,
        p.MaPhong,
        p.TenPhong,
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
            WHEN @MaTuanHieuLuc >= ap.TuTuan AND @MaTuanHieuLuc < (ap.TuTuan + ap.SoTuanCam)
            THEN CAST(1 AS bit) ELSE CAST(0 AS bit)
        END AS DangHieuLuc,
        CASE
            WHEN (ap.TuTuan + ap.SoTuanCam - 1) < @MaTuanHienTai
            THEN CAST(1 AS bit) ELSE CAST(0 AS bit)
        END AS DaHetHieuLuc,
        CASE
            WHEN (ap.TuTuan + ap.SoTuanCam - 1) < @MaTuanHienTai THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'LopTruong' AND ap.NguoiNhap = @NguoiXem THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheSua,
        CASE
            WHEN (ap.TuTuan + ap.SoTuanCam - 1) < @MaTuanHienTai THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'LopTruong' AND ap.NguoiNhap = @NguoiXem THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheXoa
    FROM [dbo].[AnPhatCam] ap
    INNER JOIN [dbo].[HocVien] hv       ON ap.MaHV    = hv.MaHV
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
    INNER JOIN [dbo].[PhongO] p         ON hv.MaPhong = p.MaPhong
    INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
    INNER JOIN [dbo].[LichTuan] ltTu    ON ap.TuTuan  = ltTu.MaTuan
    LEFT  JOIN [dbo].[LichTuan] ltDen   ON (ap.TuTuan + ap.SoTuanCam - 1) = ltDen.MaTuan
    LEFT  JOIN [dbo].[ViPhamCaNhan] vp  ON ap.MaVP    = vp.MaVP
    LEFT  JOIN [dbo].[DanhMucLoi] dm    ON vp.MaLoi   = dm.MaLoi
    LEFT  JOIN [dbo].[CanBo] cbNhap     ON ap.NguoiNhap = cbNhap.MaCB
    LEFT  JOIN [dbo].[HocVien] hvNhap   ON ap.NguoiNhap = hvNhap.MaHV
    WHERE (@MaDaiDoi   IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
      AND (@CoLocDD    = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x WHERE x.Ma = dd.MaDaiDoi))
      AND (@MaLCN      IS NULL OR l.MaLCN     = @MaLCN)
      AND (@CoLocLop   = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x WHERE x.Ma = l.MaLCN))
      AND (@MaPhong    IS NULL OR p.MaPhong   = @MaPhong)
      AND (@CoLocPhong = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x WHERE x.Ma = p.MaPhong))
      AND (@MaHV       IS NULL OR ap.MaHV     = @MaHV)
      AND (
          @CoLocTuan = 0
          OR EXISTS (
              SELECT 1 FROM @TuanLoc tl
              WHERE tl.MaTuan >= ap.TuTuan AND tl.MaTuan < (ap.TuTuan + ap.SoTuanCam)
          )
      )
      AND (
          @ChiLayHieuLuc = 0
          OR (@MaTuanHieuLuc >= ap.TuTuan AND @MaTuanHieuLuc < (ap.TuTuan + ap.SoTuanCam))
      )
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen   LIKE N'%' + @TuKhoa + N'%'
          OR hv.MaHV    LIKE '%'  + @TuKhoa + '%'
          OR l.TenLCN   LIKE N'%' + @TuKhoa + N'%'
          OR p.TenPhong LIKE N'%' + @TuKhoa + N'%'
          OR ap.LyDo    LIKE N'%' + @TuKhoa + N'%'
          OR ISNULL(dm.TenLoi, N'') LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY ap.TuTuan DESC, ap.MaAnPhat DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 15. sp_Web_LayLichSuCamTranhThu: Đa chọn Tuần & Đại đội + khóa gỡ tuần cũ
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayLichSuCamTranhThu]
    @MaDaiDoi    varchar(7)    = NULL,
    @DsMaDaiDoi  varchar(200)  = NULL,
    @MaTuan      int           = NULL,
    @DsMaTuan    varchar(200)  = NULL,
    @TuKhoa      nvarchar(100) = NULL,
    @VaiTroXem   nvarchar(50)  = NULL,
    @NgayHienTai date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);
    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaTuan   = NULLIF(LTRIM(RTRIM(@DsMaTuan)), '');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');

    DECLARE @TuanLoc TABLE (MaTuan int PRIMARY KEY);
    DECLARE @DDLoc   TABLE (Ma varchar(7) PRIMARY KEY);

    IF @DsMaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan)
        SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS int) FROM STRING_SPLIT(@DsMaTuan, ',') WHERE TRY_CAST(LTRIM(RTRIM(value)) AS int) IS NOT NULL;
    ELSE IF @MaTuan IS NOT NULL
        INSERT INTO @TuanLoc (MaTuan) VALUES (@MaTuan);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocTuan bit = CASE WHEN EXISTS (SELECT 1 FROM @TuanLoc) THEN 1 ELSE 0 END;
    DECLARE @CoLocDD   bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)   THEN 1 ELSE 0 END;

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
        CASE WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS TuanDaQua,
        CASE
            WHEN CAST(lt.DenNgayGio AS date) < @NgayHienTai THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND cb.CapQuanLy = 'DaiDoi' THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheGoCam
    FROM [dbo].[CamTranhThuDaiDoi] cdd
    INNER JOIN [dbo].[LichTuan] lt ON cdd.MaTuan   = lt.MaTuan
    INNER JOIN [dbo].[DaiDoi] dd   ON cdd.MaDaiDoi = dd.MaDaiDoi
    INNER JOIN [dbo].[CanBo] cb    ON cdd.NguoiCam = cb.MaCB
    WHERE (@MaDaiDoi  IS NULL OR cdd.MaDaiDoi = @MaDaiDoi)
      AND (@CoLocDD   = 0     OR EXISTS (SELECT 1 FROM @DDLoc   x  WHERE x.Ma      = cdd.MaDaiDoi))
      AND (@CoLocTuan = 0     OR EXISTS (SELECT 1 FROM @TuanLoc tl WHERE tl.MaTuan = cdd.MaTuan))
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
-- 16. sp_Web_LayDanhMucLoi
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhMucLoi]
    @NhomLoi      varchar(20)   = NULL,
    @BaoGomNVCN00 bit           = 0,
    @LaLoiLon     bit           = NULL,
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
-- 17. sp_Web_LayDanhSachTaiKhoan: Đa chọn ĐĐ, Lớp, Phòng + lọc đơn Loại & Trạng thái
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachTaiKhoan]
    @MaDaiDoi      varchar(7)    = NULL,
    @DsMaDaiDoi    varchar(200)  = NULL,
    @MaLCN         varchar(10)   = NULL,
    @DsMaLCN       varchar(500)  = NULL,
    @MaPhong       varchar(5)    = NULL,
    @DsMaPhong     varchar(500)  = NULL,
    @LoaiNguoiDung varchar(8)    = NULL,
    @TrangThai     bit           = NULL,
    @TuKhoa        nvarchar(100) = NULL,
    @NguoiXem      varchar(10)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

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
        l.MaLCN,
        l.TenLCN,
        p.MaPhong,
        p.TenPhong,
        COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi) AS MaDaiDoi,
        COALESCE(ddHV.TenDaiDoi, ddCB.TenDaiDoi, N'Ban Chỉ huy Tiểu đoàn') AS TenDaiDoi,
        tk.TrangThaiHoatDong,
        CASE WHEN tk.TrangThaiHoatDong = 1 THEN N'Đang hoạt động' ELSE N'Đã khóa' END AS TenTrangThai,
        CASE WHEN tk.TenDangNhap = @NguoiXem THEN CAST(0 AS bit) ELSE CAST(1 AS bit) END AS CoTheKhoa
    FROM [dbo].[TaiKhoan] tk
    LEFT JOIN [dbo].[HocVien] hv       ON tk.MaHV     = hv.MaHV
    LEFT JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN    = l.MaLCN
    LEFT JOIN [dbo].[PhongO] p         ON hv.MaPhong  = p.MaPhong
    LEFT JOIN [dbo].[DaiDoi] ddHV      ON l.MaDaiDoi  = ddHV.MaDaiDoi
    LEFT JOIN [dbo].[CanBo] cb         ON tk.MaCB     = cb.MaCB
    LEFT JOIN [dbo].[DaiDoi] ddCB      ON cb.MaDaiDoi = ddCB.MaDaiDoi
    WHERE (@MaDaiDoi      IS NULL OR COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi) = @MaDaiDoi)
      AND (@CoLocDD       = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x WHERE x.Ma = COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi)))
      AND (@MaLCN         IS NULL OR l.MaLCN      = @MaLCN)
      AND (@CoLocLop      = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x WHERE x.Ma = l.MaLCN))
      AND (@MaPhong       IS NULL OR p.MaPhong    = @MaPhong)
      AND (@CoLocPhong    = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x WHERE x.Ma = p.MaPhong))
      AND (@LoaiNguoiDung IS NULL OR tk.LoaiNguoiDung = @LoaiNguoiDung)
      AND (@TrangThai     IS NULL OR tk.TrangThaiHoatDong = @TrangThai)
      AND (
          @TuKhoa IS NULL
          OR tk.TenDangNhap LIKE '%'  + @TuKhoa + '%'
          OR hv.HoTen       LIKE N'%' + @TuKhoa + N'%'
          OR cb.HoTen       LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN       LIKE N'%' + @TuKhoa + N'%'
          OR p.TenPhong     LIKE N'%' + @TuKhoa + N'%'
          OR cb.ChucVu      LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY
        CASE WHEN tk.LoaiNguoiDung = 'CanBo' THEN 0 ELSE 1 END,
        COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi, ''),
        COALESCE(hv.HoTen, cb.HoTen);
END;
GO


/* =========================================================================
   NHÓM 6: 02 CURSOR NGHIỆP VỤ (CHỌN 1 TUẦN + ĐA CHỌN ĐĐ / LỚP / PHÒNG)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 18. sp_TongHopDanhGiaTranhThuTuan (CURSOR 1)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_TongHopDanhGiaTranhThuTuan]
    @MaTuan     int,
    @MaDaiDoi   varchar(7)    = NULL,
    @DsMaDaiDoi varchar(200)  = NULL,
    @MaLCN      varchar(10)   = NULL,
    @DsMaLCN    varchar(500)  = NULL,
    @MaPhong    varchar(5)    = NULL,
    @DsMaPhong  varchar(500)  = NULL,
    @BiCam      bit           = NULL,
    @TuKhoa     nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @TenTuan nvarchar(40), @LoaiTuan varchar(15), @GhiChuTuan nvarchar(200);
    SELECT @TenTuan = TenTuan, @LoaiTuan = LoaiTuan, @GhiChuTuan = GhiChu
    FROM [dbo].[LichTuan]
    WHERE MaTuan = @MaTuan;

    IF @TenTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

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
        WHERE (@MaDaiDoi   IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
          AND (@CoLocDD    = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x WHERE x.Ma = dd.MaDaiDoi))
          AND (@MaLCN      IS NULL OR l.MaLCN     = @MaLCN)
          AND (@CoLocLop   = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x WHERE x.Ma = l.MaLCN))
          AND (@MaPhong    IS NULL OR p.MaPhong   = @MaPhong)
          AND (@CoLocPhong = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x WHERE x.Ma = p.MaPhong))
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
-- 19. sp_CanhBaoViPhamTuan (CURSOR 2)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_CanhBaoViPhamTuan]
    @MaTuan        int,
    @MaDaiDoi      varchar(7)    = NULL,
    @DsMaDaiDoi    varchar(200)  = NULL,
    @MaLCN         varchar(10)   = NULL,
    @DsMaLCN       varchar(500)  = NULL,
    @MaPhong       varchar(5)    = NULL,
    @DsMaPhong     varchar(500)  = NULL,
    @MucCanhBao    tinyint       = NULL,
    @TuMucCanhBao  tinyint       = NULL,
    @TuKhoa        nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa     = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @DsMaDaiDoi = NULLIF(LTRIM(RTRIM(@DsMaDaiDoi)), '');
    SET @DsMaLCN    = NULLIF(LTRIM(RTRIM(@DsMaLCN)), '');
    SET @DsMaPhong  = NULLIF(LTRIM(RTRIM(@DsMaPhong)), '');

    DECLARE @TenTuan nvarchar(40), @LoaiTuan varchar(15);
    SELECT @TenTuan = TenTuan, @LoaiTuan = LoaiTuan
    FROM [dbo].[LichTuan]
    WHERE MaTuan = @MaTuan;

    IF @TenTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    DECLARE @DDLoc    TABLE (Ma varchar(7)  PRIMARY KEY);
    DECLARE @LopLoc   TABLE (Ma varchar(10) PRIMARY KEY);
    DECLARE @PhongLoc TABLE (Ma varchar(5)  PRIMARY KEY);

    IF @DsMaDaiDoi IS NOT NULL
        INSERT INTO @DDLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 7) FROM STRING_SPLIT(@DsMaDaiDoi, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaLCN IS NOT NULL
        INSERT INTO @LopLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 10) FROM STRING_SPLIT(@DsMaLCN, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;
    IF @DsMaPhong IS NOT NULL
        INSERT INTO @PhongLoc (Ma)
        SELECT DISTINCT LEFT(LTRIM(RTRIM(value)), 5) FROM STRING_SPLIT(@DsMaPhong, ',') WHERE NULLIF(LTRIM(RTRIM(value)), '') IS NOT NULL;

    DECLARE @CoLocDD    bit = CASE WHEN EXISTS (SELECT 1 FROM @DDLoc)    THEN 1 ELSE 0 END;
    DECLARE @CoLocLop   bit = CASE WHEN EXISTS (SELECT 1 FROM @LopLoc)   THEN 1 ELSE 0 END;
    DECLARE @CoLocPhong bit = CASE WHEN EXISTS (SELECT 1 FROM @PhongLoc) THEN 1 ELSE 0 END;

    DECLARE @BangCanhBao TABLE (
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
        @cMaPhong   varchar(5),  @cTenPhong  nvarchar(30),
        @cMaHV      varchar(9),  @cHoTen     nvarchar(30),
        @cHeSoDD    decimal(4,2),@cNguongCam decimal(4,2);

    DECLARE cur_CanhBaoViPham CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            dd.MaDaiDoi, dd.TenDaiDoi, l.MaLCN, l.TenLCN,
            hv.MaPhong, p.TenPhong, hv.MaHV, hv.HoTen,
            dd.HeSoDiemCapTieuDoan, dd.NguongDiemCamTranhThu
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
        INNER JOIN [dbo].[PhongO] p         ON hv.MaPhong = p.MaPhong
        INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
        WHERE (@MaDaiDoi   IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
          AND (@CoLocDD    = 0     OR EXISTS (SELECT 1 FROM @DDLoc    x WHERE x.Ma = dd.MaDaiDoi))
          AND (@MaLCN      IS NULL OR l.MaLCN     = @MaLCN)
          AND (@CoLocLop   = 0     OR EXISTS (SELECT 1 FROM @LopLoc   x WHERE x.Ma = l.MaLCN))
          AND (@MaPhong    IS NULL OR p.MaPhong   = @MaPhong)
          AND (@CoLocPhong = 0     OR EXISTS (SELECT 1 FROM @PhongLoc x WHERE x.Ma = p.MaPhong))
          AND (
              @TuKhoa IS NULL
              OR hv.HoTen     LIKE N'%' + @TuKhoa + N'%'
              OR hv.MaHV      LIKE '%'  + @TuKhoa + '%'
              OR l.TenLCN     LIKE N'%' + @TuKhoa + N'%'
              OR p.TenPhong   LIKE N'%' + @TuKhoa + N'%'
              OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
          )
        ORDER BY dd.MaDaiDoi, l.MaLCN, hv.MaHV;

    OPEN cur_CanhBaoViPham;
    FETCH NEXT FROM cur_CanhBaoViPham INTO
        @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
        @cMaPhong, @cTenPhong, @cMaHV, @cHoTen, @cHeSoDD, @cNguongCam;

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
                @cMaPhong, @cTenPhong, @cMaHV, @cHoTen, @SoLoi, @TongQuyDoi, @cNguongCam, @TyLe, @Muc, @Nhan, @ChiTiet
            );
        END;

        FETCH NEXT FROM cur_CanhBaoViPham INTO
            @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
            @cMaPhong, @cTenPhong, @cMaHV, @cHoTen, @cHeSoDD, @cNguongCam;
    END;

    CLOSE cur_CanhBaoViPham;
    DEALLOCATE cur_CanhBaoViPham;

    SELECT *
    FROM @BangCanhBao
    ORDER BY MucCanhBao DESC, TongDiemTruTuan DESC, MaLCN, MaHV;
END;
GO

/* =========================================================================
   CẤP QUYỀN EXECUTE CHO 05 ROLE (20 SP)
   ========================================================================= */
GRANT EXECUTE ON [dbo].[sp_Web_LayThongTinNgayHienTai]  TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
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

/* =========================================================================
   KIỂM THỬ NHANH LỌC PHÂN TẦNG ĐA CHỌN (CHỈ ĐỌC — KHÔNG THAY ĐỔI DỮ LIỆU)
   ========================================================================= */
-- 1. Chọn 2 Đại đội c160,c161 -> SQL trả về đúng các Lớp thuộc 2 ĐĐ đó
EXEC [dbo].[sp_Web_LayDanhSachLop]   @DsMaDaiDoi = 'c160,c161';

-- 2. Chọn Lớp KTPM1_K60 và HTTT1_K60 -> SQL chỉ trả các Phòng có HV thuộc 2 lớp đó (301, 302, 309)
EXEC [dbo].[sp_Web_LayDanhSachPhong] @DsMaDaiDoi = 'c161', @DsMaLCN = 'KTPM1_K60,HTTT1_K60';

-- 3. Lọc quân số & KPI cùng lúc theo 2 phòng ghép 620,309
EXEC [dbo].[sp_Web_LayTongHopQuanSo] @DsMaPhong = '620,309';
EXEC [dbo].[sp_Web_LayQuanSoHocVien] @DsMaPhong = '620,309';

-- 4. Kiểm chứng trần phân quyền: Chỉ huy c160 (@MaDaiDoi='c160') dù truyền @DsMaDaiDoi='c161' vẫn trả 0 dòng
EXEC [dbo].[sp_Web_LayQuanSoHocVien] @MaDaiDoi = 'c160', @DsMaDaiDoi = 'c161';
GO
