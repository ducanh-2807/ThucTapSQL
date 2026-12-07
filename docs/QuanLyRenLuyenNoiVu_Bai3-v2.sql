/* =========================================================================
   BÀI THỰC TẬP 3: LẬP TRÌNH THỦ TỤC LƯU TRỮ (STORED PROCEDURE) VÀ CON TRỎ (CURSOR) (PHIÊN BẢN V2)
   Đề tài: HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT, NỘI VỤ VÀ ĐÁNH GIÁ ĐIỀU KIỆN TRANH THỦ CỦA HỌC VIÊN
   Cơ sở dữ liệu: QuanLyRenLuyenNoiVu (Microsoft SQL Server)
   Điều kiện tiên quyết: Đã chạy thành công QuanLyRenLuyenNoiVu_Bai1-v2.sql và QuanLyRenLuyenNoiVu_Bai2-v3.sql

   QUY MÔ CÀI ĐẶT: 18 STORED PROCEDURE (GỒM 02 CURSOR NGHIỆP VỤ) + PHÂN QUYỀN 05 ROLE + KỊCH BẢN KIỂM THỬ
   - Nhóm 1 – Tài khoản & Đồng bộ hệ thống (04 SP):
       1.  sp_DangNhap                     (Xác thực, đồng bộ lịch & trả VaiTroThucTe + CapTrucBanHomNay)
       2.  sp_DoiMatKhau                   (Đổi mật khẩu cá nhân)
       3.  sp_DongBoLichHeThong            (Tự sinh tuần mới Thứ 2–CN & đồng bộ cờ trực ban hôm nay)
       4.  sp_QuanLyTaiKhoan               (Reset mật khẩu về SĐT & Khóa/Mở khóa tài khoản)
   - Nhóm 2 – Quân số, Cấu hình, Danh mục lỗi & Lịch trực (06 SP):
       5.  sp_CapNhatQuanSoHocVien         (Đổi trạng thái quân số từng dòng / đặt tất cả về Có mặt)
       6.  sp_CauHinhThamSoDaiDoi          (Chỉ huy ĐĐ chỉnh hệ số nội bộ & ngưỡng cấm của riêng ĐĐ)
       7.  sp_QuanLyDanhMucLoi             (Thủ trưởng TĐ Thêm/Sửa/Xóa DanhMucLoi; tự sinh MaLoi & CapLoi; bảo vệ NVCN00)
       8.  sp_QuanLyLichTuan               (Thủ trưởng TĐ tạo tuần mới & bật/tắt cấm toàn Tiểu đoàn)
       9.  sp_QuanLyCamTranhThuDaiDoi      (Bật/Gỡ lệnh cấm riêng ĐĐ; chặn ĐĐ gỡ lệnh của Thủ trưởng TĐ)
       10. sp_QuanLyLichTrucBan            (Thêm/Sửa UPSERT/Xóa lịch trực 2 cấp từ hôm nay trở đi)
   - Nhóm 3 – Chấm nội vụ, Sửa/Xóa lỗi & Quản lý Án phạt (05 SP):
       11. sp_GhiNhanViPhamCaNhan          (Chấm lỗi cá nhân trong danh mục chuẩn, kiểm tra kíp trực)
       12. sp_GhiNhanViPhamPhong           (Chấm lỗi phòng ghép, tự tách NVCN00 cho người Có mặt)
       13. sp_SuaViPhamTrongKipTruc        (Sửa lỗi cá nhân: HV/Mã lỗi/Ghi chú; lỗi phòng: Mã lỗi)
       14. sp_XoaViPhamTrongKipTruc        (Xóa lỗi trong kíp trực/thẩm quyền; chặn xóa lẻ NVCN00)
       15. sp_QuanLyAnPhatCam              (Thêm/Sửa/Xóa án phạt cấm — Lớp trưởng & Chỉ huy ĐĐ)
   - Nhóm 4 – Thống kê thi đua & 02 Cursor nghiệp vụ (03 SP):
       16. sp_CapNhatThongKeTuan           (Đồng bộ ThongKeLop theo hệ số ĐĐ & ThongKeDaiDoi 1x)
       17. sp_TongHopDanhGiaTranhThuTuan   (CURSOR 1: Đánh giá 05 tiêu chí gắn Nhãn Xanh / Nhãn Đỏ)
       18. sp_CanhBaoViPhamTuan            (CURSOR 2: Quét & phân loại 04 mức cảnh báo kỷ luật)
   ========================================================================= */

USE [QuanLyRenLuyenNoiVu];
GO

/* =========================================================================
   NHÓM 1: TÀI KHOẢN VÀ ĐỒNG BỘ HỆ THỐNG (SP 01 – SP 04)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- SP 03 (Tạo trước để sp_DangNhap và sp_QuanLyLichTrucBan có thể gọi):
-- sp_DongBoLichHeThong: Tự động sinh tuần mới & đồng bộ cờ trực ban hôm nay
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_DongBoLichHeThong]
    @NgayHienTai date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS DATE);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Bước 1: Kiểm tra @NgayHienTai đã thuộc tuần nào trong LichTuan chưa; nếu chưa thì tự sinh tuần mới (Thứ 2 – CN)
        IF NOT EXISTS (
            SELECT 1
            FROM [dbo].[LichTuan]
            WHERE @NgayHienTai >= CAST(TuNgayGio AS DATE)
              AND @NgayHienTai <= CAST(DenNgayGio AS DATE)
        )
        BEGIN
            -- Tính ngày Thứ Hai đầu tuần độc lập hoàn toàn với thiết lập @@DATEFIRST
            DECLARE @ThuHai     date     = DATEADD(DAY, -((DATEPART(WEEKDAY, @NgayHienTai) + @@DATEFIRST - 2) % 7), @NgayHienTai);
            DECLARE @ChuNhat    date     = DATEADD(DAY, 6, @ThuHai);
            DECLARE @TuNgayGio  datetime = CAST(@ThuHai AS DATETIME);
            DECLARE @DenNgayGio datetime = DATEADD(SECOND, 86399, CAST(@ChuNhat AS DATETIME)); -- 23:59:59 Chủ Nhật

            -- Chỉ chèn nếu khoảng Thứ 2 – CN không chồng lấn với tuần đã có
            IF NOT EXISTS (
                SELECT 1
                FROM [dbo].[LichTuan]
                WHERE @TuNgayGio <= DenNgayGio AND @DenNgayGio >= TuNgayGio
            )
            BEGIN
                DECLARE @SoTuanKeTiep int = ISNULL((SELECT COUNT(*) FROM [dbo].[LichTuan]), 0) + 1;
                DECLARE @TenTuanMoi nvarchar(40) =
                    N'Tuần ' + CAST(@SoTuanKeTiep AS NVARCHAR(10))
                    + N' (' + FORMAT(@ThuHai, 'dd/MM') + N' - ' + FORMAT(@ChuNhat, 'dd/MM') + N')';

                INSERT INTO [dbo].[LichTuan] (TenTuan, TuNgayGio, DenNgayGio, LoaiTuan, GhiChu)
                VALUES (@TenTuanMoi, @TuNgayGio, @DenNgayGio, 'BinhThuong', N'Tự động khởi tạo theo lịch hệ thống');
            END;
        END;

        -- Bước 2: Đồng bộ cờ LaTrucBanDaiDoi của bảng HocVien theo LichTrucBan ngày @NgayHienTai
        UPDATE [dbo].[HocVien]
        SET LaTrucBanDaiDoi = 0
        WHERE LaTrucBanDaiDoi = 1;

        UPDATE hv
        SET hv.LaTrucBanDaiDoi = 1
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LichTrucBan] ltb
            ON hv.MaHV = ltb.MaHV
        WHERE ltb.CapTruc = 'DaiDoi'
          AND ltb.NgayTruc = @NgayHienTai;

        -- Bước 3: Đồng bộ cờ LaTrucBanTieuDoan của bảng CanBo theo LichTrucBan ngày @NgayHienTai
        -- (Hạ cờ cũ trước để tránh vi phạm Filtered UNIQUE Index UX_CanBo_MotTrucBanTieuDoan)
        UPDATE [dbo].[CanBo]
        SET LaTrucBanTieuDoan = 0
        WHERE LaTrucBanTieuDoan = 1;

        UPDATE cb
        SET cb.LaTrucBanTieuDoan = 1
        FROM [dbo].[CanBo] cb
        INNER JOIN [dbo].[LichTrucBan] ltb
            ON cb.MaCB = ltb.MaCB
        WHERE ltb.CapTruc = 'TieuDoan'
          AND ltb.NgayTruc = @NgayHienTai;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -------------------------------------------------------------------------
-- SP 01: sp_DangNhap — Xác thực đăng nhập, tự đồng bộ lịch & trả vai trò thực tế
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_DangNhap]
    @TenDangNhap varchar(10),
    @MatKhau     nvarchar(50),
    @NgayHienTai date = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MatKhauDB         nvarchar(50);
    DECLARE @TrangThaiHoatDong bit;
    DECLARE @LoaiNguoiDung     varchar(8);

    SELECT
        @MatKhauDB         = MatKhau,
        @TrangThaiHoatDong = TrangThaiHoatDong,
        @LoaiNguoiDung     = LoaiNguoiDung
    FROM [dbo].[TaiKhoan]
    WHERE TenDangNhap = @TenDangNhap;

    IF @MatKhauDB IS NULL
        THROW 50001, N'Tên đăng nhập không tồn tại trong hệ thống.', 1;

    IF @TrangThaiHoatDong = 0
        THROW 50002, N'Tài khoản này đang bị khóa. Vui lòng liên hệ Chỉ huy Đại đội hoặc Thủ trưởng Tiểu đoàn.', 1;

    IF @MatKhauDB <> @MatKhau
        THROW 50003, N'Mật khẩu đăng nhập không chính xác.', 1;

    -- Tự động đồng bộ tuần hiện tại và cờ trực ban trong ngày
    EXEC [dbo].[sp_DongBoLichHeThong] @NgayHienTai = @NgayHienTai;

    IF @LoaiNguoiDung = 'HocVien'
    BEGIN
        SELECT
            tk.TenDangNhap,
            tk.LoaiNguoiDung,
            hv.MaHV,
            CAST(NULL AS varchar(10)) AS MaCB,
            hv.HoTen,
            hv.CapBac,
            CASE WHEN hv.LaLopTruong = 1 THEN N'Lớp trưởng' ELSE N'Học viên' END AS ChucVu,
            dd.MaTieuDoan,
            dd.MaDaiDoi,
            dd.TenDaiDoi,
            l.MaLCN,
            l.TenLCN,
            hv.MaPhong,
            hv.LaLopTruong,
            hv.LaTrucBanDaiDoi,
            CAST(0 AS bit) AS LaTrucBanTieuDoan,
            hv.TrangThai,
            CASE WHEN hv.LaLopTruong = 1 THEN 'LopTruong' ELSE 'HocVien' END AS VaiTroThucTe,
            CASE WHEN hv.LaTrucBanDaiDoi = 1 THEN 'DaiDoi' ELSE NULL END     AS CapTrucBanHomNay
        FROM [dbo].[TaiKhoan] tk
        INNER JOIN [dbo].[HocVien] hv       ON tk.MaHV    = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
        INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
        WHERE tk.TenDangNhap = @TenDangNhap;
    END
    ELSE
    BEGIN
        SELECT
            tk.TenDangNhap,
            tk.LoaiNguoiDung,
            CAST(NULL AS varchar(9)) AS MaHV,
            cb.MaCB,
            cb.HoTen,
            cb.CapBac,
            cb.ChucVu,
            cb.MaTieuDoan,
            cb.MaDaiDoi,
            ISNULL(dd.TenDaiDoi, td.TenTieuDoan) AS TenDaiDoi,
            CAST(NULL AS varchar(10))  AS MaLCN,
            CAST(NULL AS nvarchar(30)) AS TenLCN,
            CAST(NULL AS varchar(5))   AS MaPhong,
            CAST(0 AS bit)             AS LaLopTruong,
            CAST(0 AS bit)             AS LaTrucBanDaiDoi,
            cb.LaTrucBanTieuDoan,
            N'Có mặt'                  AS TrangThai,
            CASE
                WHEN cb.CapQuanLy = 'TieuDoan' AND cb.ChucVu NOT LIKE N'%Trợ lý%' THEN 'ThuTruongTieuDoan'
                WHEN cb.CapQuanLy = 'TieuDoan'                                    THEN 'TroLyTieuDoan'
                ELSE 'ChiHuyDaiDoi'
            END AS VaiTroThucTe,
            CASE WHEN cb.LaTrucBanTieuDoan = 1 THEN 'TieuDoan' ELSE NULL END AS CapTrucBanHomNay
        FROM [dbo].[TaiKhoan] tk
        INNER JOIN [dbo].[CanBo] cb     ON tk.MaCB       = cb.MaCB
        INNER JOIN [dbo].[TieuDoan] td  ON cb.MaTieuDoan = td.MaTieuDoan
        LEFT  JOIN [dbo].[DaiDoi] dd    ON cb.MaDaiDoi   = dd.MaDaiDoi
        WHERE tk.TenDangNhap = @TenDangNhap;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- SP 02: sp_DoiMatKhau — Đổi mật khẩu cá nhân cho mọi tài khoản
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_DoiMatKhau]
    @TenDangNhap varchar(10),
    @MatKhauCu   nvarchar(50),
    @MatKhauMoi  nvarchar(50)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MatKhauDB         nvarchar(50);
    DECLARE @TrangThaiHoatDong bit;

    SELECT
        @MatKhauDB         = MatKhau,
        @TrangThaiHoatDong = TrangThaiHoatDong
    FROM [dbo].[TaiKhoan]
    WHERE TenDangNhap = @TenDangNhap;

    IF @MatKhauDB IS NULL
        THROW 50004, N'Tài khoản không tồn tại.', 1;

    IF @TrangThaiHoatDong = 0
        THROW 50005, N'Tài khoản đang bị khóa, không thể đổi mật khẩu.', 1;

    IF @MatKhauDB <> @MatKhauCu
        THROW 50006, N'Mật khẩu hiện tại không chính xác.', 1;

    IF @MatKhauMoi IS NULL OR LEN(LTRIM(RTRIM(@MatKhauMoi))) < 6
        THROW 50007, N'Mật khẩu mới phải có tối thiểu 6 ký tự.', 1;

    IF @MatKhauMoi = @MatKhauCu
        THROW 50008, N'Mật khẩu mới không được trùng với mật khẩu cũ.', 1;

    UPDATE [dbo].[TaiKhoan]
    SET MatKhau = @MatKhauMoi
    WHERE TenDangNhap = @TenDangNhap;

    SELECT N'Đổi mật khẩu thành công.' AS ThongBao;
END;
GO

-- -------------------------------------------------------------------------
-- SP 04: sp_QuanLyTaiKhoan — Reset mật khẩu về SĐT & Khóa/Mở khóa tài khoản
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyTaiKhoan]
    @TenDangNhapMucTieu varchar(10),
    @HanhDong           varchar(20), -- 'ResetMatKhau' | 'KhoaMoTaiKhoan'
    @TrangThaiMoi       bit = NULL,  -- 1 = Mở khóa | 0 = Khóa (khi HanhDong = 'KhoaMoTaiKhoan')
    @NguoiThaoTac       varchar(10)
AS
BEGIN
    SET NOCOUNT ON;

    IF @HanhDong NOT IN ('ResetMatKhau', 'KhoaMoTaiKhoan')
        THROW 50009, N'Hành động không hợp lệ. Chỉ chấp nhận ResetMatKhau hoặc KhoaMoTaiKhoan.', 1;

    -- Kiểm tra thẩm quyền người thao tác (Chỉ huy ĐĐ hoặc Thủ trưởng TĐ)
    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi' THEN 1 ELSE 0 END;

    IF @LaThuTruongTD = 0 AND @LaChiHuyDD = 0
        THROW 50010, N'Chỉ Thủ trưởng Tiểu đoàn hoặc Chỉ huy Đại đội mới có quyền quản lý tài khoản.', 1;

    -- Kiểm tra tài khoản mục tiêu
    DECLARE @LoaiMucTieu varchar(8), @MaHVMucTieu varchar(9), @MaCBMucTieu varchar(10);
    SELECT @LoaiMucTieu = LoaiNguoiDung, @MaHVMucTieu = MaHV, @MaCBMucTieu = MaCB
    FROM [dbo].[TaiKhoan]
    WHERE TenDangNhap = @TenDangNhapMucTieu;

    IF @LoaiMucTieu IS NULL
        THROW 50011, N'Không tìm thấy tài khoản mục tiêu.', 1;

    -- Nếu là Chỉ huy Đại đội: chỉ được thao tác tài khoản học viên thuộc đúng Đại đội mình
    IF @LaChiHuyDD = 1
    BEGIN
        IF @LoaiMucTieu <> 'HocVien'
            THROW 50012, N'Chỉ huy Đại đội chỉ được quản lý tài khoản của học viên thuộc Đại đội mình.', 1;

        IF NOT EXISTS (
            SELECT 1
            FROM [dbo].[HocVien] hv
            INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
            WHERE hv.MaHV = @MaHVMucTieu AND l.MaDaiDoi = @MaDaiDoiCB
        )
            THROW 50013, N'Học viên này không thuộc Đại đội do bạn quản lý.', 1;
    END;

    IF @HanhDong = 'ResetMatKhau'
    BEGIN
        DECLARE @SDTMacDinh varchar(10);
        IF @LoaiMucTieu = 'HocVien'
            SELECT @SDTMacDinh = SoDienThoai FROM [dbo].[HocVien] WHERE MaHV = @MaHVMucTieu;
        ELSE
            SELECT @SDTMacDinh = SoDienThoai FROM [dbo].[CanBo] WHERE MaCB = @MaCBMucTieu;

        UPDATE [dbo].[TaiKhoan]
        SET MatKhau = @SDTMacDinh
        WHERE TenDangNhap = @TenDangNhapMucTieu;

        SELECT N'Đã cấp lại mật khẩu mặc định theo số điện thoại cho tài khoản ' + @TenDangNhapMucTieu AS ThongBao;
    END
    ELSE
    BEGIN
        IF @TrangThaiMoi IS NULL
            THROW 50014, N'Vui lòng truyền @TrangThaiMoi (1 = Mở khóa, 0 = Khóa).', 1;

        IF @TenDangNhapMucTieu = @NguoiThaoTac AND @TrangThaiMoi = 0
            THROW 50015, N'Không thể tự khóa chính tài khoản đang đăng nhập.', 1;

        UPDATE [dbo].[TaiKhoan]
        SET TrangThaiHoatDong = @TrangThaiMoi
        WHERE TenDangNhap = @TenDangNhapMucTieu;

        SELECT CASE WHEN @TrangThaiMoi = 1
                    THEN N'Đã mở khóa tài khoản ' + @TenDangNhapMucTieu
                    ELSE N'Đã khóa tài khoản '   + @TenDangNhapMucTieu END AS ThongBao;
    END;
END;
GO


/* =========================================================================
   NHÓM 4 (TẠO TRƯỚC SP 16 sp_CapNhatThongKeTuan ĐỂ CÁC SP NHÓM 2–3 GỌI ĐỒNG BỘ)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- SP 16: sp_CapNhatThongKeTuan — Đồng bộ ThongKeLop (hệ số nội bộ ĐĐ) & ThongKeDaiDoi (1x)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_CapNhatThongKeTuan]
    @MaTuan int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan)
        THROW 50050, N'Tuần công tác không tồn tại trong hệ thống.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1) Đồng bộ bảng ThongKeLop: cấp Đại đội tính 1x, cấp Tiểu đoàn nhân DaiDoi.HeSoDiemCapTieuDoan
        ;WITH DiemTheoLop AS (
            SELECT
                l.MaLCN,
                COUNT(DISTINCT hv.MaHV) AS QuanSo,
                ISNULL(SUM(CASE WHEN vp.CapCham = 'DaiDoi'   THEN vp.DiemTruApDung ELSE 0 END), 0.00) AS DiemDD,
                ISNULL(SUM(CASE WHEN vp.CapCham = 'TieuDoan' THEN vp.DiemTruApDung ELSE 0 END), 0.00) AS DiemTDGoc,
                dd.HeSoDiemCapTieuDoan
            FROM [dbo].[LopChuyenNganh] l
            INNER JOIN [dbo].[DaiDoi] dd       ON l.MaDaiDoi = dd.MaDaiDoi
            INNER JOIN [dbo].[HocVien] hv      ON l.MaLCN    = hv.MaLCN
            LEFT  JOIN [dbo].[ViPhamCaNhan] vp ON hv.MaHV    = vp.MaHV AND vp.MaTuan = @MaTuan
            GROUP BY l.MaLCN, dd.HeSoDiemCapTieuDoan
        ),
        NguonLop AS (
            SELECT
                MaLCN,
                QuanSo,
                CAST(DiemDD AS DECIMAL(8,2)) AS TongDD,
                CAST(DiemTDGoc * HeSoDiemCapTieuDoan AS DECIMAL(8,2)) AS TongTD,
                CAST(DiemDD + DiemTDGoc * HeSoDiemCapTieuDoan AS DECIMAL(8,2)) AS TongAll,
                CAST((DiemDD + DiemTDGoc * HeSoDiemCapTieuDoan) * 1.0 / QuanSo AS DECIMAL(8,3)) AS DiemTB
            FROM DiemTheoLop
            WHERE QuanSo > 0
        )
        MERGE [dbo].[ThongKeLop] AS tgt
        USING NguonLop AS src
           ON tgt.MaLCN = src.MaLCN AND tgt.MaTuan = @MaTuan
        WHEN MATCHED THEN
            UPDATE SET
                tgt.QuanSoThoiDiem         = src.QuanSo,
                tgt.TongDiemTruCapDaiDoi   = src.TongDD,
                tgt.TongDiemTruCapTieuDoan = src.TongTD,
                tgt.TongDiemTru            = src.TongAll,
                tgt.DiemTrungBinh          = src.DiemTB,
                tgt.CapNhatLanCuoi         = GETDATE()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (MaLCN, MaTuan, QuanSoThoiDiem, TongDiemTruCapDaiDoi, TongDiemTruCapTieuDoan, TongDiemTru, DiemTrungBinh, CapNhatLanCuoi)
            VALUES (src.MaLCN, @MaTuan, src.QuanSo, src.TongDD, src.TongTD, src.TongAll, src.DiemTB, GETDATE());

        -- 2) Đồng bộ bảng ThongKeDaiDoi: mọi Đại đội tính mặc định 1x trên CapCham = 'TieuDoan', loại bỏ NVCN00 (MaVPPGoc IS NULL)
        ;WITH QuanSoDD AS (
            SELECT l.MaDaiDoi, COUNT(hv.MaHV) AS QuanSo
            FROM [dbo].[HocVien] hv
            INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
            GROUP BY l.MaDaiDoi
        ),
        DiemTapTheDD AS (
            SELECT p.MaDaiDoi, SUM(vpp.DiemTruApDung) AS DiemTT
            FROM [dbo].[ViPhamNoiVuPhong] vpp
            INNER JOIN [dbo].[PhongO] p ON vpp.MaPhong = p.MaPhong
            WHERE vpp.MaTuan = @MaTuan AND vpp.CapCham = 'TieuDoan'
            GROUP BY p.MaDaiDoi
        ),
        DiemCaNhanDD AS (
            SELECT l.MaDaiDoi, SUM(vp.DiemTruApDung) AS DiemCN
            FROM [dbo].[ViPhamCaNhan] vp
            INNER JOIN [dbo].[HocVien] hv       ON vp.MaHV  = hv.MaHV
            INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
            WHERE vp.MaTuan = @MaTuan
              AND vp.CapCham = 'TieuDoan'
              AND vp.MaVPPGoc IS NULL -- Không tính trùng lỗi liên đới NVCN00
            GROUP BY l.MaDaiDoi
        ),
        NguonDD AS (
            SELECT
                qs.MaDaiDoi,
                qs.QuanSo,
                CAST(ISNULL(tt.DiemTT, 0.00) AS DECIMAL(8,2)) AS TongTT,
                CAST(ISNULL(cn.DiemCN, 0.00) AS DECIMAL(8,2)) AS TongCN,
                CAST(ISNULL(tt.DiemTT, 0.00) + ISNULL(cn.DiemCN, 0.00) AS DECIMAL(8,2)) AS TongAll,
                CAST((ISNULL(tt.DiemTT, 0.00) + ISNULL(cn.DiemCN, 0.00)) * 1.0 / qs.QuanSo AS DECIMAL(8,3)) AS DiemTB
            FROM QuanSoDD qs
            LEFT JOIN DiemTapTheDD tt ON qs.MaDaiDoi = tt.MaDaiDoi
            LEFT JOIN DiemCaNhanDD cn ON qs.MaDaiDoi = cn.MaDaiDoi
            WHERE qs.QuanSo > 0
        )
        MERGE [dbo].[ThongKeDaiDoi] AS tgt
        USING NguonDD AS src
           ON tgt.MaDaiDoi = src.MaDaiDoi AND tgt.MaTuan = @MaTuan
        WHEN MATCHED THEN
            UPDATE SET
                tgt.QuanSoThoiDiem    = src.QuanSo,
                tgt.TongDiemTruTapThe = src.TongTT,
                tgt.TongDiemTruCaNhan = src.TongCN,
                tgt.TongDiemTru       = src.TongAll,
                tgt.DiemTrungBinh     = src.DiemTB,
                tgt.CapNhatLanCuoi    = GETDATE()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (MaDaiDoi, MaTuan, QuanSoThoiDiem, TongDiemTruTapThe, TongDiemTruCaNhan, TongDiemTru, DiemTrungBinh, CapNhatLanCuoi)
            VALUES (src.MaDaiDoi, @MaTuan, src.QuanSo, src.TongTT, src.TongCN, src.TongAll, src.DiemTB, GETDATE());

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


/* =========================================================================
   NHÓM 2: QUÂN SỐ, CẤU HÌNH, DANH MỤC LỖI VÀ LỊCH TRỰC BAN (SP 05 – SP 10)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- SP 05: sp_CapNhatQuanSoHocVien — Chỉ huy ĐĐ cập nhật trạng thái Có mặt/Vắng mặt (auto-save / reset cả ĐĐ)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_CapNhatQuanSoHocVien]
    @MaHV               varchar(9)   = NULL,
    @TrangThai          nvarchar(20) = NULL,
    @DatMacDinhCaDaiDoi bit          = 0,
    @NguoiThaoTac       varchar(10)
AS
BEGIN
    SET NOCOUNT ON;

    -- Kiểm tra thẩm quyền: chỉ Chỉ huy Đại đội
    DECLARE @MaDaiDoiCB varchar(7);
    SELECT @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac AND CapQuanLy = 'DaiDoi';

    IF @MaDaiDoiCB IS NULL
        THROW 50016, N'Chỉ Chỉ huy Đại đội mới có quyền cập nhật trạng thái quân số.', 1;

    IF @DatMacDinhCaDaiDoi = 1
    BEGIN
        UPDATE hv
        SET hv.TrangThai = N'Có mặt'
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE l.MaDaiDoi = @MaDaiDoiCB;

        SELECT N'Đã đặt toàn bộ quân số Đại đội ' + @MaDaiDoiCB + N' về trạng thái Có mặt.' AS ThongBao;
        RETURN;
    END;

    -- Cập nhật đơn lẻ 1 học viên (auto-save từng dòng trên giao diện)
    IF @MaHV IS NULL OR @TrangThai IS NULL
        THROW 50017, N'Vui lòng cung cấp đầy đủ @MaHV và @TrangThai.', 1;

    IF @TrangThai NOT IN (N'Có mặt', N'Tranh thủ', N'Đi viện', N'Công tác', N'Nghỉ phép')
        THROW 50018, N'Trạng thái quân số không hợp lệ (chỉ nhận: Có mặt, Tranh thủ, Đi viện, Công tác, Nghỉ phép).', 1;

    IF NOT EXISTS (
        SELECT 1
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE hv.MaHV = @MaHV AND l.MaDaiDoi = @MaDaiDoiCB
    )
        THROW 50019, N'Học viên không tồn tại hoặc không thuộc Đại đội do bạn quản lý.', 1;

    UPDATE [dbo].[HocVien]
    SET TrangThai = @TrangThai
    WHERE MaHV = @MaHV;

    SELECT N'Đã cập nhật trạng thái quân số học viên ' + @MaHV + N' sang [' + @TrangThai + N'].' AS ThongBao;
END;
GO

-- -------------------------------------------------------------------------
-- SP 06: sp_CauHinhThamSoDaiDoi — Chỉ huy ĐĐ chỉnh HeSoDiemCapTieuDoan & NguongDiemCamTranhThu
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_CauHinhThamSoDaiDoi]
    @MaDaiDoi      varchar(7),
    @HeSoDiem      decimal(4,2) = NULL,
    @NguongDiemCam decimal(4,2) = NULL,
    @NguoiCapNhat  varchar(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @HeSoDiem IS NULL AND @NguongDiemCam IS NULL
        THROW 50020, N'Cần cung cấp ít nhất một tham số cần cập nhật (@HeSoDiem hoặc @NguongDiemCam).', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [dbo].[CanBo]
        WHERE MaCB = @NguoiCapNhat AND CapQuanLy = 'DaiDoi' AND MaDaiDoi = @MaDaiDoi
    )
        THROW 50021, N'Chỉ Chỉ huy thuộc đúng Đại đội mới được phép cấu hình tham số nội bộ của Đại đội đó.', 1;

    IF @HeSoDiem IS NOT NULL AND @HeSoDiem < 1.00
        THROW 50022, N'Hệ số nhân điểm cấp Tiểu đoàn của Đại đội phải lớn hơn hoặc bằng 1.00.', 1;

    IF @NguongDiemCam IS NOT NULL AND @NguongDiemCam <= 0
        THROW 50023, N'Ngưỡng điểm cấm tranh thủ tuần phải lớn hơn 0.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @HeSoCu decimal(4,2);
        SELECT @HeSoCu = HeSoDiemCapTieuDoan FROM [dbo].[DaiDoi] WHERE MaDaiDoi = @MaDaiDoi;

        UPDATE [dbo].[DaiDoi]
        SET HeSoDiemCapTieuDoan   = ISNULL(@HeSoDiem, HeSoDiemCapTieuDoan),
            NguongDiemCamTranhThu = ISNULL(@NguongDiemCam, NguongDiemCamTranhThu)
        WHERE MaDaiDoi = @MaDaiDoi;

        -- Nếu hệ số thay đổi và Trigger #15 (Bài 4) chưa cài đặt thì chủ động đồng bộ lại ThongKeLop của riêng Đại đội này
        IF @HeSoDiem IS NOT NULL AND @HeSoDiem <> @HeSoCu
           AND OBJECT_ID(N'dbo.trg_DongBoThongKe_HeSoDaiDoi', N'TR') IS NULL
        BEGIN
            ;WITH DiemMoi AS (
                SELECT
                    tk.MaTKLop,
                    tk.QuanSoThoiDiem,
                    ISNULL(SUM(CASE WHEN vp.CapCham = 'DaiDoi'   THEN vp.DiemTruApDung ELSE 0 END), 0.00) AS DiemDD,
                    ISNULL(SUM(CASE WHEN vp.CapCham = 'TieuDoan' THEN vp.DiemTruApDung ELSE 0 END), 0.00) AS DiemTDGoc
                FROM [dbo].[ThongKeLop] tk
                INNER JOIN [dbo].[LopChuyenNganh] l ON tk.MaLCN = l.MaLCN
                LEFT  JOIN [dbo].[HocVien] hv       ON l.MaLCN  = hv.MaLCN
                LEFT  JOIN [dbo].[ViPhamCaNhan] vp  ON hv.MaHV  = vp.MaHV AND vp.MaTuan = tk.MaTuan
                WHERE l.MaDaiDoi = @MaDaiDoi
                GROUP BY tk.MaTKLop, tk.QuanSoThoiDiem
            )
            UPDATE tk
            SET tk.TongDiemTruCapDaiDoi   = CAST(dm.DiemDD AS DECIMAL(8,2)),
                tk.TongDiemTruCapTieuDoan = CAST(dm.DiemTDGoc * @HeSoDiem AS DECIMAL(8,2)),
                tk.TongDiemTru            = CAST(dm.DiemDD + dm.DiemTDGoc * @HeSoDiem AS DECIMAL(8,2)),
                tk.DiemTrungBinh          = CAST((dm.DiemDD + dm.DiemTDGoc * @HeSoDiem) * 1.0 / dm.QuanSoThoiDiem AS DECIMAL(8,3)),
                tk.CapNhatLanCuoi         = GETDATE()
            FROM [dbo].[ThongKeLop] tk
            INNER JOIN DiemMoi dm ON tk.MaTKLop = dm.MaTKLop;
        END;

        COMMIT TRANSACTION;

        SELECT MaDaiDoi, TenDaiDoi, HeSoDiemCapTieuDoan, NguongDiemCamTranhThu
        FROM [dbo].[DaiDoi]
        WHERE MaDaiDoi = @MaDaiDoi;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -------------------------------------------------------------------------
-- SP 07: sp_QuanLyDanhMucLoi — Thủ trưởng TĐ ban hành (Thêm/Sửa/Xóa) danh mục lỗi chuẩn
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyDanhMucLoi]
    @HanhDong     varchar(10),          -- 'Them' | 'Sua' | 'Xoa'
    @MaLoi        varchar(10)   = NULL, -- Cho phép NULL khi 'Them' để tự sinh VPxx / NVCNxx / NVTTxx
    @TenLoi       nvarchar(100) = NULL,
    @NhomLoi      varchar(20)   = NULL,
    @CapLoi       varchar(8)    = NULL, -- Cho phép NULL khi 'Them' để tự gán mặc định theo nhóm lỗi
    @DiemTru      decimal(4,2)  = NULL,
    @LaLoiLon     bit           = NULL,
    @NguoiThaoTac varchar(10)
AS
BEGIN
    SET NOCOUNT ON;

    IF @HanhDong NOT IN ('Them', 'Sua', 'Xoa')
        THROW 50024, N'Hành động không hợp lệ. Chỉ chấp nhận Them, Sua hoặc Xoa.', 1;

    -- Khóa cứng chỉ Thủ trưởng Tiểu đoàn (không phải Trợ lý)
    IF NOT EXISTS (
        SELECT 1 FROM [dbo].[CanBo]
        WHERE MaCB = @NguoiThaoTac AND CapQuanLy = 'TieuDoan' AND ChucVu NOT LIKE N'%Trợ lý%'
    )
        THROW 50025, N'Chỉ Thủ trưởng Tiểu đoàn mới có quyền ban hành, sửa hoặc xóa Danh mục lỗi.', 1;

    IF @HanhDong = 'Them'
    BEGIN
        IF NULLIF(LTRIM(RTRIM(@TenLoi)), N'') IS NULL
            THROW 50027, N'Tên lỗi không được để trống.', 1;

        IF @NhomLoi NOT IN ('ViPham', 'NoiVuCaNhan', 'NoiVuTapThe')
            THROW 50028, N'Nhóm lỗi không hợp lệ (chỉ nhận: ViPham, NoiVuCaNhan, NoiVuTapThe).', 1;

        IF @DiemTru IS NULL OR @DiemTru <= 0
            THROW 50030, N'Điểm trừ mặc định phải lớn hơn 0.', 1;

        -- Tự gán CapLoi mặc định nếu giao diện ẩn cột Cấp lỗi
        IF NULLIF(LTRIM(RTRIM(@CapLoi)), '') IS NULL
            SET @CapLoi = CASE WHEN @NhomLoi = 'NoiVuTapThe' THEN 'DaiDoi' ELSE 'HocVien' END;
        ELSE IF @CapLoi NOT IN ('Lop', 'DaiDoi', 'TieuDoan', 'HocVien')
            THROW 50029, N'Cấp lỗi không hợp lệ (chỉ nhận: Lop, DaiDoi, TieuDoan, HocVien).', 1;

        -- Tự động sinh MaLoi theo tiền tố nhóm lỗi nếu @MaLoi truyền NULL hoặc rỗng
        IF NULLIF(LTRIM(RTRIM(@MaLoi)), '') IS NULL
        BEGIN
            DECLARE @TienTo varchar(6) = CASE
                WHEN @NhomLoi = 'ViPham'      THEN 'VP'
                WHEN @NhomLoi = 'NoiVuCaNhan' THEN 'NVCN'
                ELSE 'NVTT'
            END;
            DECLARE @DoDaiTienTo int = LEN(@TienTo);
            DECLARE @SoLonNhat int = ISNULL((
                SELECT MAX(TRY_CAST(SUBSTRING(MaLoi, @DoDaiTienTo + 1, 10) AS INT))
                FROM [dbo].[DanhMucLoi]
                WHERE MaLoi LIKE @TienTo + '[0-9]%'
                  AND TRY_CAST(SUBSTRING(MaLoi, @DoDaiTienTo + 1, 10) AS INT) IS NOT NULL
            ), 0);

            IF @SoLonNhat + 1 >= 100
                SET @MaLoi = @TienTo + CAST(@SoLonNhat + 1 AS varchar(6));
            ELSE
                SET @MaLoi = @TienTo + RIGHT('00' + CAST(@SoLonNhat + 1 AS varchar(6)), 2);
        END
        ELSE
        BEGIN
            SET @MaLoi = UPPER(LTRIM(RTRIM(@MaLoi)));
            IF EXISTS (SELECT 1 FROM [dbo].[DanhMucLoi] WHERE MaLoi = @MaLoi)
                THROW 50026, N'Mã lỗi đã tồn tại trong Danh mục lỗi.', 1;
        END;

        INSERT INTO [dbo].[DanhMucLoi] (MaLoi, TenLoi, NhomLoi, CapLoi, DiemTru, LaLoiLon)
        VALUES (@MaLoi, LTRIM(RTRIM(@TenLoi)), @NhomLoi, @CapLoi, @DiemTru, ISNULL(@LaLoiLon, 0));

        SELECT @MaLoi AS MaLoiMoi, @CapLoi AS CapLoiApDung, N'Đã ban hành lỗi mới: ' + LTRIM(RTRIM(@TenLoi)) AS ThongBao;
    END
    ELSE IF @HanhDong = 'Sua'
    BEGIN
        IF NULLIF(LTRIM(RTRIM(@MaLoi)), '') IS NULL OR NOT EXISTS (SELECT 1 FROM [dbo].[DanhMucLoi] WHERE MaLoi = @MaLoi)
            THROW 50031, N'Không tìm thấy mã lỗi cần cập nhật.', 1;

        -- Bảo vệ mã quy ước hệ thống NVCN00
        IF @MaLoi = 'NVCN00' AND @NhomLoi IS NOT NULL AND @NhomLoi <> 'NoiVuCaNhan'
            THROW 50032, N'Không được đổi NhomLoi của mã lỗi quy ước hệ thống NVCN00.', 1;

        IF @NhomLoi IS NOT NULL AND @NhomLoi NOT IN ('ViPham', 'NoiVuCaNhan', 'NoiVuTapThe')
            THROW 50028, N'Nhóm lỗi không hợp lệ.', 1;

        IF @CapLoi IS NOT NULL AND @CapLoi NOT IN ('Lop', 'DaiDoi', 'TieuDoan', 'HocVien')
            THROW 50029, N'Cấp lỗi không hợp lệ.', 1;

        IF @DiemTru IS NOT NULL AND @DiemTru <= 0
            THROW 50030, N'Điểm trừ mặc định phải lớn hơn 0.', 1;

        UPDATE [dbo].[DanhMucLoi]
        SET TenLoi   = ISNULL(NULLIF(LTRIM(RTRIM(@TenLoi)), N''), TenLoi),
            NhomLoi  = ISNULL(@NhomLoi,  NhomLoi),
            CapLoi   = ISNULL(@CapLoi,   CapLoi),
            DiemTru  = ISNULL(@DiemTru,  DiemTru),
            LaLoiLon = ISNULL(@LaLoiLon, LaLoiLon)
        WHERE MaLoi = @MaLoi;

        SELECT @MaLoi AS MaLoi, N'Đã cập nhật lỗi ' + @MaLoi + N' (các vi phạm lịch sử vẫn giữ nguyên DiemTruApDung).' AS ThongBao;
    END
    ELSE -- Xoa
    BEGIN
        IF @MaLoi = 'NVCN00'
            THROW 50033, N'Không được phép xóa mã lỗi liên đới quy ước hệ thống NVCN00.', 1;

        IF NULLIF(LTRIM(RTRIM(@MaLoi)), '') IS NULL OR NOT EXISTS (SELECT 1 FROM [dbo].[DanhMucLoi] WHERE MaLoi = @MaLoi)
            THROW 50031, N'Không tìm thấy mã lỗi cần xóa.', 1;

        IF EXISTS (SELECT 1 FROM [dbo].[ViPhamCaNhan] WHERE MaLoi = @MaLoi)
           OR EXISTS (SELECT 1 FROM [dbo].[ViPhamNoiVuPhong] WHERE MaLoi = @MaLoi)
            THROW 50034, N'Mã lỗi đã phát sinh dữ liệu lịch sử vi phạm, không được phép xóa.', 1;

        DELETE FROM [dbo].[DanhMucLoi] WHERE MaLoi = @MaLoi;
        SELECT @MaLoi AS MaLoi, N'Đã xóa lỗi ' + @MaLoi + N' khỏi Danh mục lỗi.' AS ThongBao;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- SP 08: sp_QuanLyLichTuan — Thủ trưởng TĐ tạo tuần mới & bật/tắt cấm toàn Tiểu đoàn
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyLichTuan]
    @MaTuan       int           = NULL, -- NULL = Tạo tuần mới; khác NULL = Cập nhật tuần đã có
    @TenTuan      nvarchar(40)  = NULL,
    @TuNgayGio    datetime      = NULL,
    @DenNgayGio   datetime      = NULL,
    @LoaiTuan     varchar(15)   = 'BinhThuong',
    @GhiChu       nvarchar(200) = NULL,
    @NguoiThaoTac varchar(10)
AS
BEGIN
    SET NOCOUNT ON;

    -- Khóa cứng chỉ Thủ trưởng Tiểu đoàn
    IF NOT EXISTS (
        SELECT 1 FROM [dbo].[CanBo]
        WHERE MaCB = @NguoiThaoTac AND CapQuanLy = 'TieuDoan' AND ChucVu NOT LIKE N'%Trợ lý%'
    )
        THROW 50035, N'Chỉ Thủ trưởng Tiểu đoàn mới có quyền quản lý Lịch tuần và lệnh cấm toàn Tiểu đoàn.', 1;

    IF @LoaiTuan NOT IN ('BinhThuong', 'CamTranhThu')
        THROW 50036, N'Loại tuần chỉ chấp nhận BinhThuong hoặc CamTranhThu.', 1;

    IF @MaTuan IS NULL
    BEGIN
        IF NULLIF(LTRIM(RTRIM(@TenTuan)), N'') IS NULL OR @TuNgayGio IS NULL OR @DenNgayGio IS NULL
            THROW 50037, N'Khi tạo tuần mới cần nhập đủ TenTuan, TuNgayGio và DenNgayGio.', 1;

        IF @DenNgayGio <= @TuNgayGio
            THROW 50038, N'Thời điểm kết thúc tuần phải lớn hơn thời điểm bắt đầu tuần.', 1;

        IF EXISTS (
            SELECT 1 FROM [dbo].[LichTuan]
            WHERE @TuNgayGio <= DenNgayGio AND @DenNgayGio >= TuNgayGio
        )
            THROW 50039, N'Khoảng thời gian của tuần mới bị chồng lấn với một tuần đã tồn tại.', 1;

        INSERT INTO [dbo].[LichTuan] (TenTuan, TuNgayGio, DenNgayGio, LoaiTuan, GhiChu)
        VALUES (@TenTuan, @TuNgayGio, @DenNgayGio, @LoaiTuan, @GhiChu);

        SELECT CAST(SCOPE_IDENTITY() AS INT) AS MaTuanMoi, N'Đã tạo tuần công tác mới thành công.' AS ThongBao;
    END
    ELSE
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan)
            THROW 50040, N'Không tìm thấy tuần công tác cần cập nhật.', 1;

        DECLARE @TuMoi  datetime = ISNULL(@TuNgayGio,  (SELECT TuNgayGio  FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan));
        DECLARE @DenMoi datetime = ISNULL(@DenNgayGio, (SELECT DenNgayGio FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan));

        IF @DenMoi <= @TuMoi
            THROW 50038, N'Thời điểm kết thúc tuần phải lớn hơn thời điểm bắt đầu tuần.', 1;

        IF EXISTS (
            SELECT 1 FROM [dbo].[LichTuan]
            WHERE MaTuan <> @MaTuan AND @TuMoi <= DenNgayGio AND @DenMoi >= TuNgayGio
        )
            THROW 50039, N'Khoảng thời gian cập nhật bị chồng lấn với một tuần khác.', 1;

        UPDATE [dbo].[LichTuan]
        SET TenTuan    = ISNULL(NULLIF(LTRIM(RTRIM(@TenTuan)), N''), TenTuan),
            TuNgayGio  = @TuMoi,
            DenNgayGio = @DenMoi,
            LoaiTuan   = @LoaiTuan,
            GhiChu     = @GhiChu
        WHERE MaTuan = @MaTuan;

        SELECT @MaTuan AS MaTuan, @LoaiTuan AS LoaiTuan, N'Đã cập nhật lịch tuần công tác.' AS ThongBao;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- SP 09: sp_QuanLyCamTranhThuDaiDoi — Bật/Gỡ lệnh cấm riêng ĐĐ (khóa ĐĐ không gỡ lệnh của Thủ trưởng TĐ)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyCamTranhThuDaiDoi]
    @MaDaiDoi     varchar(7),
    @MaTuan       int,
    @HanhDong     varchar(10),   -- 'Bat' | 'Go'
    @LyDo         nvarchar(200) = NULL,
    @NguoiThaoTac varchar(10)
AS
BEGIN
    SET NOCOUNT ON;

    IF @HanhDong NOT IN ('Bat', 'Go')
        THROW 50041, N'Hành động chỉ chấp nhận Bat hoặc Go.', 1;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[DaiDoi] WHERE MaDaiDoi = @MaDaiDoi)
        THROW 50042, N'Đại đội không tồn tại.', 1;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan)
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    -- Kiểm tra thẩm quyền: Thủ trưởng Tiểu đoàn HOẶC Chỉ huy đúng Đại đội
    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi'   AND @MaDaiDoiCB = @MaDaiDoi        THEN 1 ELSE 0 END;

    IF @LaThuTruongTD = 0 AND @LaChiHuyDD = 0
        THROW 50043, N'Chỉ Thủ trưởng Tiểu đoàn hoặc Chỉ huy thuộc đúng Đại đội mới có quyền cấu hình lệnh cấm tranh thủ của Đại đội.', 1;

    -- Kiểm tra lệnh cấm hiện tại (nếu có) xem do cấp nào ban hành
    DECLARE @NguoiCamCu varchar(10), @CapNguoiCamCu varchar(8);
    SELECT @NguoiCamCu = cdd.NguoiCam, @CapNguoiCamCu = cb.CapQuanLy
    FROM [dbo].[CamTranhThuDaiDoi] cdd
    INNER JOIN [dbo].[CanBo] cb ON cdd.NguoiCam = cb.MaCB
    WHERE cdd.MaDaiDoi = @MaDaiDoi AND cdd.MaTuan = @MaTuan;

    IF @HanhDong = 'Bat'
    BEGIN
        IF NULLIF(LTRIM(RTRIM(@LyDo)), N'') IS NULL
            THROW 50044, N'Bắt buộc phải nhập lý do khi ban hành lệnh cấm tranh thủ Đại đội.', 1;

        IF @NguoiCamCu IS NOT NULL
        BEGIN
            IF @CapNguoiCamCu = 'TieuDoan' AND @LaChiHuyDD = 1
                THROW 50045, N'Lệnh cấm hiện tại do Thủ trưởng Tiểu đoàn ban hành, cấp Đại đội không được ghi đè.', 1;

            UPDATE [dbo].[CamTranhThuDaiDoi]
            SET LyDo = @LyDo, NguoiCam = @NguoiThaoTac, NgayCapNhat = GETDATE()
            WHERE MaDaiDoi = @MaDaiDoi AND MaTuan = @MaTuan;

            SELECT N'Đã cập nhật lệnh cấm tranh thủ cho Đại đội ' + @MaDaiDoi + N' tại Tuần ' + CAST(@MaTuan AS NVARCHAR(10)) AS ThongBao;
        END
        ELSE
        BEGIN
            INSERT INTO [dbo].[CamTranhThuDaiDoi] (MaDaiDoi, MaTuan, LyDo, NguoiCam, NgayCapNhat)
            VALUES (@MaDaiDoi, @MaTuan, @LyDo, @NguoiThaoTac, GETDATE());

            SELECT N'Đã ban hành lệnh cấm tranh thủ cho Đại đội ' + @MaDaiDoi + N' tại Tuần ' + CAST(@MaTuan AS NVARCHAR(10)) AS ThongBao;
        END;
    END
    ELSE -- 'Go'
    BEGIN
        IF @NguoiCamCu IS NULL
            THROW 50046, N'Đại đội này hiện không có lệnh cấm tranh thủ riêng tại tuần đã chọn.', 1;

        -- QUY TẮC ĐIỀU LỆNH CHỐT: Chỉ huy Đại đội KHÔNG được gỡ lệnh do Thủ trưởng Tiểu đoàn ban hành
        IF @CapNguoiCamCu = 'TieuDoan' AND @LaChiHuyDD = 1
            THROW 50047, N'Cấp Đại đội không được phép gỡ lệnh cấm tranh thủ do Thủ trưởng Tiểu đoàn ban hành.', 1;

        DELETE FROM [dbo].[CamTranhThuDaiDoi]
        WHERE MaDaiDoi = @MaDaiDoi AND MaTuan = @MaTuan;

        SELECT N'Đã gỡ lệnh cấm tranh thủ riêng của Đại đội ' + @MaDaiDoi + N' tại Tuần ' + CAST(@MaTuan AS NVARCHAR(10)) AS ThongBao;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- SP 10: sp_QuanLyLichTrucBan — Thêm / Sửa (UPSERT) / Xóa lịch trực 2 cấp (từ hôm nay trở đi)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyLichTrucBan]
    @HanhDong      varchar(10), -- 'Them' | 'Sua' | 'Xoa'
    @NgayTruc      date,
    @CapTruc       varchar(8),  -- 'DaiDoi' | 'TieuDoan'
    @MaDaiDoi      varchar(7)  = NULL,
    @MaHV          varchar(9)  = NULL,
    @MaCB          varchar(10) = NULL,
    @NguoiPhanCong varchar(10),
    @NgayHienTai   date        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS DATE);

    IF @HanhDong NOT IN ('Them', 'Sua', 'Xoa')
        THROW 50048, N'Hành động chỉ chấp nhận Them, Sua hoặc Xoa.', 1;

    IF @CapTruc NOT IN ('DaiDoi', 'TieuDoan')
        THROW 50049, N'Cấp trực chỉ chấp nhận DaiDoi hoặc TieuDoan.', 1;

    -- Khóa chỉnh sửa lịch quá khứ để bảo toàn vết kiểm toán kíp trực
    IF @NgayTruc < @NgayHienTai
        THROW 50051, N'Chỉ được thêm, sửa hoặc xóa lịch trực ban từ ngày hiện tại trở về sau.', 1;

    -- Kiểm tra thẩm quyền phân công theo từng cấp
    DECLARE @CapQuanLyPC varchar(8), @ChucVuPC nvarchar(25), @MaDaiDoiPC varchar(7);
    SELECT @CapQuanLyPC = CapQuanLy, @ChucVuPC = ChucVu, @MaDaiDoiPC = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiPhanCong;

    IF @CapTruc = 'DaiDoi'
    BEGIN
        IF @MaDaiDoi IS NULL
            THROW 50052, N'Ca trực cấp Đại đội bắt buộc phải chỉ định @MaDaiDoi.', 1;

        IF NOT (@CapQuanLyPC = 'DaiDoi' AND @MaDaiDoiPC = @MaDaiDoi)
            THROW 50053, N'Chỉ Chỉ huy thuộc đúng Đại đội mới được điều chỉnh lịch trực ban của Đại đội đó.', 1;

        IF @HanhDong IN ('Them', 'Sua')
        BEGIN
            DECLARE @TrangThaiHV nvarchar(20);
            SELECT @TrangThaiHV = hv.TrangThai
            FROM [dbo].[HocVien] hv
            INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
            WHERE hv.MaHV = @MaHV AND l.MaDaiDoi = @MaDaiDoi;

            IF @TrangThaiHV IS NULL
                THROW 50054, N'Học viên được phân công trực không tồn tại hoặc không thuộc Đại đội này.', 1;

            IF @TrangThaiHV <> N'Có mặt'
                THROW 50055, N'Không thể phân công học viên đang vắng mặt đi trực ban Đại đội.', 1;
        END;
    END
    ELSE -- CapTruc = 'TieuDoan'
    BEGIN
        SET @MaDaiDoi = NULL;

        -- Theo đặc tả chốt: Trợ lý Tiểu đoàn điều chỉnh lịch trực ban Tiểu đoàn
        IF NOT (@CapQuanLyPC = 'TieuDoan' AND @ChucVuPC LIKE N'%Trợ lý%')
            THROW 50056, N'Chỉ Trợ lý Tiểu đoàn mới có quyền điều chỉnh lịch trực ban cấp Tiểu đoàn.', 1;

        IF @HanhDong IN ('Them', 'Sua')
        BEGIN
            DECLARE @CapQuanLyTruc varchar(8), @ChucVuTruc nvarchar(25);
            SELECT @CapQuanLyTruc = CapQuanLy, @ChucVuTruc = ChucVu
            FROM [dbo].[CanBo]
            WHERE MaCB = @MaCB;

            IF @CapQuanLyTruc IS NULL
                THROW 50057, N'Cán bộ được phân công trực không tồn tại.', 1;

            IF @CapQuanLyTruc = 'TieuDoan' AND @ChucVuTruc NOT LIKE N'%Trợ lý%'
                THROW 50058, N'Thủ trưởng Tiểu đoàn không tham gia trực ban Tiểu đoàn.', 1;
        END;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @MaLichTonTai int = NULL;
        IF @CapTruc = 'DaiDoi'
            SELECT @MaLichTonTai = MaLich FROM [dbo].[LichTrucBan]
            WHERE NgayTruc = @NgayTruc AND CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoi;
        ELSE
            SELECT @MaLichTonTai = MaLich FROM [dbo].[LichTrucBan]
            WHERE NgayTruc = @NgayTruc AND CapTruc = 'TieuDoan';

        IF @HanhDong = 'Xoa'
        BEGIN
            IF @MaLichTonTai IS NULL
                THROW 50059, N'Không tìm thấy ca trực ban cần xóa.', 1;

            DELETE FROM [dbo].[LichTrucBan] WHERE MaLich = @MaLichTonTai;
        END
        ELSE IF @HanhDong = 'Sua'
        BEGIN
            IF @MaLichTonTai IS NULL
                THROW 50060, N'Chưa có ca trực ban trong ngày này để chỉnh sửa.', 1;

            UPDATE [dbo].[LichTrucBan]
            SET MaHV          = CASE WHEN @CapTruc = 'DaiDoi'   THEN @MaHV ELSE NULL END,
                MaCB          = CASE WHEN @CapTruc = 'TieuDoan' THEN @MaCB ELSE NULL END,
                NguoiPhanCong = @NguoiPhanCong
            WHERE MaLich = @MaLichTonTai;
        END
        ELSE -- 'Them' (Hỗ trợ UPSERT nếu đã tồn tại lịch trong ngày -> đổi người trực đột xuất)
        BEGIN
            IF @MaLichTonTai IS NOT NULL
            BEGIN
                UPDATE [dbo].[LichTrucBan]
                SET MaHV          = CASE WHEN @CapTruc = 'DaiDoi'   THEN @MaHV ELSE NULL END,
                    MaCB          = CASE WHEN @CapTruc = 'TieuDoan' THEN @MaCB ELSE NULL END,
                    NguoiPhanCong = @NguoiPhanCong
                WHERE MaLich = @MaLichTonTai;
            END
            ELSE
            BEGIN
                INSERT INTO [dbo].[LichTrucBan] (NgayTruc, CapTruc, MaDaiDoi, MaHV, MaCB, NguoiPhanCong)
                VALUES (
                    @NgayTruc,
                    @CapTruc,
                    CASE WHEN @CapTruc = 'DaiDoi'   THEN @MaDaiDoi ELSE NULL END,
                    CASE WHEN @CapTruc = 'DaiDoi'   THEN @MaHV     ELSE NULL END,
                    CASE WHEN @CapTruc = 'TieuDoan' THEN @MaCB     ELSE NULL END,
                    @NguoiPhanCong
                );
            END;
        END;

        COMMIT TRANSACTION;

        -- Nếu thao tác đúng ngày hôm nay thì tự động đồng bộ lại cờ LaTrucBanDaiDoi / LaTrucBanTieuDoan ngay
        IF @NgayTruc = @NgayHienTai
            EXEC [dbo].[sp_DongBoLichHeThong] @NgayHienTai = @NgayHienTai;

        SELECT N'Đã thực hiện [' + @HanhDong + N'] lịch trực ban ' + @CapTruc + N' ngày ' + CONVERT(NVARCHAR(10), @NgayTruc, 103) AS ThongBao;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


/* =========================================================================
   NHÓM 3: CHẤM NỘI VỤ, SỬA/XÓA LỖI VÀ QUẢN LÝ ÁN PHẠT (SP 11 – SP 15)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- SP 11: sp_GhiNhanViPhamCaNhan — Chấm lỗi cá nhân trong DanhMucLoi, kiểm tra đúng kíp trực
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_GhiNhanViPhamCaNhan]
    @MaHV          varchar(9),
    @MaLoi         varchar(10),
    @MaTuan        int,
    @ThoiGian      datetime      = NULL,
    @CapCham       varchar(8),   -- 'DaiDoi' | 'TieuDoan'
    @DiemTruApDung decimal(4,2)  = NULL,
    @NguoiGhiNhan  varchar(10),
    @GhiChu        nvarchar(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ThoiGian IS NULL SET @ThoiGian = GETDATE();
    DECLARE @NgayCham date = CAST(@ThoiGian AS DATE);

    IF @CapCham NOT IN ('DaiDoi', 'TieuDoan')
        THROW 50061, N'Cấp chấm chỉ chấp nhận DaiDoi hoặc TieuDoan.', 1;

    -- Kiểm tra học viên và tuần công tác
    DECLARE @MaDaiDoiHV varchar(7);
    SELECT @MaDaiDoiHV = l.MaDaiDoi
    FROM [dbo].[HocVien] hv
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
    WHERE hv.MaHV = @MaHV;

    IF @MaDaiDoiHV IS NULL
        THROW 50062, N'Học viên không tồn tại.', 1;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan)
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    -- Kiểm tra mã lỗi chuẩn hóa trong DanhMucLoi (chặn NVCN00 & nhóm NoiVuTapThe)
    DECLARE @NhomLoi varchar(20), @DiemMacDinh decimal(4,2);
    SELECT @NhomLoi = NhomLoi, @DiemMacDinh = DiemTru
    FROM [dbo].[DanhMucLoi]
    WHERE MaLoi = @MaLoi;

    IF @NhomLoi IS NULL
        THROW 50063, N'Mã lỗi chưa được định nghĩa trong Danh mục lỗi.', 1;

    IF @MaLoi = 'NVCN00'
        THROW 50064, N'Không được phép nhập tay mã lỗi liên đới phòng NVCN00.', 1;

    IF @NhomLoi = 'NoiVuTapThe'
        THROW 50065, N'Mã lỗi thuộc nhóm NoiVuTapThe phải ghi nhận qua thủ tục chấm phòng (sp_GhiNhanViPhamPhong).', 1;

    -- Kiểm tra thẩm quyền & kíp trực người ghi nhận (chặn Thủ trưởng TĐ thêm lỗi mới)
    IF EXISTS (
        SELECT 1 FROM [dbo].[CanBo]
        WHERE MaCB = @NguoiGhiNhan AND CapQuanLy = 'TieuDoan' AND ChucVu NOT LIKE N'%Trợ lý%'
    )
        THROW 50066, N'Thủ trưởng Tiểu đoàn không thực hiện thêm mới lỗi vi phạm (chỉ xem sâu, sửa hoặc xóa lỗi cấp Tiểu đoàn).', 1;

    IF @CapCham = 'DaiDoi'
    BEGIN
        DECLARE @HopLeDD bit = 0;
        IF EXISTS (SELECT 1 FROM [dbo].[CanBo] WHERE MaCB = @NguoiGhiNhan AND CapQuanLy = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiHV)
            SET @HopLeDD = 1;
        ELSE IF EXISTS (
            SELECT 1 FROM [dbo].[LichTrucBan]
            WHERE CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiHV AND MaHV = @NguoiGhiNhan AND NgayTruc = @NgayCham
        )
            SET @HopLeDD = 1;

        IF @HopLeDD = 0
            THROW 50067, N'Người ghi nhận không phải Chỉ huy Đại đội hoặc Trực ban Đại đội đúng kíp trực trong ngày.', 1;
    END
    ELSE -- CapCham = 'TieuDoan'
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM [dbo].[LichTrucBan]
            WHERE CapTruc = 'TieuDoan' AND MaCB = @NguoiGhiNhan AND NgayTruc = @NgayCham
        )
            THROW 50068, N'Chỉ cán bộ đang trong đúng kíp trực ban Tiểu đoàn ngày đó mới được chấm lỗi cấp Tiểu đoàn.', 1;
    END;

    SET @DiemTruApDung = ISNULL(@DiemTruApDung, @DiemMacDinh);
    IF @DiemTruApDung <= 0
        THROW 50069, N'Điểm trừ áp dụng phải lớn hơn 0.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO [dbo].[ViPhamCaNhan] (MaHV, MaLoi, MaTuan, ThoiGianViPham, CapCham, DiemTruApDung, MaVPPGoc, NguoiGhiNhan, GhiChu)
        VALUES (@MaHV, @MaLoi, @MaTuan, @ThoiGian, @CapCham, @DiemTruApDung, NULL, @NguoiGhiNhan, @GhiChu);

        DECLARE @MaVPMoi int = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        -- Đồng bộ lại số liệu thống kê tuần
        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;

        SELECT @MaVPMoi AS MaVPMoi, @DiemTruApDung AS DiemTruApDung, N'Đã ghi nhận lỗi vi phạm cá nhân thành công.' AS ThongBao;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -------------------------------------------------------------------------
-- SP 12: sp_GhiNhanViPhamPhong — Chấm lỗi tập thể phòng (tự tách NVCN00 cho người Có mặt)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_GhiNhanViPhamPhong]
    @MaPhong       varchar(5),
    @MaLoi         varchar(10),
    @MaTuan        int,
    @ThoiGian      datetime     = NULL,
    @CapCham       varchar(8),  -- 'DaiDoi' | 'TieuDoan'
    @DiemTruApDung decimal(4,2) = NULL,
    @NguoiGhiNhan  varchar(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ThoiGian IS NULL SET @ThoiGian = GETDATE();
    DECLARE @NgayCham date = CAST(@ThoiGian AS DATE);

    IF @CapCham NOT IN ('DaiDoi', 'TieuDoan')
        THROW 50061, N'Cấp chấm chỉ chấp nhận DaiDoi hoặc TieuDoan.', 1;

    DECLARE @MaDaiDoiPhong varchar(7);
    SELECT @MaDaiDoiPhong = MaDaiDoi FROM [dbo].[PhongO] WHERE MaPhong = @MaPhong;
    IF @MaDaiDoiPhong IS NULL
        THROW 50070, N'Phòng ở không tồn tại.', 1;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan)
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    -- Bắt buộc mã lỗi thuộc nhóm NoiVuTapThe
    DECLARE @NhomLoi varchar(20), @TenLoi nvarchar(100), @DiemMacDinh decimal(4,2);
    SELECT @NhomLoi = NhomLoi, @TenLoi = TenLoi, @DiemMacDinh = DiemTru
    FROM [dbo].[DanhMucLoi]
    WHERE MaLoi = @MaLoi;

    IF @NhomLoi IS NULL
        THROW 50063, N'Mã lỗi chưa được định nghĩa trong Danh mục lỗi.', 1;

    IF @NhomLoi <> 'NoiVuTapThe'
        THROW 50071, N'Thủ tục chấm phòng chỉ chấp nhận các mã lỗi thuộc nhóm NoiVuTapThe.', 1;

    -- Kiểm tra thẩm quyền & kíp trực
    IF EXISTS (
        SELECT 1 FROM [dbo].[CanBo]
        WHERE MaCB = @NguoiGhiNhan AND CapQuanLy = 'TieuDoan' AND ChucVu NOT LIKE N'%Trợ lý%'
    )
        THROW 50066, N'Thủ trưởng Tiểu đoàn không thực hiện thêm mới lỗi vi phạm.', 1;

    IF @CapCham = 'DaiDoi'
    BEGIN
        DECLARE @HopLeDD bit = 0;
        IF EXISTS (SELECT 1 FROM [dbo].[CanBo] WHERE MaCB = @NguoiGhiNhan AND CapQuanLy = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiPhong)
            SET @HopLeDD = 1;
        ELSE IF EXISTS (
            SELECT 1 FROM [dbo].[LichTrucBan]
            WHERE CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiPhong AND MaHV = @NguoiGhiNhan AND NgayTruc = @NgayCham
        )
            SET @HopLeDD = 1;

        IF @HopLeDD = 0
            THROW 50067, N'Người ghi nhận không phải Chỉ huy Đại đội hoặc Trực ban Đại đội đúng kíp trực trong ngày.', 1;
    END
    ELSE
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM [dbo].[LichTrucBan]
            WHERE CapTruc = 'TieuDoan' AND MaCB = @NguoiGhiNhan AND NgayTruc = @NgayCham
        )
            THROW 50068, N'Chỉ cán bộ đang trong đúng kíp trực ban Tiểu đoàn ngày đó mới được chấm lỗi cấp Tiểu đoàn.', 1;
    END;

    SET @DiemTruApDung = ISNULL(@DiemTruApDung, @DiemMacDinh);
    IF @DiemTruApDung <= 0
        THROW 50069, N'Điểm trừ áp dụng phải lớn hơn 0.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO [dbo].[ViPhamNoiVuPhong] (MaPhong, MaLoi, MaTuan, ThoiGianCham, CapCham, DiemTruApDung, NguoiGhiNhan)
        VALUES (@MaPhong, @MaLoi, @MaTuan, @ThoiGian, @CapCham, @DiemTruApDung, @NguoiGhiNhan);

        DECLARE @MaVPPMoi int = SCOPE_IDENTITY();

        -- Tách lỗi liên đới NVCN00 cho học viên đang Có mặt (chỉ chạy ở đây khi Trigger Bài 4 chưa cài để tránh trùng)
        IF OBJECT_ID(N'dbo.trg_XuLyLoiTapThePhong', N'TR') IS NULL
        BEGIN
            DECLARE @DiemNVCN00 decimal(4,2) = ISNULL((SELECT DiemTru FROM [dbo].[DanhMucLoi] WHERE MaLoi = 'NVCN00'), 1.00);

            INSERT INTO [dbo].[ViPhamCaNhan] (MaHV, MaLoi, MaTuan, ThoiGianViPham, CapCham, DiemTruApDung, MaVPPGoc, NguoiGhiNhan, GhiChu)
            SELECT
                hv.MaHV, 'NVCN00', @MaTuan, @ThoiGian, @CapCham, @DiemNVCN00, @MaVPPMoi, @NguoiGhiNhan,
                N'Liên đới phòng ' + @MaPhong + N': ' + @TenLoi
            FROM [dbo].[HocVien] hv
            WHERE hv.MaPhong = @MaPhong
              AND hv.TrangThai = N'Có mặt';
        END;

        COMMIT TRANSACTION;

        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;

        SELECT
            @MaVPPMoi AS MaVPPMoi,
            (SELECT COUNT(*) FROM [dbo].[ViPhamCaNhan] WHERE MaVPPGoc = @MaVPPMoi) AS SoHocVienLienDoi,
            N'Đã ghi nhận lỗi nội vụ tập thể phòng và tự động tách lỗi liên đới NVCN00.' AS ThongBao;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -------------------------------------------------------------------------
-- SP 13: sp_SuaViPhamTrongKipTruc — Sửa lỗi (Cá nhân: HV/Mã lỗi/Ghi chú; Phòng: Mã lỗi)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_SuaViPhamTrongKipTruc]
    @LoaiBang     varchar(10),   -- 'CaNhan' | 'Phong'
    @MaBanGhi     int,
    @MaHVMoi      varchar(9)     = NULL,
    @MaLoiMoi     varchar(10)    = NULL,
    @GhiChuMoi    nvarchar(200)  = NULL,
    @NguoiThaoTac varchar(10),
    @NgayHienTai  date           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NgayHienTai IS NULL SET @NgayHienTai = CAST(GETDATE() AS DATE);

    IF @LoaiBang NOT IN ('CaNhan', 'Phong')
        THROW 50072, N'Loại bảng chỉ chấp nhận CaNhan hoặc Phong.', 1;

    -- Xác định vai trò người thao tác
    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi' THEN 1 ELSE 0 END;

    DECLARE @CapCham varchar(8), @MaTuan int, @NguoiGhiGoc varchar(10), @NgayGhiGoc date, @MaDaiDoiBanGhi varchar(7);

    IF @LoaiBang = 'CaNhan'
    BEGIN
        DECLARE @MaVPPGoc int, @MaHVCu varchar(9), @MaLoiCu varchar(10);
        SELECT
            @CapCham        = vp.CapCham,
            @MaTuan         = vp.MaTuan,
            @NguoiGhiGoc    = vp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vp.ThoiGianViPham AS DATE),
            @MaDaiDoiBanGhi = l.MaDaiDoi,
            @MaVPPGoc       = vp.MaVPPGoc,
            @MaHVCu         = vp.MaHV,
            @MaLoiCu        = vp.MaLoi
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[HocVien] hv       ON vp.MaHV  = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE vp.MaVP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50073, N'Không tìm thấy bản ghi vi phạm cá nhân cần sửa.', 1;

        IF @MaVPPGoc IS NOT NULL OR @MaLoiCu = 'NVCN00'
            THROW 50074, N'Không được sửa lẻ bản ghi liên đới phòng NVCN00. Hãy sửa hoặc xóa tại bản ghi lỗi phòng gốc.', 1;

        -- Kiểm tra quyền sửa theo phân cấp & kíp trực
        DECLARE @DuocSuaCN bit = 0;
        IF @LaThuTruongTD = 1 AND @CapCham = 'TieuDoan'
            SET @DuocSuaCN = 1;
        ELSE IF @LaChiHuyDD = 1 AND @CapCham = 'DaiDoi' AND @MaDaiDoiCB = @MaDaiDoiBanGhi
            SET @DuocSuaCN = 1;
        ELSE IF @NguoiGhiGoc = @NguoiThaoTac AND @NgayGhiGoc = @NgayHienTai
        BEGIN
            IF @CapCham = 'DaiDoi' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiBanGhi AND MaHV = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocSuaCN = 1;
            ELSE IF @CapCham = 'TieuDoan' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'TieuDoan' AND MaCB = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocSuaCN = 1;
        END;

        IF @DuocSuaCN = 0
            THROW 50075, N'Bạn không có quyền sửa bản ghi này (sai cấp chấm, sai đơn vị hoặc đã hết ngày kíp trực).', 1;

        -- Kiểm tra giá trị mới
        IF @MaHVMoi IS NOT NULL AND @MaHVMoi <> @MaHVCu
        BEGIN
            IF EXISTS (SELECT 1 FROM [dbo].[AnPhatCam] WHERE MaVP = @MaBanGhi)
                THROW 50076, N'Bản ghi vi phạm đã gắn Án phạt cấm, không được đổi sang học viên khác.', 1;

            DECLARE @MaDaiDoiHVMoi varchar(7);
            SELECT @MaDaiDoiHVMoi = l.MaDaiDoi
            FROM [dbo].[HocVien] hv
            INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
            WHERE hv.MaHV = @MaHVMoi;

            IF @MaDaiDoiHVMoi IS NULL
                THROW 50062, N'Học viên mới không tồn tại.', 1;

            IF @CapCham = 'DaiDoi' AND @MaDaiDoiHVMoi <> @MaDaiDoiBanGhi
                THROW 50077, N'Lỗi cấp Đại đội không được chuyển sang học viên của Đại đội khác.', 1;
        END;

        DECLARE @DiemMoi decimal(4,2) = NULL;
        IF @MaLoiMoi IS NOT NULL AND @MaLoiMoi <> @MaLoiCu
        BEGIN
            DECLARE @NhomLoiMoi varchar(20);
            SELECT @NhomLoiMoi = NhomLoi, @DiemMoi = DiemTru FROM [dbo].[DanhMucLoi] WHERE MaLoi = @MaLoiMoi;

            IF @NhomLoiMoi IS NULL
                THROW 50063, N'Mã lỗi mới không tồn tại trong Danh mục lỗi.', 1;

            IF @MaLoiMoi = 'NVCN00' OR @NhomLoiMoi = 'NoiVuTapThe'
                THROW 50078, N'Mã lỗi mới cho bảng cá nhân không được là NVCN00 hoặc nhóm NoiVuTapThe.', 1;
        END;

        UPDATE [dbo].[ViPhamCaNhan]
        SET MaHV          = ISNULL(@MaHVMoi, MaHV),
            MaLoi         = ISNULL(@MaLoiMoi, MaLoi),
            DiemTruApDung = ISNULL(@DiemMoi, DiemTruApDung),
            GhiChu        = ISNULL(@GhiChuMoi, GhiChu)
        WHERE MaVP = @MaBanGhi;

        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;
        SELECT N'Đã cập nhật bản ghi vi phạm cá nhân #' + CAST(@MaBanGhi AS NVARCHAR(10)) AS ThongBao;
    END
    ELSE -- 'Phong'
    BEGIN
        DECLARE @MaPhong varchar(5);
        SELECT
            @CapCham        = vpp.CapCham,
            @MaTuan         = vpp.MaTuan,
            @NguoiGhiGoc    = vpp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vpp.ThoiGianCham AS DATE),
            @MaDaiDoiBanGhi = p.MaDaiDoi,
            @MaPhong        = vpp.MaPhong
        FROM [dbo].[ViPhamNoiVuPhong] vpp
        INNER JOIN [dbo].[PhongO] p ON vpp.MaPhong = p.MaPhong
        WHERE vpp.MaVPP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50079, N'Không tìm thấy bản ghi vi phạm nội vụ phòng cần sửa.', 1;

        DECLARE @DuocSuaP bit = 0;
        IF @LaThuTruongTD = 1 AND @CapCham = 'TieuDoan'
            SET @DuocSuaP = 1;
        ELSE IF @LaChiHuyDD = 1 AND @CapCham = 'DaiDoi' AND @MaDaiDoiCB = @MaDaiDoiBanGhi
            SET @DuocSuaP = 1;
        ELSE IF @NguoiGhiGoc = @NguoiThaoTac AND @NgayGhiGoc = @NgayHienTai
        BEGIN
            IF @CapCham = 'DaiDoi' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiBanGhi AND MaHV = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocSuaP = 1;
            ELSE IF @CapCham = 'TieuDoan' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'TieuDoan' AND MaCB = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocSuaP = 1;
        END;

        IF @DuocSuaP = 0
            THROW 50075, N'Bạn không có quyền sửa bản ghi lỗi phòng này (sai cấp chấm, sai đơn vị hoặc đã hết ngày kíp trực).', 1;

        IF @MaLoiMoi IS NULL
            THROW 50080, N'Khi sửa lỗi phòng cần truyền mã lỗi mới @MaLoiMoi thuộc nhóm NoiVuTapThe.', 1;

        DECLARE @NhomLoiP varchar(20), @TenLoiP nvarchar(100), @DiemMoiP decimal(4,2);
        SELECT @NhomLoiP = NhomLoi, @TenLoiP = TenLoi, @DiemMoiP = DiemTru
        FROM [dbo].[DanhMucLoi]
        WHERE MaLoi = @MaLoiMoi;

        IF @NhomLoiP IS NULL OR @NhomLoiP <> 'NoiVuTapThe'
            THROW 50071, N'Mã lỗi mới của phòng phải tồn tại và thuộc nhóm NoiVuTapThe.', 1;

        BEGIN TRY
            BEGIN TRANSACTION;

            UPDATE [dbo].[ViPhamNoiVuPhong]
            SET MaLoi = @MaLoiMoi, DiemTruApDung = @DiemMoiP
            WHERE MaVPP = @MaBanGhi;

            IF OBJECT_ID(N'dbo.trg_XuLyLoiTapThePhong', N'TR') IS NULL
            BEGIN
                UPDATE [dbo].[ViPhamCaNhan]
                SET GhiChu = N'Liên đới phòng ' + @MaPhong + N': ' + @TenLoiP
                WHERE MaVPPGoc = @MaBanGhi;
            END;

            COMMIT TRANSACTION;

            EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;
            SELECT N'Đã cập nhật bản ghi lỗi nội vụ phòng #' + CAST(@MaBanGhi AS NVARCHAR(10)) AS ThongBao;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH
    END;
END;
GO

-- -------------------------------------------------------------------------
-- SP 14: sp_XoaViPhamTrongKipTruc — Xóa lỗi đúng thẩm quyền & kíp trực
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_XoaViPhamTrongKipTruc]
    @LoaiBang     varchar(10), -- 'CaNhan' | 'Phong'
    @MaBanGhi     int,
    @NguoiThaoTac varchar(10),
    @NgayHienTai  date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NgayHienTai IS NULL SET @NgayHienTai = CAST(GETDATE() AS DATE);

    IF @LoaiBang NOT IN ('CaNhan', 'Phong')
        THROW 50072, N'Loại bảng chỉ chấp nhận CaNhan hoặc Phong.', 1;

    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi' THEN 1 ELSE 0 END;

    DECLARE @CapCham varchar(8), @MaTuan int, @NguoiGhiGoc varchar(10), @NgayGhiGoc date, @MaDaiDoiBanGhi varchar(7);

    IF @LoaiBang = 'CaNhan'
    BEGIN
        DECLARE @MaVPPGoc int, @MaLoi varchar(10);
        SELECT
            @CapCham        = vp.CapCham,
            @MaTuan         = vp.MaTuan,
            @NguoiGhiGoc    = vp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vp.ThoiGianViPham AS DATE),
            @MaDaiDoiBanGhi = l.MaDaiDoi,
            @MaVPPGoc       = vp.MaVPPGoc,
            @MaLoi          = vp.MaLoi
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[HocVien] hv       ON vp.MaHV  = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE vp.MaVP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50073, N'Không tìm thấy bản ghi vi phạm cá nhân cần xóa.', 1;

        IF @MaVPPGoc IS NOT NULL OR @MaLoi = 'NVCN00'
            THROW 50081, N'Không được xóa lẻ lỗi liên đới phòng NVCN00. Hãy xóa bản ghi phòng gốc trong ViPhamNoiVuPhong.', 1;

        IF EXISTS (SELECT 1 FROM [dbo].[AnPhatCam] WHERE MaVP = @MaBanGhi)
            THROW 50082, N'Không thể xóa lỗi vi phạm này vì đã được gắn với Án phạt cấm tranh thủ.', 1;

        DECLARE @DuocXoaCN bit = 0;
        IF @LaThuTruongTD = 1 AND @CapCham = 'TieuDoan'
            SET @DuocXoaCN = 1;
        ELSE IF @LaChiHuyDD = 1 AND @CapCham = 'DaiDoi' AND @MaDaiDoiCB = @MaDaiDoiBanGhi
            SET @DuocXoaCN = 1;
        ELSE IF @NguoiGhiGoc = @NguoiThaoTac AND @NgayGhiGoc = @NgayHienTai
        BEGIN
            IF @CapCham = 'DaiDoi' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiBanGhi AND MaHV = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocXoaCN = 1;
            ELSE IF @CapCham = 'TieuDoan' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'TieuDoan' AND MaCB = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocXoaCN = 1;
        END;

        IF @DuocXoaCN = 0
            THROW 50083, N'Bạn không có quyền xóa bản ghi này (sai cấp chấm, sai đơn vị hoặc đã hết ngày kíp trực).', 1;

        DELETE FROM [dbo].[ViPhamCaNhan] WHERE MaVP = @MaBanGhi;
        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;

        SELECT N'Đã xóa bản ghi vi phạm cá nhân #' + CAST(@MaBanGhi AS NVARCHAR(10)) AS ThongBao;
    END
    ELSE -- 'Phong'
    BEGIN
        SELECT
            @CapCham        = vpp.CapCham,
            @MaTuan         = vpp.MaTuan,
            @NguoiGhiGoc    = vpp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vpp.ThoiGianCham AS DATE),
            @MaDaiDoiBanGhi = p.MaDaiDoi
        FROM [dbo].[ViPhamNoiVuPhong] vpp
        INNER JOIN [dbo].[PhongO] p ON vpp.MaPhong = p.MaPhong
        WHERE vpp.MaVPP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50079, N'Không tìm thấy bản ghi vi phạm nội vụ phòng cần xóa.', 1;

        IF EXISTS (
            SELECT 1
            FROM [dbo].[AnPhatCam] ap
            INNER JOIN [dbo].[ViPhamCaNhan] vp ON ap.MaVP = vp.MaVP
            WHERE vp.MaVPPGoc = @MaBanGhi
        )
            THROW 50084, N'Không thể xóa lỗi phòng này vì có bản ghi liên đới đang gắn Án phạt cấm.', 1;

        DECLARE @DuocXoaP bit = 0;
        IF @LaThuTruongTD = 1 AND @CapCham = 'TieuDoan'
            SET @DuocXoaP = 1;
        ELSE IF @LaChiHuyDD = 1 AND @CapCham = 'DaiDoi' AND @MaDaiDoiCB = @MaDaiDoiBanGhi
            SET @DuocXoaP = 1;
        ELSE IF @NguoiGhiGoc = @NguoiThaoTac AND @NgayGhiGoc = @NgayHienTai
        BEGIN
            IF @CapCham = 'DaiDoi' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'DaiDoi' AND MaDaiDoi = @MaDaiDoiBanGhi AND MaHV = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocXoaP = 1;
            ELSE IF @CapCham = 'TieuDoan' AND EXISTS (
                SELECT 1 FROM [dbo].[LichTrucBan]
                WHERE CapTruc = 'TieuDoan' AND MaCB = @NguoiThaoTac AND NgayTruc = @NgayHienTai
            )
                SET @DuocXoaP = 1;
        END;

        IF @DuocXoaP = 0
            THROW 50083, N'Bạn không có quyền xóa bản ghi lỗi phòng này (sai cấp chấm, sai đơn vị hoặc đã hết ngày kíp trực).', 1;

        -- ON DELETE CASCADE trên FK_VPCN_VPPGoc sẽ tự động xóa sạch toàn bộ lỗi liên đới NVCN00
        DELETE FROM [dbo].[ViPhamNoiVuPhong] WHERE MaVPP = @MaBanGhi;
        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;

        SELECT N'Đã xóa bản ghi lỗi phòng #' + CAST(@MaBanGhi AS NVARCHAR(10)) + N' cùng toàn bộ lỗi liên đới NVCN00.' AS ThongBao;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- SP 15: sp_QuanLyAnPhatCam — Thêm / Sửa / Xóa án phạt cấm (Lớp trưởng & Chỉ huy ĐĐ)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyAnPhatCam]
    @HanhDong     varchar(10),   -- 'Them' | 'Sua' | 'Xoa'
    @MaAnPhat     int            = NULL,
    @MaHV         varchar(9)     = NULL,
    @MaVP         int            = NULL,
    @TuTuan       int            = NULL,
    @SoTuanCam    int            = NULL,
    @LyDo         nvarchar(200)  = NULL,
    @NguoiThaoTac varchar(10)
AS
BEGIN
    SET NOCOUNT ON;

    IF @HanhDong NOT IN ('Them', 'Sua', 'Xoa')
        THROW 50085, N'Hành động chỉ chấp nhận Them, Sua hoặc Xoa.', 1;

    -- Xác định vai trò người thao tác: Chỉ huy ĐĐ hoặc Lớp trưởng
    DECLARE @MaDaiDoiCB varchar(7) = NULL, @MaLCNLT varchar(10) = NULL;
    SELECT @MaDaiDoiCB = MaDaiDoi FROM [dbo].[CanBo]   WHERE MaCB = @NguoiThaoTac AND CapQuanLy = 'DaiDoi';
    SELECT @MaLCNLT    = MaLCN    FROM [dbo].[HocVien] WHERE MaHV = @NguoiThaoTac AND LaLopTruong = 1;

    IF @MaDaiDoiCB IS NULL AND @MaLCNLT IS NULL
        THROW 50086, N'Chỉ Lớp trưởng hoặc Chỉ huy Đại đội mới có quyền quản lý Án phạt cấm tranh thủ.', 1;

    IF @HanhDong = 'Them'
    BEGIN
        IF @MaHV IS NULL OR @TuTuan IS NULL OR @SoTuanCam IS NULL
            THROW 50087, N'Cần nhập đủ @MaHV, @TuTuan và @SoTuanCam khi thêm án phạt.', 1;

        IF @SoTuanCam <= 0
            THROW 50088, N'Số tuần cấm tranh thủ phải lớn hơn 0.', 1;

        IF NULLIF(LTRIM(RTRIM(@LyDo)), N'') IS NULL
            THROW 50089, N'Bắt buộc nhập lý do áp dụng án phạt cấm.', 1;

        IF NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @TuTuan)
            THROW 50040, N'Tuần bắt đầu cấm không tồn tại trong LichTuan.', 1;

        DECLARE @MaLCNHV varchar(10), @MaDaiDoiHV varchar(7);
        SELECT @MaLCNHV = hv.MaLCN, @MaDaiDoiHV = l.MaDaiDoi
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE hv.MaHV = @MaHV;

        IF @MaLCNHV IS NULL
            THROW 50062, N'Học viên không tồn tại.', 1;

        IF @MaDaiDoiCB IS NOT NULL AND @MaDaiDoiHV <> @MaDaiDoiCB
            THROW 50090, N'Chỉ huy Đại đội chỉ được nhập án phạt cho học viên thuộc Đại đội mình.', 1;

        IF @MaLCNLT IS NOT NULL AND @MaLCNHV <> @MaLCNLT
            THROW 50091, N'Lớp trưởng chỉ được nhập án phạt cho học viên thuộc lớp mình quản lý.', 1;

        IF @MaVP IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [dbo].[ViPhamCaNhan] WHERE MaVP = @MaVP AND MaHV = @MaHV)
            THROW 50092, N'Mã vi phạm gốc @MaVP không tồn tại hoặc không thuộc học viên này.', 1;

        INSERT INTO [dbo].[AnPhatCam] (MaHV, MaVP, TuTuan, SoTuanCam, LyDo, NguoiNhap, NgayNhap)
        VALUES (@MaHV, @MaVP, @TuTuan, @SoTuanCam, @LyDo, @NguoiThaoTac, GETDATE());

        SELECT CAST(SCOPE_IDENTITY() AS INT) AS MaAnPhatMoi, (@TuTuan + @SoTuanCam - 1) AS DenTuan, N'Đã nhập án phạt cấm tranh thủ thành công.' AS ThongBao;
    END
    ELSE -- 'Sua' | 'Xoa'
    BEGIN
        IF @MaAnPhat IS NULL
            THROW 50093, N'Vui lòng truyền mã án phạt @MaAnPhat cần sửa/xóa.', 1;

        DECLARE @MaHVCu varchar(9), @MaLCNCu varchar(10), @MaDaiDoiCu varchar(7), @NguoiNhapCu varchar(10);
        SELECT
            @MaHVCu      = ap.MaHV,
            @MaLCNCu     = hv.MaLCN,
            @MaDaiDoiCu  = l.MaDaiDoi,
            @NguoiNhapCu = ap.NguoiNhap
        FROM [dbo].[AnPhatCam] ap
        INNER JOIN [dbo].[HocVien] hv       ON ap.MaHV  = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE ap.MaAnPhat = @MaAnPhat;

        IF @MaHVCu IS NULL
            THROW 50094, N'Không tìm thấy bản ghi án phạt cấm.', 1;

        -- Kiểm tra thẩm quyền sửa/xóa
        IF @MaDaiDoiCB IS NOT NULL AND @MaDaiDoiCu <> @MaDaiDoiCB
            THROW 50090, N'Chỉ huy Đại đội chỉ được sửa/xóa án phạt của học viên thuộc Đại đội mình.', 1;

        IF @MaLCNLT IS NOT NULL AND (@MaLCNCu <> @MaLCNLT OR @NguoiNhapCu <> @NguoiThaoTac)
            THROW 50095, N'Lớp trưởng chỉ được sửa/xóa án phạt của lớp mình do chính mình nhập (không được can thiệp án phạt do Chỉ huy Đại đội nhập).', 1;

        IF @HanhDong = 'Sua'
        BEGIN
            IF @TuTuan IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [dbo].[LichTuan] WHERE MaTuan = @TuTuan)
                THROW 50040, N'Tuần bắt đầu cấm không tồn tại.', 1;

            IF @SoTuanCam IS NOT NULL AND @SoTuanCam <= 0
                THROW 50088, N'Số tuần cấm phải lớn hơn 0.', 1;

            UPDATE [dbo].[AnPhatCam]
            SET TuTuan    = ISNULL(@TuTuan,    TuTuan),
                SoTuanCam = ISNULL(@SoTuanCam, SoTuanCam),
                LyDo      = ISNULL(NULLIF(LTRIM(RTRIM(@LyDo)), N''), LyDo)
            WHERE MaAnPhat = @MaAnPhat;

            SELECT @MaAnPhat AS MaAnPhat, N'Đã cập nhật án phạt cấm thành công.' AS ThongBao;
        END
        ELSE -- 'Xoa'
        BEGIN
            DELETE FROM [dbo].[AnPhatCam] WHERE MaAnPhat = @MaAnPhat;
            SELECT @MaAnPhat AS MaAnPhat, N'Đã gỡ/xóa án phạt cấm thành công.' AS ThongBao;
        END;
    END;
END;
GO


/* =========================================================================
   NHÓM 4 (TIẾP): 02 STORED PROCEDURE SỬ DỤNG CON TRỎ (CURSOR) NGHIỆP VỤ (SP 17 – SP 18)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- SP 17 (CURSOR 1): sp_TongHopDanhGiaTranhThuTuan
-- Duyệt từng học viên bằng CURSOR, đối chiếu trọn 05 tiêu chí -> Nhãn Xanh / Nhãn Đỏ
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_TongHopDanhGiaTranhThuTuan]
    @MaTuan   int,
    @MaDaiDoi varchar(7)  = NULL,
    @MaLCN    varchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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

    -- Khai báo biến nhận từng dòng của CURSOR
    DECLARE
        @cMaDaiDoi  varchar(7),  @cTenDaiDoi nvarchar(30),
        @cMaLCN     varchar(10), @cTenLCN    nvarchar(30),
        @cMaPhong   varchar(5),  @cMaHV      varchar(9),
        @cHoTen     nvarchar(30),@cTrangThai nvarchar(20),
        @cHeSoDD    decimal(4,2),@cNguongCam decimal(4,2);

    DECLARE cur_DanhGiaTranhThu CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            dd.MaDaiDoi, dd.TenDaiDoi, l.MaLCN, l.TenLCN,
            hv.MaPhong, hv.MaHV, hv.HoTen, hv.TrangThai,
            dd.HeSoDiemCapTieuDoan, dd.NguongDiemCamTranhThu
        FROM [dbo].[HocVien] hv
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN   = l.MaLCN
        INNER JOIN [dbo].[DaiDoi] dd        ON l.MaDaiDoi = dd.MaDaiDoi
        WHERE (@MaDaiDoi IS NULL OR dd.MaDaiDoi = @MaDaiDoi)
          AND (@MaLCN    IS NULL OR l.MaLCN     = @MaLCN)
        ORDER BY dd.MaDaiDoi, l.MaLCN, hv.MaHV;

    OPEN cur_DanhGiaTranhThu;
    FETCH NEXT FROM cur_DanhGiaTranhThu INTO
        @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
        @cMaPhong, @cMaHV, @cHoTen, @cTrangThai,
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
        DECLARE @BiCam       bit           = 0;

        -- Tính tổng lỗi & điểm tuần của học viên (tách riêng 2 cấp trước khi nhân hệ số nội bộ Đại đội)
        SELECT
            @SoLoi     = COUNT(vp.MaVP),
            @DiemDD    = ISNULL(SUM(CASE WHEN vp.CapCham = 'DaiDoi'   THEN vp.DiemTruApDung ELSE 0 END), 0.00),
            @DiemTDGoc = ISNULL(SUM(CASE WHEN vp.CapCham = 'TieuDoan' THEN vp.DiemTruApDung ELSE 0 END), 0.00),
            @CoLoiLon  = ISNULL(MAX(CAST(dm.LaLoiLon AS INT)), 0)
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[DanhMucLoi] dm ON vp.MaLoi = dm.MaLoi
        WHERE vp.MaHV = @cMaHV AND vp.MaTuan = @MaTuan;

        SET @TongQuyDoi = CAST(@DiemDD + @DiemTDGoc * @cHeSoDD AS DECIMAL(8,2));

        -- Tiêu chí 1: Cấm toàn Tiểu đoàn
        IF @LoaiTuan = 'CamTranhThu'
        BEGIN
            SET @BiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Cấm toàn Tiểu đoàn (' + ISNULL(@GhiChuTuan, N'Theo lịch tuần') + N')';
        END;

        -- Tiêu chí 2: Đại đội cấm riêng trong tuần
        SELECT @LyDoCamDD = LyDo
        FROM [dbo].[CamTranhThuDaiDoi]
        WHERE MaDaiDoi = @cMaDaiDoi AND MaTuan = @MaTuan;

        IF @LyDoCamDD IS NOT NULL
        BEGIN
            SET @BiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Đại đội cấm riêng (' + @LyDoCamDD + N')';
        END;

        -- Tiêu chí 3: Đang chịu Án phạt cấm tranh thủ
        SELECT TOP 1 @LyDoAnPhat = ISNULL(LyDo, N'Theo quyết định kỷ luật')
        FROM [dbo].[AnPhatCam]
        WHERE MaHV = @cMaHV
          AND @MaTuan >= TuTuan
          AND @MaTuan < (TuTuan + SoTuanCam)
        ORDER BY MaAnPhat DESC;

        IF @LyDoAnPhat IS NOT NULL
        BEGIN
            SET @BiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Đang chịu án phạt cấm (' + @LyDoAnPhat + N')';
        END;

        -- Tiêu chí 4: Phát sinh lỗi vi phạm lớn trong tuần
        IF @CoLoiLon = 1
        BEGIN
            SET @BiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Phát sinh lỗi vi phạm lớn trong tuần';
        END;

        -- Tiêu chí 5: Vượt ngưỡng điểm cấm của Đại đội
        IF @TongQuyDoi > @cNguongCam
        BEGIN
            SET @BiCam = 1;
            SET @LyDoTongHop = @LyDoTongHop + N'; Vượt ngưỡng điểm tuần ('
                             + CAST(@TongQuyDoi AS NVARCHAR(10)) + N'/' + CAST(@cNguongCam AS NVARCHAR(10)) + N')';
        END;

        INSERT INTO @KetQua
        VALUES (
            @MaTuan, @TenTuan, @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
            @cMaPhong, @cMaHV, @cHoTen, @cTrangThai,
            @SoLoi, @TongQuyDoi, @cNguongCam, @BiCam,
            CASE WHEN @BiCam = 1 THEN N'Đỏ - Bị cấm' ELSE N'Xanh - Đủ điều kiện' END,
            CASE WHEN @BiCam = 1 THEN STUFF(@LyDoTongHop, 1, 2, N'') ELSE N'Đủ điều kiện tranh thủ' END
        );

        FETCH NEXT FROM cur_DanhGiaTranhThu INTO
            @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
            @cMaPhong, @cMaHV, @cHoTen, @cTrangThai,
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
-- SP 18 (CURSOR 2): sp_CanhBaoViPhamTuan
-- Duyệt từng học viên bằng CURSOR, phân loại 04 mức cảnh báo kỷ luật (Đỏ / Cam / Vàng / Xanh)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_CanhBaoViPhamTuan]
    @MaTuan   int,
    @MaDaiDoi varchar(7)  = NULL,
    @MaLCN    varchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
        MucCanhBao       tinyint,       -- 4: Đỏ | 3: Cam | 2: Vàng | 1: Xanh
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

        SET @TongQuyDoi = CAST(@DiemDD + @DiemTDGoc * @cHeSoDD AS DECIMAL(8,2));
        SET @TyLe       = CAST((@TongQuyDoi * 100.0) / @cNguongCam AS DECIMAL(6,2));

        IF EXISTS (SELECT 1 FROM [dbo].[AnPhatCam] WHERE MaHV = @cMaHV AND @MaTuan >= TuTuan AND @MaTuan < (TuTuan + SoTuanCam))
            SET @CoAnPhat = 1;

        IF EXISTS (SELECT 1 FROM [dbo].[CamTranhThuDaiDoi] WHERE MaDaiDoi = @cMaDaiDoi AND MaTuan = @MaTuan)
            SET @BiCamDD = 1;

        -- Phân loại 04 mức cảnh báo kỷ luật
        IF @LoaiTuan = 'CamTranhThu' OR @BiCamDD = 1 OR @CoAnPhat = 1 OR @CoLoiLon = 1 OR @TongQuyDoi > @cNguongCam
        BEGIN
            SET @Muc  = 4;
            SET @Nhan = N'Mức 4 - Đỏ (Bị cấm)';
            SET @ChiTiet = CASE
                WHEN @CoLoiLon = 1             THEN N'Phát sinh lỗi lớn trong tuần (' + CAST(@TongQuyDoi AS NVARCHAR(10)) + N'đ)'
                WHEN @TongQuyDoi > @cNguongCam THEN N'Vượt ngưỡng điểm cấm (' + CAST(@TongQuyDoi AS NVARCHAR(10)) + N'/' + CAST(@cNguongCam AS NVARCHAR(10)) + N'đ)'
                WHEN @CoAnPhat = 1             THEN N'Đang trong thời gian chịu án phạt cấm tranh thủ'
                WHEN @BiCamDD = 1              THEN N'Đại đội đang áp dụng lệnh cấm riêng tuần này'
                ELSE N'Tuần cấm tranh thủ toàn Tiểu đoàn'
            END;
        END
        ELSE IF @TyLe >= 70.00
        BEGIN
            SET @Muc     = 3;
            SET @Nhan    = N'Mức 3 - Cam (Nguy cơ cao)';
            SET @ChiTiet = N'Điểm trừ đạt ' + CAST(@TyLe AS NVARCHAR(10)) + N'% ngưỡng cấm ('
                         + CAST(@TongQuyDoi AS NVARCHAR(10)) + N'/' + CAST(@cNguongCam AS NVARCHAR(10)) + N'đ), cần chấn chỉnh ngay';
        END
        ELSE IF @TongQuyDoi > 0
        BEGIN
            SET @Muc     = 2;
            SET @Nhan    = N'Mức 2 - Vàng (Nhắc nhở)';
            SET @ChiTiet = N'Có ' + CAST(@SoLoi AS NVARCHAR(10)) + N' lỗi vi phạm nhẹ (' + CAST(@TongQuyDoi AS NVARCHAR(10)) + N'đ)';
        END;

        INSERT INTO @BangCanhBao
        VALUES (
            @MaTuan, @TenTuan, @cMaDaiDoi, @cTenDaiDoi, @cMaLCN, @cTenLCN,
            @cMaHV, @cHoTen, @SoLoi, @TongQuyDoi, @cNguongCam, @TyLe, @Muc, @Nhan, @ChiTiet
        );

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
   PHẦN 2: PHÂN QUYỀN THỰC THI (GRANT EXECUTE) 18 STORED PROCEDURE CHO 05 ROLE
   ========================================================================= */

-- Nhóm 1: Tài khoản & Đồng bộ
GRANT EXECUTE ON [dbo].[sp_DangNhap]          TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_DoiMatKhau]        TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_DongBoLichHeThong] TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyTaiKhoan]    TO [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];

-- Nhóm 2: Quân số, Cấu hình, Danh mục lỗi & Lịch trực
GRANT EXECUTE ON [dbo].[sp_CapNhatQuanSoHocVien]   TO [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_CauHinhThamSoDaiDoi]    TO [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_QuanLyDanhMucLoi]       TO [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyLichTuan]         TO [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyCamTranhThuDaiDoi] TO [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyLichTrucBan]      TO [Role_ChiHuyDaiDoi], [Role_TroLyTieuDoan];

-- Nhóm 3: Chấm nội vụ, Sửa/Xóa lỗi & Quản lý Án phạt
GRANT EXECUTE ON [dbo].[sp_GhiNhanViPhamCaNhan]    TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_GhiNhanViPhamPhong]     TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_SuaViPhamTrongKipTruc]  TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_XoaViPhamTrongKipTruc]  TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyAnPhatCam]        TO [Role_HocVien], [Role_ChiHuyDaiDoi];

-- Nhóm 4: Thống kê & 02 Cursor
GRANT EXECUTE ON [dbo].[sp_CapNhatThongKeTuan]          TO [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_TongHopDanhGiaTranhThuTuan]  TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_CanhBaoViPhamTuan]           TO [Role_HocVien], [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GO


/* =========================================================================
   PHẦN 3: KỊCH BẢN KIỂM THỬ TỰ ĐỘNG (KHÔNG LÀM HỎNG DỮ LIỆU MẪU)
   ========================================================================= */

-- TEST 1: Đăng nhập 03 vai trò (Học viên trực ban ngày 25/11, Chỉ huy ĐĐ, Thủ trưởng TĐ)
EXEC [dbo].[sp_DangNhap] @TenDangNhap = '202400040', @MatKhau = '0910000040', @NgayHienTai = '2026-11-25';
EXEC [dbo].[sp_DangNhap] @TenDangNhap = 'CB004',     @MatKhau = '0980000004', @NgayHienTai = '2026-11-25';
EXEC [dbo].[sp_DangNhap] @TenDangNhap = 'CB012',     @MatKhau = '0980000012', @NgayHienTai = '2026-11-25';
GO

-- TEST 2: Chạy CURSOR 1 (Đánh giá Nhãn Xanh/Đỏ Tuần 4) & CURSOR 2 (Cảnh báo 04 mức Tuần 4)
EXEC [dbo].[sp_TongHopDanhGiaTranhThuTuan] @MaTuan = 4, @MaDaiDoi = 'c160';
EXEC [dbo].[sp_CanhBaoViPhamTuan]          @MaTuan = 4, @MaDaiDoi = 'c160';
GO

-- TEST 3: Kiểm chứng phân cấp cấm riêng ĐĐ (Thủ trưởng TĐ cấm c160 Tuần 4 -> Chỉ huy c160 cố gỡ bị chặn -> Thủ trưởng gỡ lại)
EXEC [dbo].[sp_QuanLyCamTranhThuDaiDoi]
    @MaDaiDoi = 'c160', @MaTuan = 4, @HanhDong = 'Bat',
    @LyDo = N'Kiểm thử Thủ trưởng Tiểu đoàn cấm riêng c160', @NguoiThaoTac = 'CB012';

BEGIN TRY
    EXEC [dbo].[sp_QuanLyCamTranhThuDaiDoi]
        @MaDaiDoi = 'c160', @MaTuan = 4, @HanhDong = 'Go', @NguoiThaoTac = 'CB004';
END TRY
BEGIN CATCH
    PRINT N'[ĐẠT - TEST 3] Chặn Chỉ huy ĐĐ gỡ lệnh của Thủ trưởng TĐ: ' + ERROR_MESSAGE();
END CATCH;

-- Hoàn nguyên dữ liệu mẫu (Thủ trưởng TĐ gỡ lại)
EXEC [dbo].[sp_QuanLyCamTranhThuDaiDoi]
    @MaDaiDoi = 'c160', @MaTuan = 4, @HanhDong = 'Go', @NguoiThaoTac = 'CB012';
GO

-- TEST 4: Kiểm chứng quy tắc phòng ghép có người vắng mặt (đặt 202400032 = 'Đi viện' -> chấm phòng 619 -> chỉ trừ 202400056 -> xóa sạch hoàn nguyên)
EXEC [dbo].[sp_CapNhatQuanSoHocVien] @MaHV = '202400032', @TrangThai = N'Đi viện', @NguoiThaoTac = 'CB004';

EXEC [dbo].[sp_GhiNhanViPhamPhong]
    @MaPhong = '619', @MaLoi = 'NVTT01', @MaTuan = 4,
    @ThoiGian = '2026-11-25T07:20:00', @CapCham = 'DaiDoi', @NguoiGhiNhan = '202400040';

-- Kết quả kiểm chứng: SoHocVienLienDoi = 1 (miễn 202400032 đang Đi viện, chỉ tách NVCN00 cho 202400056)
DECLARE @MaVPPTest int = (
    SELECT MAX(MaVPP) FROM [dbo].[ViPhamNoiVuPhong]
    WHERE MaPhong = '619' AND MaTuan = 4 AND NguoiGhiNhan = '202400040'
);
SELECT vp.MaVP, vp.MaHV, hv.HoTen, hv.TrangThai, vp.MaLoi, vp.MaVPPGoc
FROM [dbo].[ViPhamCaNhan] vp
INNER JOIN [dbo].[HocVien] hv ON vp.MaHV = hv.MaHV
WHERE vp.MaVPPGoc = @MaVPPTest;
EXEC [dbo].[sp_XoaViPhamTrongKipTruc] @LoaiBang = 'Phong', @MaBanGhi = @MaVPPTest, @NguoiThaoTac = '202400040', @NgayHienTai = '2026-11-25';
EXEC [dbo].[sp_CapNhatQuanSoHocVien]  @MaHV = '202400032', @TrangThai = N'Có mặt', @NguoiThaoTac = 'CB004';
GO

-- TEST 5: Kiểm chứng đồng bộ thống kê Tuần 1–4 & hiển thị kết quả
EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = 1;
EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = 2;
EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = 3;
EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = 4;

SELECT * FROM [dbo].[ThongKeLop]    ORDER BY MaTuan, DiemTrungBinh ASC;
SELECT * FROM [dbo].[ThongKeDaiDoi] ORDER BY MaTuan, MaDaiDoi;
GO

-- TEST 6: Kiểm chứng tự động sinh MaLoi & tự gán CapLoi khi Thủ trưởng TĐ ban hành lỗi mới (và xóa hoàn nguyên)
EXEC [dbo].[sp_QuanLyDanhMucLoi]
    @HanhDong     = 'Them',
    @MaLoi        = NULL,
    @TenLoi       = N'Sử dụng điện thoại sai quy định trong giờ tự học',
    @NhomLoi      = 'ViPham',
    @CapLoi       = NULL,
    @DiemTru      = 2.00,
    @LaLoiLon     = 0,
    @NguoiThaoTac = 'CB012';

-- Xác nhận tự sinh VP06 và CapLoi = 'HocVien', sau đó xóa để hoàn nguyên dữ liệu mẫu
DECLARE @MaLoiTuSinh varchar(10) = (
    SELECT TOP 1 MaLoi FROM [dbo].[DanhMucLoi]
    WHERE TenLoi = N'Sử dụng điện thoại sai quy định trong giờ tự học'
    ORDER BY MaLoi DESC
);
SELECT MaLoi, TenLoi, NhomLoi, CapLoi, DiemTru, LaLoiLon FROM [dbo].[DanhMucLoi] WHERE MaLoi = @MaLoiTuSinh;
EXEC [dbo].[sp_QuanLyDanhMucLoi] @HanhDong = 'Xoa', @MaLoi = @MaLoiTuSinh, @NguoiThaoTac = 'CB012';
GO
