/* =========================================================================
   LỚP TRUY VẤN ĐỌC DỮ LIỆU RIÊNG CHO ỨNG DỤNG WEB (WEB READ LAYER)
   Tệp: QuanLyRenLuyenNoiVu_WebQueries.sql
   Đề tài: HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT, NỘI VỤ VÀ ĐÁNH GIÁ ĐIỀU KIỆN TRANH THỦ CỦA HỌC VIÊN
   Cơ sở dữ liệu: QuanLyRenLuyenNoiVu (Microsoft SQL Server)
   Điều kiện tiên quyết: Đã chạy thành công theo thứ tự:
       1. QuanLyRenLuyenNoiVu_Bai1-v2.sql
       2. QuanLyRenLuyenNoiVu_Bai2-v3.sql
       3. QuanLyRenLuyenNoiVu_Bai3-v2.sql
       4. QuanLyRenLuyenNoiVu_Bai4.sql

   MỤC TIÊU:
   - Bảo đảm 100% nguyên tắc "0 dòng truy vấn SQL viết tay trên ứng dụng Web":
     Backend FastAPI chỉ gọi EXEC sp_... (18 SP Bài 3 cho Ghi/Cursor + 17 SP tệp này cho Đọc).
   - Chuẩn hóa sẵn toàn bộ tên gọi tiếng Việt (TenDaiDoi, TenLCN, TenPhong, TenLoi, TenNhomLoi,
     TenCapCham, TenNguoiGhiNhan...) để giao diện Web ẩn toàn bộ mã hệ thống.
   - Tính sẵn các cờ kiểm soát giao diện (CoTheSua, CoTheXoa, CoTheGoCam, CoTheChinhSua, CoTheKhoa)
     để Frontend khóa checkbox / nút bấm ngay trên danh sách tích chọn nhiều.

   DANH SÁCH 17 STORED PROCEDURE ĐỌC DỮ LIỆU (sp_Web_*):
   - Nhóm 1 – Danh mục ngữ cảnh & Bộ lọc (04 SP):
       1.  sp_Web_LayDanhSachTuan            (Danh sách tuần công tác + đánh dấu tuần hiện tại)
       2.  sp_Web_LayDanhSachDaiDoi          (Danh sách ĐĐ + tham số + quân số + trạng thái cấm tại tuần)
       3.  sp_Web_LayDanhSachLop             (Danh sách Lớp chuyên ngành + quân số + Lớp trưởng)
       4.  sp_Web_LayDanhSachPhong           (Danh sách Phòng ở + quân số Có mặt/Vắng + cờ Phòng ghép)
   - Nhóm 2 – Quân số & Hồ sơ cá nhân (03 SP):
       5.  sp_Web_LayQuanSoHocVien           (Danh sách học viên lọc linh hoạt theo ĐĐ/Lớp/Phòng/Trạng thái/Từ khóa)
       6.  sp_Web_LayTongHopQuanSo           (Thẻ KPI quân số: Tổng, Có mặt, Tranh thủ, Đi viện, Công tác, Nghỉ phép)
       7.  sp_Web_LayHoSoTuanHocVien         (Trang chủ cá nhân: Nhãn Xanh/Đỏ, điểm/ngưỡng, % ngưỡng, lý do)
   - Nhóm 3 – Chi tiết vi phạm & Nhật ký kíp trực (02 SP):
       8.  sp_Web_LayChiTietViPhamCaNhan     (Chi tiết lỗi cá nhân + cờ CoTheSua/CoTheXoa theo kíp trực & phân cấp)
       9.  sp_Web_LayChiTietViPhamPhong      (Chi tiết lỗi phòng + số HV liên đới + cờ CoTheSua/CoTheXoa)
   - Nhóm 4 – Thống kê thi đua (02 SP):
       10. sp_Web_LayBangXepHangDaiDoi       (Xếp hạng Đại đội mặt bằng 1x + số HV đủ điều kiện tranh thủ)
       11. sp_Web_LayBangXepHangLop          (Xếp hạng nội bộ các Lớp từ fn_BangXepHangThiDuaLop)
   - Nhóm 5 – Lịch trực ban, Án phạt, Lệnh cấm, Danh mục lỗi & Tài khoản (06 SP):
       12. sp_Web_LayLichTrucBan             (Lịch trực ban 2 cấp cho bảng 7 ngày + cờ CoTheChinhSua)
       13. sp_Web_LayDanhSachCanBoTrucTD     (Cán bộ đủ điều kiện trực ban Tiểu đoàn — loại Thủ trưởng TĐ)
       14. sp_Web_LayDanhSachAnPhat          (Danh sách án phạt + DenTuan + tên lỗi gốc + cờ CoTheSua/CoTheXoa)
       15. sp_Web_LayLichSuCamTranhThu       (Lịch sử cấm 2 cấp + cờ CoTheGoCam chặn ĐĐ gỡ lệnh TĐ)
       16. sp_Web_LayDanhMucLoi              (Danh mục lỗi kèm TenNhomLoi tiếng Việt + cờ CoTheXoa)
       17. sp_Web_LayDanhSachTaiKhoan        (Danh sách tài khoản kèm cờ CoTheKhoa chặn tự khóa mình)
   ========================================================================= */

USE [QuanLyRenLuyenNoiVu];
GO

/* =========================================================================
   NHÓM 1: DANH MỤC NGỮ CẢNH VÀ BỘ LỌC ĐƠN VỊ (SP 01 – SP 04)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 1. sp_Web_LayDanhSachTuan: Danh sách tuần công tác cho Topbar & quản lý lịch tuần
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachTuan]
    @NgayHienTai date = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

    DECLARE @MaTuanHienTai int = (
        SELECT TOP 1 MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
          AND @NgayHienTai <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC
    );

    -- Nếu ngày hiện tại chưa rơi vào tuần nào thì lấy tuần mới nhất làm mặc định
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
    ORDER BY lt.MaTuan DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 2. sp_Web_LayDanhSachDaiDoi: Danh sách Đại đội kèm tham số, quân số & trạng thái cấm tại @MaTuan
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachDaiDoi]
    @MaDaiDoi  varchar(7)   = NULL,
    @MaTuan    int          = NULL,
    @VaiTroXem nvarchar(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
        -- Cờ kiểm soát checkbox/nút Gỡ lệnh cấm: Chỉ huy ĐĐ không được gỡ lệnh của Thủ trưởng TĐ
        CASE
            WHEN cdd.MaCamDD IS NULL THEN CAST(0 AS bit)
            WHEN @VaiTroXem = N'ThuTruongTieuDoan' THEN CAST(1 AS bit)
            WHEN @VaiTroXem = N'ChiHuyDaiDoi' AND cb.CapQuanLy = 'DaiDoi' THEN CAST(1 AS bit)
            ELSE CAST(0 AS bit)
        END AS CoTheGoCam,
        -- Cờ kiểm soát checkbox/nút Bật lệnh cấm: Chỉ huy ĐĐ không được ghi đè lệnh của Thủ trưởng TĐ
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
    ORDER BY dd.MaDaiDoi;
END;
GO

-- -------------------------------------------------------------------------
-- 3. sp_Web_LayDanhSachLop: Danh sách Lớp chuyên ngành kèm quân số & Lớp trưởng
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachLop]
    @MaDaiDoi varchar(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
    INNER JOIN [dbo].[DaiDoi] dd ON l.MaDaiDoi    = dd.MaDaiDoi
    LEFT  JOIN [dbo].[HocVien] lt ON l.MaLopTruong = lt.MaHV
    LEFT  JOIN [dbo].[HocVien] hv ON l.MaLCN       = hv.MaLCN
    WHERE (@MaDaiDoi IS NULL OR l.MaDaiDoi = @MaDaiDoi)
    GROUP BY l.MaLCN, l.TenLCN, l.MaDaiDoi, dd.TenDaiDoi, l.MaLopTruong, lt.HoTen
    ORDER BY l.MaDaiDoi, l.TenLCN;
END;
GO

-- -------------------------------------------------------------------------
-- 4. sp_Web_LayDanhSachPhong: Danh sách Phòng ở kèm tóm tắt quân số & cờ Phòng ghép
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachPhong]
    @MaDaiDoi varchar(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
    INNER JOIN [dbo].[DaiDoi] dd ON p.MaDaiDoi = dd.MaDaiDoi
    LEFT  JOIN [dbo].[HocVien] hv ON p.MaPhong = hv.MaPhong
    WHERE (@MaDaiDoi IS NULL OR p.MaDaiDoi = @MaDaiDoi)
    GROUP BY p.MaPhong, p.TenPhong, p.MaDaiDoi, dd.TenDaiDoi, p.SucChua
    ORDER BY p.MaDaiDoi, p.MaPhong;
END;
GO


/* =========================================================================
   NHÓM 2: QUÂN SỐ VÀ HỒ SƠ CÁ NHÂN (SP 05 – SP 07)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 5. sp_Web_LayQuanSoHocVien: Danh sách học viên (quân số, list tích chọn, xem thành viên phòng)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayQuanSoHocVien]
    @MaDaiDoi  varchar(7)    = NULL,
    @MaLCN     varchar(10)   = NULL,
    @MaPhong   varchar(5)    = NULL,
    @TrangThai nvarchar(20)  = NULL,
    @TuKhoa    nvarchar(100) = NULL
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
    WHERE (@MaDaiDoi  IS NULL OR dd.MaDaiDoi  = @MaDaiDoi)
      AND (@MaLCN     IS NULL OR l.MaLCN      = @MaLCN)
      AND (@MaPhong   IS NULL OR p.MaPhong    = @MaPhong)
      AND (@TrangThai IS NULL OR hv.TrangThai = @TrangThai)
      AND (
          @TuKhoa IS NULL
          OR hv.HoTen    LIKE N'%' + @TuKhoa + N'%'
          OR hv.MaHV     LIKE '%'  + @TuKhoa + '%'
          OR p.TenPhong  LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN    LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY dd.MaDaiDoi, l.TenLCN, hv.HoTen, hv.MaHV;
END;
GO

-- -------------------------------------------------------------------------
-- 6. sp_Web_LayTongHopQuanSo: Thẻ KPI quân số theo Đại đội hoặc toàn Tiểu đoàn
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayTongHopQuanSo]
    @MaDaiDoi varchar(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        COUNT(hv.MaHV)                                               AS TongQuanSo,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Có mặt'    THEN 1 ELSE 0 END), 0) AS SoCoMat,
        ISNULL(SUM(CASE WHEN hv.TrangThai <> N'Có mặt'   THEN 1 ELSE 0 END), 0) AS SoVangMat,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Tranh thủ' THEN 1 ELSE 0 END), 0) AS SoTranhThu,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Đi viện'   THEN 1 ELSE 0 END), 0) AS SoDiVien,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Công tác'  THEN 1 ELSE 0 END), 0) AS SoCongTac,
        ISNULL(SUM(CASE WHEN hv.TrangThai = N'Nghỉ phép' THEN 1 ELSE 0 END), 0) AS SoNghiPhep
    FROM [dbo].[HocVien] hv
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
    WHERE (@MaDaiDoi IS NULL OR l.MaDaiDoi = @MaDaiDoi);
END;
GO

-- -------------------------------------------------------------------------
-- 7. sp_Web_LayHoSoTuanHocVien: Tổng quan tuần của 1 học viên (Trang chủ HV & tra cứu sâu)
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
-- 8. sp_Web_LayChiTietViPhamCaNhan: Danh sách lỗi cá nhân + cờ CoTheSua / CoTheXoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayChiTietViPhamCaNhan]
    @MaTuan       int          = NULL,
    @MaDaiDoi     varchar(7)   = NULL,
    @MaLCN        varchar(10)  = NULL,
    @MaHV         varchar(9)   = NULL,
    @CapCham      varchar(8)   = NULL,
    @NguoiGhiNhan varchar(10)  = NULL,
    @NgayGhiNhan  date         = NULL,
    @ChiLayLoiGoc bit          = 0,    -- 1 = Loại trừ NVCN00 (dùng cho bảng quản lý/nhật ký lỗi cá nhân)
    @NguoiXem     varchar(10)  = NULL,
    @VaiTroXem    nvarchar(50) = NULL, -- 'ThuTruongTieuDoan' | 'ChiHuyDaiDoi' | 'TrucBanDaiDoi' | 'TrucBanTieuDoan' | 'TroLyTieuDoan' | 'LopTruong' | 'HocVien'
    @NgayHienTai  date         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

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
        -- Cờ kiểm soát nút Sửa (trùng khớp 100% logic sp_SuaViPhamTrongKipTruc)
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
        -- Cờ kiểm soát checkbox Xóa (trùng khớp 100% logic sp_XoaViPhamTrongKipTruc)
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
      AND (@MaHV         IS NULL OR vp.MaHV         = @MaHV)
      AND (@CapCham      IS NULL OR vp.CapCham      = @CapCham)
      AND (@NguoiGhiNhan IS NULL OR vp.NguoiGhiNhan = @NguoiGhiNhan)
      AND (@NgayGhiNhan  IS NULL OR CAST(vp.ThoiGianViPham AS date) = @NgayGhiNhan)
      AND (@ChiLayLoiGoc = 0     OR (vp.MaVPPGoc IS NULL AND vp.MaLoi <> 'NVCN00'))
    ORDER BY vp.ThoiGianViPham DESC, vp.MaVP DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 9. sp_Web_LayChiTietViPhamPhong: Danh sách lỗi nội vụ tập thể phòng + cờ CoTheSua / CoTheXoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayChiTietViPhamPhong]
    @MaTuan       int          = NULL,
    @MaDaiDoi     varchar(7)   = NULL,
    @MaPhong      varchar(5)   = NULL,
    @CapCham      varchar(8)   = NULL,
    @NguoiGhiNhan varchar(10)  = NULL,
    @NgayGhiNhan  date         = NULL,
    @NguoiXem     varchar(10)  = NULL,
    @VaiTroXem    nvarchar(50) = NULL,
    @NgayHienTai  date         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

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
        -- Cờ kiểm soát nút Sửa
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
        -- Cờ kiểm soát checkbox Xóa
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
    ORDER BY vpp.ThoiGianCham DESC, vpp.MaVPP DESC;
END;
GO


/* =========================================================================
   NHÓM 4: THỐNG KÊ THI ĐUA (SP 10 – SP 11)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 10. sp_Web_LayBangXepHangDaiDoi: Bảng xếp hạng các Đại đội (mặt bằng mặc định 1x)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayBangXepHangDaiDoi]
    @MaTuan int
AS
BEGIN
    SET NOCOUNT ON;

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
    ORDER BY XepHangToanTieuDoan, dd.TenDaiDoi;
END;
GO

-- -------------------------------------------------------------------------
-- 11. sp_Web_LayBangXepHangLop: Bảng xếp hạng nội bộ các Lớp (gọi fn_BangXepHangThiDuaLop)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayBangXepHangLop]
    @MaTuan   int,
    @MaDaiDoi varchar(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT *
    FROM [dbo].[fn_BangXepHangThiDuaLop](@MaDaiDoi, @MaTuan)
    ORDER BY MaDaiDoi, XepHangTrongDaiDoi, TenLCN;
END;
GO


/* =========================================================================
   NHÓM 5: LỊCH TRỰC BAN, ÁN PHẠT, LỆNH CẤM, DANH MỤC LỖI & TÀI KHOẢN (SP 12 – SP 17)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 12. sp_Web_LayLichTrucBan: Lịch trực ban 2 cấp cho bảng 7 ngày hoặc theo tháng
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayLichTrucBan]
    @CapTruc     varchar(8),         -- 'DaiDoi' | 'TieuDoan'
    @MaDaiDoi    varchar(7) = NULL,
    @TuNgay      date       = NULL,
    @DenNgay     date       = NULL,
    @NgayHienTai date       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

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
    ORDER BY ltb.NgayTruc ASC;
END;
GO

-- -------------------------------------------------------------------------
-- 13. sp_Web_LayDanhSachCanBoTrucTD: Danh sách cán bộ đủ điều kiện trực ban Tiểu đoàn
--     (Trợ lý Tiểu đoàn & Cán bộ Đại đội — loại bỏ hoàn toàn Thủ trưởng Tiểu đoàn)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachCanBoTrucTD]
    @TuKhoa nvarchar(100) = NULL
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
      AND (
          @TuKhoa IS NULL
          OR cb.HoTen   LIKE N'%' + @TuKhoa + N'%'
          OR cb.ChucVu  LIKE N'%' + @TuKhoa + N'%'
          OR dd.TenDaiDoi LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY cb.CapQuanLy DESC, cb.MaDaiDoi, cb.HoTen;
END;
GO

-- -------------------------------------------------------------------------
-- 14. sp_Web_LayDanhSachAnPhat: Danh sách án phạt cấm + DenTuan + cờ CoTheSua/CoTheXoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhSachAnPhat]
    @MaDaiDoi       varchar(7)   = NULL,
    @MaLCN          varchar(10)  = NULL,
    @MaHV           varchar(9)   = NULL,
    @MaTuanHieuLuc  int          = NULL, -- Truyền @MaTuan để đánh dấu & lọc án phạt đang hiệu lực
    @ChiLayHieuLuc  bit          = 0,
    @NguoiXem       varchar(10)  = NULL,
    @VaiTroXem      nvarchar(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
        -- Cờ kiểm soát Sửa/Xóa (khớp sp_QuanLyAnPhatCam)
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
    INNER JOIN [dbo].[HocVien] hv       ON ap.MaHV   = hv.MaHV
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN  = l.MaLCN
    INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
    INNER JOIN [dbo].[LichTuan] ltTu    ON ap.TuTuan = ltTu.MaTuan
    LEFT  JOIN [dbo].[LichTuan] ltDen   ON (ap.TuTuan + ap.SoTuanCam - 1) = ltDen.MaTuan
    LEFT  JOIN [dbo].[ViPhamCaNhan] vp  ON ap.MaVP   = vp.MaVP
    LEFT  JOIN [dbo].[DanhMucLoi] dm    ON vp.MaLoi  = dm.MaLoi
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
    ORDER BY ap.TuTuan DESC, ap.MaAnPhat DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 15. sp_Web_LayLichSuCamTranhThu: Lịch sử lệnh cấm riêng Đại đội + cờ CoTheGoCam
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayLichSuCamTranhThu]
    @MaDaiDoi  varchar(7)   = NULL,
    @MaTuan    int          = NULL,
    @VaiTroXem nvarchar(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
    ORDER BY cdd.MaTuan DESC, cdd.NgayCapNhat DESC;
END;
GO

-- -------------------------------------------------------------------------
-- 16. sp_Web_LayDanhMucLoi: Danh mục lỗi chuẩn tiếng Việt + cờ CoTheXoa
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_Web_LayDanhMucLoi]
    @NhomLoi      varchar(20) = NULL, -- 'ViPham' | 'NoiVuCaNhan' | 'NoiVuTapThe' | 'CaNhan' (gồm ViPham + NoiVuCaNhan)
    @BaoGomNVCN00 bit         = 0     -- 0 = Ẩn NVCN00 (dùng cho List chấm lỗi); 1 = Hiện đủ (dùng cho màn hình Thủ trưởng TĐ)
AS
BEGIN
    SET NOCOUNT ON;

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
    ORDER BY
        CASE dm.NhomLoi WHEN 'ViPham' THEN 1 WHEN 'NoiVuCaNhan' THEN 2 ELSE 3 END,
        dm.LaLoiLon DESC,
        dm.DiemTru DESC,
        dm.TenLoi;
END;
GO

-- -------------------------------------------------------------------------
-- 17. sp_Web_LayDanhSachTaiKhoan: Danh sách tài khoản (Chỉ huy ĐĐ / Thủ trưởng TĐ) + cờ CoTheKhoa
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
    LEFT JOIN [dbo].[HocVien] hv       ON tk.MaHV      = hv.MaHV
    LEFT JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN     = l.MaLCN
    LEFT JOIN [dbo].[DaiDoi] ddHV      ON l.MaDaiDoi   = ddHV.MaDaiDoi
    LEFT JOIN [dbo].[CanBo] cb         ON tk.MaCB      = cb.MaCB
    LEFT JOIN [dbo].[DaiDoi] ddCB      ON cb.MaDaiDoi  = ddCB.MaDaiDoi
    WHERE (@MaDaiDoi      IS NULL OR COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi) = @MaDaiDoi)
      AND (@LoaiNguoiDung IS NULL OR tk.LoaiNguoiDung = @LoaiNguoiDung)
      AND (@TrangThai     IS NULL OR tk.TrangThaiHoatDong = @TrangThai)
      AND (
          @TuKhoa IS NULL
          OR tk.TenDangNhap LIKE '%'  + @TuKhoa + '%'
          OR hv.HoTen       LIKE N'%' + @TuKhoa + N'%'
          OR cb.HoTen       LIKE N'%' + @TuKhoa + N'%'
          OR l.TenLCN       LIKE N'%' + @TuKhoa + N'%'
      )
    ORDER BY
        CASE WHEN tk.LoaiNguoiDung = 'CanBo' THEN 0 ELSE 1 END,
        COALESCE(ddHV.MaDaiDoi, ddCB.MaDaiDoi, ''),
        COALESCE(hv.HoTen, cb.HoTen);
END;
GO


/* =========================================================================
   PHÂN QUYỀN THỰC THI (GRANT EXECUTE) 17 SP ĐỌC DỮ LIỆU CHO 05 ROLE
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
GO


/* =========================================================================
   KIỂM THỬ NHANH LỚP ĐỌC DỮ LIỆU WEB (CHỈ ĐỌC — KHÔNG THAY ĐỔI DỮ LIỆU)
   ========================================================================= */

EXEC [dbo].[sp_Web_LayDanhSachTuan]         @NgayHienTai = '2026-11-25';
EXEC [dbo].[sp_Web_LayDanhSachDaiDoi]       @MaTuan = 2, @VaiTroXem = N'ThuTruongTieuDoan';
EXEC [dbo].[sp_Web_LayDanhSachPhong]        @MaDaiDoi = 'c160';
EXEC [dbo].[sp_Web_LayTongHopQuanSo]        @MaDaiDoi = 'c160';
EXEC [dbo].[sp_Web_LayHoSoTuanHocVien]      @MaHV = '202400016', @MaTuan = 4;
EXEC [dbo].[sp_Web_LayChiTietViPhamCaNhan]  @MaTuan = 4, @MaDaiDoi = 'c160', @VaiTroXem = N'ChiHuyDaiDoi';
EXEC [dbo].[sp_Web_LayBangXepHangDaiDoi]    @MaTuan = 4;
EXEC [dbo].[sp_Web_LayDanhSachCanBoTrucTD];
EXEC [dbo].[sp_Web_LayDanhMucLoi]           @NhomLoi = 'CaNhan', @BaoGomNVCN00 = 0;
EXEC [dbo].[sp_Web_LayDanhSachTaiKhoan]     @NguoiXem = 'CB012';
GO
