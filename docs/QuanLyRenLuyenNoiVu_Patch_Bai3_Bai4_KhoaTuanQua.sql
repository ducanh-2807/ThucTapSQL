/* =========================================================================
   BẢN VÁ NÂNG CẤP BÀI 3 & BÀI 4: KHÓA CỨNG DỮ LIỆU TUẦN ĐÃ QUA
   Tệp: QuanLyRenLuyenNoiVu_Patch_Bai3_Bai4_KhoaTuanQua.sql
   Cơ sở dữ liệu: QuanLyRenLuyenNoiVu (Microsoft SQL Server)
   Điều kiện tiên quyết: Đã chạy Bai1-v2, Bai2-v3, Bai3-v2, Bai4.

   QUY TẮC KHÓA CỨNG TUẦN ĐÃ QUA (ÁP DỤNG MỌI VAI TRÒ, KỂ CẢ THỦ TRƯỞNG TĐ & CHỈ HUY ĐĐ):
   1. Lịch tuần (sp_QuanLyLichTuan & trg_KiemTraLichTuanKhongChongLan):
      - Khóa sửa/xóa mọi tuần đã kết thúc (CAST(DenNgayGio AS date) < Ngày hiện tại).
      - Chặn tạo tuần mới có ngày kết thúc nằm trong quá khứ.
   2. Lệnh cấm riêng Đại đội (sp_QuanLyCamTranhThuDaiDoi & trg_KiemTraCamTranhThuDaiDoi):
      - Khóa bật/cập nhật/gỡ lệnh cấm cho mọi tuần đã kết thúc.
   3. Án phạt cấm (sp_QuanLyAnPhatCam & trg_KiemTraAnPhatCam):
      - Chặn thêm mới án phạt có TuTuan thuộc tuần đã qua.
      - Khóa sửa/xóa án phạt đã hết hiệu lực (DenTuan = TuTuan + SoTuanCam - 1 < Tuần hiện tại).
      - Án phạt bắt đầu từ tuần trước nhưng VẪN CÒN HIỆU LỰC sang tuần hiện tại (DenTuan >= Tuần hiện tại)
        vẫn được phép sửa/xóa theo đúng thẩm quyền (Lớp trưởng / Chỉ huy ĐĐ).
   4. Vi phạm cá nhân & Lỗi nội vụ phòng (sp_GhiNhan*, sp_Sua*, sp_Xoa* & TRG 09, TRG 10):
      - Tự động gán @MaTuan = tuần hiện tại nếu không truyền khi ghi nhận mới; chặn ghi vào tuần đã qua.
      - Khóa cứng sửa/xóa lỗi cá nhân và lỗi phòng thuộc các tuần đã kết thúc (bảo toàn lịch sử thi đua).
   ========================================================================= */

USE [QuanLyRenLuyenNoiVu];
GO

/* =========================================================================
   PHẦN 1: CẬP NHẬT 07 STORED PROCEDURE (BÀI 3)
   ========================================================================= */

-- -------------------------------------------------------------------------
-- 1. sp_QuanLyLichTuan: Khóa sửa tuần đã qua & chặn tạo tuần quá khứ
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyLichTuan]
    @MaTuan       int           = NULL, -- NULL = Tạo tuần mới; khác NULL = Cập nhật tuần đã có
    @TenTuan      nvarchar(40)  = NULL,
    @TuNgayGio    datetime      = NULL,
    @DenNgayGio   datetime      = NULL,
    @LoaiTuan     varchar(15)   = 'BinhThuong',
    @GhiChu       nvarchar(200) = NULL,
    @NguoiThaoTac varchar(10),
    @NgayHienTai  date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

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

        IF CAST(@DenNgayGio AS date) < @NgayHienTai
            THROW 50096, N'Không được tạo tuần công tác có thời gian đã kết thúc trong quá khứ.', 1;

        IF EXISTS (
            SELECT 1 FROM [dbo].[LichTuan]
            WHERE @TuNgayGio <= DenNgayGio AND @DenNgayGio >= TuNgayGio
        )
            THROW 50039, N'Khoảng thời gian của tuần mới bị chồng lấn với một tuần đã tồn tại.', 1;

        INSERT INTO [dbo].[LichTuan] (TenTuan, TuNgayGio, DenNgayGio, LoaiTuan, GhiChu)
        VALUES (@TenTuan, @TuNgayGio, @DenNgayGio, @LoaiTuan, @GhiChu);

        SELECT CAST(SCOPE_IDENTITY() AS int) AS MaTuanMoi, N'Đã tạo tuần công tác mới thành công.' AS ThongBao;
    END
    ELSE
    BEGIN
        DECLARE @TuCu datetime, @DenCu datetime;
        SELECT @TuCu = TuNgayGio, @DenCu = DenNgayGio
        FROM [dbo].[LichTuan]
        WHERE MaTuan = @MaTuan;

        IF @DenCu IS NULL
            THROW 50040, N'Không tìm thấy tuần công tác cần cập nhật.', 1;

        -- KHÓA CỨNG TUẦN ĐÃ QUA
        IF CAST(@DenCu AS date) < @NgayHienTai
            THROW 50097, N'Tuần công tác này đã kết thúc, không được phép chỉnh sửa cấu hình lịch tuần hoặc lệnh cấm của tuần đã qua.', 1;

        DECLARE @TuMoi  datetime = ISNULL(@TuNgayGio,  @TuCu);
        DECLARE @DenMoi datetime = ISNULL(@DenNgayGio, @DenCu);

        IF @DenMoi <= @TuMoi
            THROW 50038, N'Thời điểm kết thúc tuần phải lớn hơn thời điểm bắt đầu tuần.', 1;

        IF CAST(@DenMoi AS date) < @NgayHienTai
            THROW 50096, N'Thời điểm kết thúc tuần không được nhỏ hơn ngày hiện tại.', 1;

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
-- 2. sp_QuanLyCamTranhThuDaiDoi: Khóa bật/gỡ lệnh cấm ở tuần đã qua (mọi cấp)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyCamTranhThuDaiDoi]
    @MaDaiDoi     varchar(7),
    @MaTuan       int,
    @HanhDong     varchar(10),   -- 'Bat' | 'Go'
    @LyDo         nvarchar(200) = NULL,
    @NguoiThaoTac varchar(10),
    @NgayHienTai  date          = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

    IF @HanhDong NOT IN ('Bat', 'Go')
        THROW 50041, N'Hành động chỉ chấp nhận Bat hoặc Go.', 1;

    IF NOT EXISTS (SELECT 1 FROM [dbo].[DaiDoi] WHERE MaDaiDoi = @MaDaiDoi)
        THROW 50042, N'Đại đội không tồn tại.', 1;

    DECLARE @DenNgayGioTuan datetime;
    SELECT @DenNgayGioTuan = DenNgayGio FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan;

    IF @DenNgayGioTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    -- KHÓA CỨNG TUẦN ĐÃ QUA
    IF CAST(@DenNgayGioTuan AS date) < @NgayHienTai
        THROW 50098, N'Tuần công tác này đã kết thúc, không được phép ban hành hoặc gỡ lệnh cấm tranh thủ của tuần đã qua.', 1;

    -- Kiểm tra thẩm quyền: Thủ trưởng Tiểu đoàn HOẶC Chỉ huy đúng Đại đội
    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi'   AND @MaDaiDoiCB = @MaDaiDoi        THEN 1 ELSE 0 END;

    IF @LaThuTruongTD = 0 AND @LaChiHuyDD = 0
        THROW 50043, N'Chỉ Thủ trưởng Tiểu đoàn hoặc Chỉ huy thuộc đúng Đại đội mới có quyền cấu hình lệnh cấm tranh thủ của Đại đội.', 1;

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

            SELECT N'Đã cập nhật lệnh cấm tranh thủ cho Đại đội.' AS ThongBao;
        END
        ELSE
        BEGIN
            INSERT INTO [dbo].[CamTranhThuDaiDoi] (MaDaiDoi, MaTuan, LyDo, NguoiCam, NgayCapNhat)
            VALUES (@MaDaiDoi, @MaTuan, @LyDo, @NguoiThaoTac, GETDATE());

            SELECT N'Đã ban hành lệnh cấm tranh thủ cho Đại đội.' AS ThongBao;
        END;
    END
    ELSE -- 'Go'
    BEGIN
        IF @NguoiCamCu IS NULL
            THROW 50046, N'Đại đội này hiện không có lệnh cấm tranh thủ riêng tại tuần đã chọn.', 1;

        IF @CapNguoiCamCu = 'TieuDoan' AND @LaChiHuyDD = 1
            THROW 50047, N'Cấp Đại đội không được phép gỡ lệnh cấm tranh thủ do Thủ trưởng Tiểu đoàn ban hành.', 1;

        DELETE FROM [dbo].[CamTranhThuDaiDoi]
        WHERE MaDaiDoi = @MaDaiDoi AND MaTuan = @MaTuan;

        SELECT N'Đã gỡ lệnh cấm tranh thủ riêng của Đại đội.' AS ThongBao;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- 3. sp_QuanLyAnPhatCam: Chặn thêm từ tuần cũ; khóa sửa/xóa khi đã hết hiệu lực
--    (Án phạt bắt đầu tuần trước nhưng DenTuan >= Tuần hiện tại vẫn được sửa/xóa)
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_QuanLyAnPhatCam]
    @HanhDong     varchar(10),   -- 'Them' | 'Sua' | 'Xoa'
    @MaAnPhat     int            = NULL,
    @MaHV         varchar(9)     = NULL,
    @MaVP         int            = NULL,
    @TuTuan       int            = NULL,
    @SoTuanCam    int            = NULL,
    @LyDo         nvarchar(200)  = NULL,
    @NguoiThaoTac varchar(10),
    @NgayHienTai  date           = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @NgayHienTai IS NULL
        SET @NgayHienTai = CAST(GETDATE() AS date);

    IF @HanhDong NOT IN ('Them', 'Sua', 'Xoa')
        THROW 50085, N'Hành động chỉ chấp nhận Them, Sua hoặc Xoa.', 1;

    -- Xác định tuần hiện tại theo @NgayHienTai
    DECLARE @MaTuanHienTai int = (
        SELECT TOP 1 MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
          AND @NgayHienTai <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC
    );
    IF @MaTuanHienTai IS NULL
        SELECT TOP 1 @MaTuanHienTai = MaTuan FROM [dbo].[LichTuan] ORDER BY MaTuan DESC;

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

        DECLARE @DenNgayTuTuan datetime;
        SELECT @DenNgayTuTuan = DenNgayGio FROM [dbo].[LichTuan] WHERE MaTuan = @TuTuan;

        IF @DenNgayTuTuan IS NULL
            THROW 50040, N'Tuần bắt đầu cấm không tồn tại trong LichTuan.', 1;

        IF CAST(@DenNgayTuTuan AS date) < @NgayHienTai
            THROW 50099, N'Không thể nhập án phạt bắt đầu từ tuần đã qua.', 1;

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

        SELECT CAST(SCOPE_IDENTITY() AS int) AS MaAnPhatMoi, (@TuTuan + @SoTuanCam - 1) AS DenTuan, N'Đã nhập án phạt cấm tranh thủ thành công.' AS ThongBao;
    END
    ELSE -- 'Sua' | 'Xoa'
    BEGIN
        IF @MaAnPhat IS NULL
            THROW 50093, N'Vui lòng truyền mã án phạt @MaAnPhat cần sửa/xóa.', 1;

        DECLARE @MaHVCu varchar(9), @MaLCNCu varchar(10), @MaDaiDoiCu varchar(7),
                @NguoiNhapCu varchar(10), @TuTuanCu int, @SoTuanCamCu int;
        SELECT
            @MaHVCu      = ap.MaHV,
            @MaLCNCu     = hv.MaLCN,
            @MaDaiDoiCu  = l.MaDaiDoi,
            @NguoiNhapCu = ap.NguoiNhap,
            @TuTuanCu    = ap.TuTuan,
            @SoTuanCamCu = ap.SoTuanCam
        FROM [dbo].[AnPhatCam] ap
        INNER JOIN [dbo].[HocVien] hv       ON ap.MaHV  = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
        WHERE ap.MaAnPhat = @MaAnPhat;

        IF @MaHVCu IS NULL
            THROW 50094, N'Không tìm thấy bản ghi án phạt cấm.', 1;

        -- KHÓA ÁN PHẠT ĐÃ HẾT HIỆU LỰC (DenTuan < Tuần hiện tại); CÒN HIỆU LỰC VẪN CHO SỬA/XÓA
        IF (@TuTuanCu + @SoTuanCamCu - 1) < @MaTuanHienTai
            THROW 50100, N'Án phạt này đã hết hiệu lực ở tuần đã qua, không được phép sửa hoặc xóa.', 1;

        IF @MaDaiDoiCB IS NOT NULL AND @MaDaiDoiCu <> @MaDaiDoiCB
            THROW 50090, N'Chỉ huy Đại đội chỉ được sửa/xóa án phạt của học viên thuộc Đại đội mình.', 1;

        IF @MaLCNLT IS NOT NULL AND (@MaLCNCu <> @MaLCNLT OR @NguoiNhapCu <> @NguoiThaoTac)
            THROW 50095, N'Lớp trưởng chỉ được sửa/xóa án phạt của lớp mình do chính mình nhập (không được can thiệp án phạt do Chỉ huy Đại đội nhập).', 1;

        IF @HanhDong = 'Sua'
        BEGIN
            IF @TuTuan IS NOT NULL AND @TuTuan <> @TuTuanCu
            BEGIN
                DECLARE @DenNgayMoi datetime;
                SELECT @DenNgayMoi = DenNgayGio FROM [dbo].[LichTuan] WHERE MaTuan = @TuTuan;
                IF @DenNgayMoi IS NULL
                    THROW 50040, N'Tuần bắt đầu cấm không tồn tại.', 1;
                IF CAST(@DenNgayMoi AS date) < @NgayHienTai
                    THROW 50099, N'Không được đổi tuần bắt đầu án phạt về tuần đã qua.', 1;
            END;

            IF @SoTuanCam IS NOT NULL AND @SoTuanCam <= 0
                THROW 50088, N'Số tuần cấm phải lớn hơn 0.', 1;

            DECLARE @TuTuanSauSua    int = ISNULL(@TuTuan,    @TuTuanCu);
            DECLARE @SoTuanCamSauSua int = ISNULL(@SoTuanCam, @SoTuanCamCu);

            IF (@TuTuanSauSua + @SoTuanCamSauSua - 1) < @MaTuanHienTai
                THROW 50100, N'Không thể rút ngắn án phạt khiến tuần kết thúc lùi về tuần đã qua.', 1;

            UPDATE [dbo].[AnPhatCam]
            SET TuTuan    = @TuTuanSauSua,
                SoTuanCam = @SoTuanCamSauSua,
                LyDo      = ISNULL(NULLIF(LTRIM(RTRIM(@LyDo)), N''), LyDo)
            WHERE MaAnPhat = @MaAnPhat;

            SELECT @MaAnPhat AS MaAnPhat, (@TuTuanSauSua + @SoTuanCamSauSua - 1) AS DenTuan, N'Đã cập nhật án phạt cấm thành công.' AS ThongBao;
        END
        ELSE -- 'Xoa'
        BEGIN
            DELETE FROM [dbo].[AnPhatCam] WHERE MaAnPhat = @MaAnPhat;
            SELECT @MaAnPhat AS MaAnPhat, N'Đã gỡ/xóa án phạt cấm thành công.' AS ThongBao;
        END;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- 4. sp_GhiNhanViPhamCaNhan: Tự nhận tuần hiện tại nếu @MaTuan IS NULL; chặn ghi vào tuần cũ
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_GhiNhanViPhamCaNhan]
    @MaHV          varchar(9),
    @MaLoi         varchar(10),
    @MaTuan        int           = NULL,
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
    DECLARE @NgayCham    date = CAST(@ThoiGian AS date);
    DECLARE @NgayHienTai date = CAST(GETDATE() AS date);

    -- Tự đồng bộ tuần nếu cần và tự lấy tuần hiện tại nếu @MaTuan IS NULL
    IF @MaTuan IS NULL
    BEGIN
        SELECT TOP 1 @MaTuan = MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayCham >= CAST(TuNgayGio AS date)
          AND @NgayCham <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC;

        IF @MaTuan IS NULL
        BEGIN
            EXEC [dbo].[sp_DongBoLichHeThong] @NgayHienTai = @NgayCham;
            SELECT TOP 1 @MaTuan = MaTuan
            FROM [dbo].[LichTuan]
            WHERE @NgayCham >= CAST(TuNgayGio AS date)
              AND @NgayCham <= CAST(DenNgayGio AS date)
            ORDER BY MaTuan DESC;
        END;
    END;

    IF @CapCham NOT IN ('DaiDoi', 'TieuDoan')
        THROW 50061, N'Cấp chấm chỉ chấp nhận DaiDoi hoặc TieuDoan.', 1;

    DECLARE @MaDaiDoiHV varchar(7);
    SELECT @MaDaiDoiHV = l.MaDaiDoi
    FROM [dbo].[HocVien] hv
    INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
    WHERE hv.MaHV = @MaHV;

    IF @MaDaiDoiHV IS NULL
        THROW 50062, N'Học viên không tồn tại.', 1;

    DECLARE @DenNgayTuan datetime;
    SELECT @DenNgayTuan = DenNgayGio FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan;
    IF @DenNgayTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    IF CAST(@DenNgayTuan AS date) < @NgayHienTai
        THROW 50101, N'Tuần công tác này đã kết thúc, không được ghi nhận thêm lỗi vi phạm vào tuần đã qua.', 1;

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

        INSERT INTO [dbo].[ViPhamCaNhan] (MaHV, MaLoi, MaTuan, ThoiGianViPham, CapCham, DiemTruApDung, MaVPPGoc, NguoiGhiNhan, GhiChu)
        VALUES (@MaHV, @MaLoi, @MaTuan, @ThoiGian, @CapCham, @DiemTruApDung, NULL, @NguoiGhiNhan, @GhiChu);

        DECLARE @MaVPMoi int = CAST(SCOPE_IDENTITY() AS int);

        COMMIT TRANSACTION;

        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;

        SELECT @MaVPMoi AS MaVPMoi, @MaTuan AS MaTuan, @DiemTruApDung AS DiemTruApDung, N'Đã ghi nhận lỗi vi phạm cá nhân thành công.' AS ThongBao;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -------------------------------------------------------------------------
-- 5. sp_GhiNhanViPhamPhong: Tự nhận tuần hiện tại nếu @MaTuan IS NULL; chặn ghi vào tuần cũ
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE [dbo].[sp_GhiNhanViPhamPhong]
    @MaPhong       varchar(5),
    @MaLoi         varchar(10),
    @MaTuan        int          = NULL,
    @ThoiGian      datetime     = NULL,
    @CapCham       varchar(8),  -- 'DaiDoi' | 'TieuDoan'
    @DiemTruApDung decimal(4,2) = NULL,
    @NguoiGhiNhan  varchar(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ThoiGian IS NULL SET @ThoiGian = GETDATE();
    DECLARE @NgayCham    date = CAST(@ThoiGian AS date);
    DECLARE @NgayHienTai date = CAST(GETDATE() AS date);

    IF @MaTuan IS NULL
    BEGIN
        SELECT TOP 1 @MaTuan = MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayCham >= CAST(TuNgayGio AS date)
          AND @NgayCham <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC;

        IF @MaTuan IS NULL
        BEGIN
            EXEC [dbo].[sp_DongBoLichHeThong] @NgayHienTai = @NgayCham;
            SELECT TOP 1 @MaTuan = MaTuan
            FROM [dbo].[LichTuan]
            WHERE @NgayCham >= CAST(TuNgayGio AS date)
              AND @NgayCham <= CAST(DenNgayGio AS date)
            ORDER BY MaTuan DESC;
        END;
    END;

    IF @CapCham NOT IN ('DaiDoi', 'TieuDoan')
        THROW 50061, N'Cấp chấm chỉ chấp nhận DaiDoi hoặc TieuDoan.', 1;

    DECLARE @MaDaiDoiPhong varchar(7);
    SELECT @MaDaiDoiPhong = MaDaiDoi FROM [dbo].[PhongO] WHERE MaPhong = @MaPhong;
    IF @MaDaiDoiPhong IS NULL
        THROW 50070, N'Phòng ở không tồn tại.', 1;

    DECLARE @DenNgayTuan datetime;
    SELECT @DenNgayTuan = DenNgayGio FROM [dbo].[LichTuan] WHERE MaTuan = @MaTuan;
    IF @DenNgayTuan IS NULL
        THROW 50040, N'Tuần công tác không tồn tại.', 1;

    IF CAST(@DenNgayTuan AS date) < @NgayHienTai
        THROW 50101, N'Tuần công tác này đã kết thúc, không được ghi nhận thêm lỗi nội vụ phòng vào tuần đã qua.', 1;

    DECLARE @NhomLoi varchar(20), @TenLoi nvarchar(100), @DiemMacDinh decimal(4,2);
    SELECT @NhomLoi = NhomLoi, @TenLoi = TenLoi, @DiemMacDinh = DiemTru
    FROM [dbo].[DanhMucLoi]
    WHERE MaLoi = @MaLoi;

    IF @NhomLoi IS NULL
        THROW 50063, N'Mã lỗi chưa được định nghĩa trong Danh mục lỗi.', 1;

    IF @NhomLoi <> 'NoiVuTapThe'
        THROW 50071, N'Thủ tục chấm phòng chỉ chấp nhận các mã lỗi thuộc nhóm NoiVuTapThe.', 1;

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

        DECLARE @MaVPPMoi int = CAST(SCOPE_IDENTITY() AS int);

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
            @MaTuan   AS MaTuan,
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
-- 6. sp_SuaViPhamTrongKipTruc: Khóa sửa lỗi cá nhân & lỗi phòng thuộc tuần đã qua (mọi vai trò)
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

    IF @NgayHienTai IS NULL SET @NgayHienTai = CAST(GETDATE() AS date);

    IF @LoaiBang NOT IN ('CaNhan', 'Phong')
        THROW 50072, N'Loại bảng chỉ chấp nhận CaNhan hoặc Phong.', 1;

    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi' THEN 1 ELSE 0 END;

    DECLARE @CapCham varchar(8), @MaTuan int, @DenNgayTuan datetime,
            @NguoiGhiGoc varchar(10), @NgayGhiGoc date, @MaDaiDoiBanGhi varchar(7);

    IF @LoaiBang = 'CaNhan'
    BEGIN
        DECLARE @MaVPPGoc int, @MaHVCu varchar(9), @MaLoiCu varchar(10);
        SELECT
            @CapCham        = vp.CapCham,
            @MaTuan         = vp.MaTuan,
            @DenNgayTuan    = lt.DenNgayGio,
            @NguoiGhiGoc    = vp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vp.ThoiGianViPham AS date),
            @MaDaiDoiBanGhi = l.MaDaiDoi,
            @MaVPPGoc       = vp.MaVPPGoc,
            @MaHVCu         = vp.MaHV,
            @MaLoiCu        = vp.MaLoi
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[HocVien] hv       ON vp.MaHV   = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN  = l.MaLCN
        INNER JOIN [dbo].[LichTuan] lt      ON vp.MaTuan = lt.MaTuan
        WHERE vp.MaVP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50073, N'Không tìm thấy bản ghi vi phạm cá nhân cần sửa.', 1;

        -- KHÓA CỨNG TUẦN ĐÃ QUA
        IF CAST(@DenNgayTuan AS date) < @NgayHienTai
            THROW 50102, N'Tuần công tác này đã kết thúc, không được phép sửa lỗi vi phạm cá nhân của tuần đã qua.', 1;

        IF @MaVPPGoc IS NOT NULL OR @MaLoiCu = 'NVCN00'
            THROW 50074, N'Không được sửa lẻ bản ghi liên đới phòng NVCN00. Hãy sửa hoặc xóa tại bản ghi lỗi phòng gốc.', 1;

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
        SELECT N'Đã cập nhật bản ghi vi phạm cá nhân thành công.' AS ThongBao;
    END
    ELSE -- 'Phong'
    BEGIN
        DECLARE @MaPhong varchar(5);
        SELECT
            @CapCham        = vpp.CapCham,
            @MaTuan         = vpp.MaTuan,
            @DenNgayTuan    = lt.DenNgayGio,
            @NguoiGhiGoc    = vpp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vpp.ThoiGianCham AS date),
            @MaDaiDoiBanGhi = p.MaDaiDoi,
            @MaPhong        = vpp.MaPhong
        FROM [dbo].[ViPhamNoiVuPhong] vpp
        INNER JOIN [dbo].[PhongO] p    ON vpp.MaPhong = p.MaPhong
        INNER JOIN [dbo].[LichTuan] lt ON vpp.MaTuan  = lt.MaTuan
        WHERE vpp.MaVPP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50079, N'Không tìm thấy bản ghi vi phạm nội vụ phòng cần sửa.', 1;

        -- KHÓA CỨNG TUẦN ĐÃ QUA
        IF CAST(@DenNgayTuan AS date) < @NgayHienTai
            THROW 50102, N'Tuần công tác này đã kết thúc, không được phép sửa lỗi nội vụ phòng của tuần đã qua.', 1;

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
            SELECT N'Đã cập nhật bản ghi lỗi nội vụ phòng thành công.' AS ThongBao;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH
    END;
END;
GO

-- -------------------------------------------------------------------------
-- 7. sp_XoaViPhamTrongKipTruc: Khóa xóa lỗi cá nhân & lỗi phòng thuộc tuần đã qua (mọi vai trò)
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

    IF @NgayHienTai IS NULL SET @NgayHienTai = CAST(GETDATE() AS date);

    IF @LoaiBang NOT IN ('CaNhan', 'Phong')
        THROW 50072, N'Loại bảng chỉ chấp nhận CaNhan hoặc Phong.', 1;

    DECLARE @CapQuanLyCB varchar(8), @ChucVuCB nvarchar(25), @MaDaiDoiCB varchar(7);
    SELECT @CapQuanLyCB = CapQuanLy, @ChucVuCB = ChucVu, @MaDaiDoiCB = MaDaiDoi
    FROM [dbo].[CanBo]
    WHERE MaCB = @NguoiThaoTac;

    DECLARE @LaThuTruongTD bit = CASE WHEN @CapQuanLyCB = 'TieuDoan' AND @ChucVuCB NOT LIKE N'%Trợ lý%' THEN 1 ELSE 0 END;
    DECLARE @LaChiHuyDD    bit = CASE WHEN @CapQuanLyCB = 'DaiDoi' THEN 1 ELSE 0 END;

    DECLARE @CapCham varchar(8), @MaTuan int, @DenNgayTuan datetime,
            @NguoiGhiGoc varchar(10), @NgayGhiGoc date, @MaDaiDoiBanGhi varchar(7);

    IF @LoaiBang = 'CaNhan'
    BEGIN
        DECLARE @MaVPPGoc int, @MaLoi varchar(10);
        SELECT
            @CapCham        = vp.CapCham,
            @MaTuan         = vp.MaTuan,
            @DenNgayTuan    = lt.DenNgayGio,
            @NguoiGhiGoc    = vp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vp.ThoiGianViPham AS date),
            @MaDaiDoiBanGhi = l.MaDaiDoi,
            @MaVPPGoc       = vp.MaVPPGoc,
            @MaLoi          = vp.MaLoi
        FROM [dbo].[ViPhamCaNhan] vp
        INNER JOIN [dbo].[HocVien] hv       ON vp.MaHV   = hv.MaHV
        INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN  = l.MaLCN
        INNER JOIN [dbo].[LichTuan] lt      ON vp.MaTuan = lt.MaTuan
        WHERE vp.MaVP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50073, N'Không tìm thấy bản ghi vi phạm cá nhân cần xóa.', 1;

        -- KHÓA CỨNG TUẦN ĐÃ QUA
        IF CAST(@DenNgayTuan AS date) < @NgayHienTai
            THROW 50103, N'Tuần công tác này đã kết thúc, không được phép xóa lỗi vi phạm cá nhân của tuần đã qua.', 1;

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

        SELECT N'Đã xóa bản ghi vi phạm cá nhân thành công.' AS ThongBao;
    END
    ELSE -- 'Phong'
    BEGIN
        SELECT
            @CapCham        = vpp.CapCham,
            @MaTuan         = vpp.MaTuan,
            @DenNgayTuan    = lt.DenNgayGio,
            @NguoiGhiGoc    = vpp.NguoiGhiNhan,
            @NgayGhiGoc     = CAST(vpp.ThoiGianCham AS date),
            @MaDaiDoiBanGhi = p.MaDaiDoi
        FROM [dbo].[ViPhamNoiVuPhong] vpp
        INNER JOIN [dbo].[PhongO] p    ON vpp.MaPhong = p.MaPhong
        INNER JOIN [dbo].[LichTuan] lt ON vpp.MaTuan  = lt.MaTuan
        WHERE vpp.MaVPP = @MaBanGhi;

        IF @CapCham IS NULL
            THROW 50079, N'Không tìm thấy bản ghi vi phạm nội vụ phòng cần xóa.', 1;

        -- KHÓA CỨNG TUẦN ĐÃ QUA
        IF CAST(@DenNgayTuan AS date) < @NgayHienTai
            THROW 50103, N'Tuần công tác này đã kết thúc, không được phép xóa lỗi nội vụ phòng của tuần đã qua.', 1;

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

        DELETE FROM [dbo].[ViPhamNoiVuPhong] WHERE MaVPP = @MaBanGhi;
        EXEC [dbo].[sp_CapNhatThongKeTuan] @MaTuan = @MaTuan;

        SELECT N'Đã xóa bản ghi lỗi phòng cùng toàn bộ lỗi liên đới NVCN00.' AS ThongBao;
    END;
END;
GO


/* =========================================================================
   PHẦN 2: CẬP NHẬT 05 TRIGGER (BÀI 4) — BẢO VỆ TUẦN ĐÃ QUA NGAY Ở TẦNG BẢNG
   ========================================================================= */

-- -------------------------------------------------------------------------
-- TRG 05: trg_KiemTraLichTuanKhongChongLan (LichTuan — AFTER INSERT, UPDATE, DELETE)
-- Chặn chồng lấn tuần + khóa sửa/xóa mọi tuần đã kết thúc
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER [dbo].[trg_KiemTraLichTuanKhongChongLan]
ON [dbo].[LichTuan]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @NgayHienTai date = COALESCE(TRY_CAST(SESSION_CONTEXT(N'NgayKipTruc') AS date), CAST(GETDATE() AS date));

    -- Khóa sửa/xóa tuần đã kết thúc
    IF EXISTS (SELECT 1 FROM deleted WHERE CAST(DenNgayGio AS date) < @NgayHienTai)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51021, N'Tuần công tác đã kết thúc, không được phép sửa hoặc xóa bản ghi trong LichTuan.', 1;
    END;

    -- Chặn chồng lấn thời gian khi INSERT / UPDATE
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN [dbo].[LichTuan] lt
            ON lt.MaTuan <> i.MaTuan
           AND i.TuNgayGio <= lt.DenNgayGio
           AND i.DenNgayGio >= lt.TuNgayGio
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51004, N'Khoảng thời gian của tuần công tác bị chồng lấn với một tuần khác đã tồn tại trong LichTuan.', 1;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- TRG 09: trg_KiemTraKipTruc_VPCN (ViPhamCaNhan — AFTER UPDATE, DELETE)
-- Bổ sung khóa cứng sửa/xóa mọi lỗi cá nhân thuộc tuần đã qua
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER [dbo].[trg_KiemTraKipTruc_VPCN]
ON [dbo].[ViPhamCaNhan]
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF TRIGGER_NESTLEVEL(OBJECT_ID(N'dbo.trg_XuLyLoiTapThePhong')) > 0
        RETURN;

    -- Cho qua ON DELETE CASCADE hợp lệ từ ViPhamNoiVuPhong (vốn đã bị TRG 10 kiểm tra tuần cũ trước khi xóa cha)
    IF NOT EXISTS (SELECT 1 FROM inserted)
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM deleted d
            WHERE d.MaVPPGoc IS NULL
               OR EXISTS (SELECT 1 FROM [dbo].[ViPhamNoiVuPhong] vpp WHERE vpp.MaVPP = d.MaVPPGoc)
        )
            RETURN;

        IF EXISTS (
            SELECT 1 FROM deleted d
            WHERE d.MaVPPGoc IS NOT NULL
              AND EXISTS (SELECT 1 FROM [dbo].[ViPhamNoiVuPhong] vpp WHERE vpp.MaVPP = d.MaVPPGoc)
        )
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 51013, N'Không được xóa lẻ lỗi liên đới phòng NVCN00. Hãy xóa bản ghi lỗi phòng gốc trên ViPhamNoiVuPhong.', 1;
        END;
    END;

    DECLARE @VaiTroCtx   nvarchar(50) = TRY_CAST(SESSION_CONTEXT(N'VaiTroThaoTac') AS nvarchar(50));
    DECLARE @NguoiCtx    varchar(10)  = TRY_CAST(SESSION_CONTEXT(N'NguoiThaoTac')  AS varchar(10));
    DECLARE @NgayTrucCtx date         = COALESCE(TRY_CAST(SESSION_CONTEXT(N'NgayKipTruc') AS date), CAST(GETDATE() AS date));

    -- KHÓA CỨNG TUẦN ĐÃ QUA (áp dụng mọi vai trò)
    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN [dbo].[LichTuan] lt ON d.MaTuan = lt.MaTuan
        WHERE CAST(lt.DenNgayGio AS date) < @NgayTrucCtx
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51025, N'Tuần công tác đã kết thúc, không được phép sửa hoặc xóa lỗi vi phạm cá nhân của tuần đã qua.', 1;
    END;

    DECLARE @LaTrucBanHoacTroLy bit = CASE
        WHEN @VaiTroCtx IN (N'TrucBanDaiDoi', N'TrucBanTieuDoan', N'TroLyTieuDoan')
          OR IS_ROLEMEMBER(N'Role_TrucBan')       = 1
          OR IS_ROLEMEMBER(N'Role_TroLyTieuDoan') = 1
        THEN 1 ELSE 0
    END;

    IF @LaTrucBanHoacTroLy = 1
    BEGIN
        IF EXISTS (
            SELECT 1 FROM deleted d
            WHERE CAST(d.ThoiGianViPham AS date) <> @NgayTrucCtx
               OR (@NguoiCtx IS NOT NULL AND d.NguoiGhiNhan <> @NguoiCtx)
               OR (
                   d.CapCham = 'DaiDoi'
                   AND NOT EXISTS (
                       SELECT 1 FROM [dbo].[LichTrucBan] ltb
                       WHERE ltb.CapTruc  = 'DaiDoi'
                         AND ltb.NgayTruc = @NgayTrucCtx
                         AND ltb.MaHV     = d.NguoiGhiNhan
                   )
               )
               OR (
                   d.CapCham = 'TieuDoan'
                   AND NOT EXISTS (
                       SELECT 1 FROM [dbo].[LichTrucBan] ltb
                       WHERE ltb.CapTruc  = 'TieuDoan'
                         AND ltb.NgayTruc = @NgayTrucCtx
                         AND ltb.MaCB     = d.NguoiGhiNhan
                   )
               )
        )
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 51014, N'Trực ban chỉ được sửa hoặc xóa bản ghi vi phạm do chính mình ghi nhận trong đúng ngày kíp trực.', 1;
        END;
    END;

    IF @VaiTroCtx = N'ChiHuyDaiDoi'
       AND EXISTS (SELECT 1 FROM deleted WHERE CapCham = 'TieuDoan')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51015, N'Chỉ huy Đại đội không được sửa hoặc xóa lỗi vi phạm do cấp Tiểu đoàn chấm.', 1;
    END;

    IF @VaiTroCtx = N'ThuTruongTieuDoan'
       AND EXISTS (SELECT 1 FROM deleted WHERE CapCham = 'DaiDoi')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51016, N'Thủ trưởng Tiểu đoàn chỉ chỉnh sửa hoặc xóa các lỗi vi phạm thuộc cấp Tiểu đoàn.', 1;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- TRG 10: trg_KiemTraKipTruc_VPNVP (ViPhamNoiVuPhong — AFTER UPDATE, DELETE)
-- Bổ sung khóa cứng sửa/xóa mọi lỗi nội vụ phòng thuộc tuần đã qua
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER [dbo].[trg_KiemTraKipTruc_VPNVP]
ON [dbo].[ViPhamNoiVuPhong]
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @VaiTroCtx   nvarchar(50) = TRY_CAST(SESSION_CONTEXT(N'VaiTroThaoTac') AS nvarchar(50));
    DECLARE @NguoiCtx    varchar(10)  = TRY_CAST(SESSION_CONTEXT(N'NguoiThaoTac')  AS varchar(10));
    DECLARE @NgayTrucCtx date         = COALESCE(TRY_CAST(SESSION_CONTEXT(N'NgayKipTruc') AS date), CAST(GETDATE() AS date));

    -- KHÓA CỨNG TUẦN ĐÃ QUA (áp dụng mọi vai trò)
    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN [dbo].[LichTuan] lt ON d.MaTuan = lt.MaTuan
        WHERE CAST(lt.DenNgayGio AS date) < @NgayTrucCtx
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51026, N'Tuần công tác đã kết thúc, không được phép sửa hoặc xóa lỗi nội vụ phòng của tuần đã qua.', 1;
    END;

    DECLARE @LaTrucBanHoacTroLy bit = CASE
        WHEN @VaiTroCtx IN (N'TrucBanDaiDoi', N'TrucBanTieuDoan', N'TroLyTieuDoan')
          OR IS_ROLEMEMBER(N'Role_TrucBan')       = 1
          OR IS_ROLEMEMBER(N'Role_TroLyTieuDoan') = 1
        THEN 1 ELSE 0
    END;

    IF @LaTrucBanHoacTroLy = 1
    BEGIN
        IF EXISTS (
            SELECT 1 FROM deleted d
            WHERE CAST(d.ThoiGianCham AS date) <> @NgayTrucCtx
               OR (@NguoiCtx IS NOT NULL AND d.NguoiGhiNhan <> @NguoiCtx)
               OR (
                   d.CapCham = 'DaiDoi'
                   AND NOT EXISTS (
                       SELECT 1 FROM [dbo].[LichTrucBan] ltb
                       WHERE ltb.CapTruc  = 'DaiDoi'
                         AND ltb.NgayTruc = @NgayTrucCtx
                         AND ltb.MaHV     = d.NguoiGhiNhan
                   )
               )
               OR (
                   d.CapCham = 'TieuDoan'
                   AND NOT EXISTS (
                       SELECT 1 FROM [dbo].[LichTrucBan] ltb
                       WHERE ltb.CapTruc  = 'TieuDoan'
                         AND ltb.NgayTruc = @NgayTrucCtx
                         AND ltb.MaCB     = d.NguoiGhiNhan
                   )
               )
        )
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 51017, N'Trực ban chỉ được sửa hoặc xóa lỗi nội vụ phòng do chính mình chấm trong đúng ngày kíp trực.', 1;
        END;
    END;

    IF @VaiTroCtx = N'ChiHuyDaiDoi'
       AND EXISTS (SELECT 1 FROM deleted WHERE CapCham = 'TieuDoan')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51015, N'Chỉ huy Đại đội không được sửa hoặc xóa lỗi phòng do cấp Tiểu đoàn chấm.', 1;
    END;

    IF @VaiTroCtx = N'ThuTruongTieuDoan'
       AND EXISTS (SELECT 1 FROM deleted WHERE CapCham = 'DaiDoi')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51016, N'Thủ trưởng Tiểu đoàn chỉ chỉnh sửa hoặc xóa các lỗi nội vụ phòng thuộc cấp Tiểu đoàn.', 1;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- TRG 11: trg_KiemTraAnPhatCam (AnPhatCam — AFTER INSERT, UPDATE, DELETE)
-- Khóa sửa/xóa án phạt đã hết hiệu lực (DenTuan < Tuần hiện tại);
-- chặn thêm mới từ tuần cũ; vẫn cho sửa/xóa án phạt còn hiệu lực sang tuần hiện tại
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER [dbo].[trg_KiemTraAnPhatCam]
ON [dbo].[AnPhatCam]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @NgayHienTai date = COALESCE(TRY_CAST(SESSION_CONTEXT(N'NgayKipTruc') AS date), CAST(GETDATE() AS date));
    DECLARE @MaTuanHienTai int = (
        SELECT TOP 1 MaTuan
        FROM [dbo].[LichTuan]
        WHERE @NgayHienTai >= CAST(TuNgayGio AS date)
          AND @NgayHienTai <= CAST(DenNgayGio AS date)
        ORDER BY MaTuan DESC
    );
    IF @MaTuanHienTai IS NULL
        SELECT TOP 1 @MaTuanHienTai = MaTuan FROM [dbo].[LichTuan] ORDER BY MaTuan DESC;

    -- 1) Khóa sửa/xóa án phạt đã hết hiệu lực
    IF EXISTS (
        SELECT 1 FROM deleted d
        WHERE (d.TuTuan + d.SoTuanCam - 1) < @MaTuanHienTai
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51023, N'Án phạt cấm đã hết hiệu lực ở tuần đã qua, không được phép sửa hoặc xóa.', 1;
    END;

    -- 2) Chặn thêm mới án phạt bắt đầu ở tuần cũ
    IF NOT EXISTS (SELECT 1 FROM deleted)
       AND EXISTS (
           SELECT 1
           FROM inserted i
           INNER JOIN [dbo].[LichTuan] lt ON i.TuTuan = lt.MaTuan
           WHERE CAST(lt.DenNgayGio AS date) < @NgayHienTai
       )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51024, N'Không thể thêm mới án phạt bắt đầu từ tuần đã qua.', 1;
    END;

    -- 3) Khi sửa không được rút ngắn án phạt thành đã hết hạn trong quá khứ
    IF EXISTS (SELECT 1 FROM deleted)
       AND EXISTS (
           SELECT 1 FROM inserted i
           WHERE (i.TuTuan + i.SoTuanCam - 1) < @MaTuanHienTai
       )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51023, N'Không được sửa án phạt khiến tuần kết thúc rơi vào tuần đã qua.', 1;
    END;

    -- 4) Kiểm tra khớp MaVP & NguoiNhap (chỉ khi INSERT/UPDATE)
    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            INNER JOIN [dbo].[ViPhamCaNhan] vp ON i.MaVP = vp.MaVP
            WHERE i.MaVP IS NOT NULL AND vp.MaHV <> i.MaHV
        )
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 51018, N'Mã lỗi vi phạm gốc (MaVP) trong AnPhatCam không thuộc học viên bị áp án phạt.', 1;
        END;

        IF EXISTS (
            SELECT 1
            FROM inserted i
            INNER JOIN [dbo].[HocVien] hv       ON i.MaHV   = hv.MaHV
            INNER JOIN [dbo].[LopChuyenNganh] l ON hv.MaLCN = l.MaLCN
            WHERE NOT EXISTS (
                SELECT 1 FROM [dbo].[HocVien] lt
                WHERE lt.MaHV = i.NguoiNhap AND lt.LaLopTruong = 1 AND lt.MaLCN = hv.MaLCN
            )
            AND NOT EXISTS (
                SELECT 1 FROM [dbo].[CanBo] cb
                WHERE cb.MaCB = i.NguoiNhap AND cb.CapQuanLy = 'DaiDoi' AND cb.MaDaiDoi = l.MaDaiDoi
            )
        )
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 51019, N'Người nhập án phạt cấm phải là Lớp trưởng cùng lớp hoặc Chỉ huy thuộc cùng Đại đội với học viên.', 1;
        END;
    END;
END;
GO

-- -------------------------------------------------------------------------
-- TRG 12: trg_KiemTraCamTranhThuDaiDoi (CamTranhThuDaiDoi — AFTER INSERT, UPDATE, DELETE)
-- Bổ sung khóa cứng bật/sửa/gỡ lệnh cấm cho tuần đã qua
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER [dbo].[trg_KiemTraCamTranhThuDaiDoi]
ON [dbo].[CamTranhThuDaiDoi]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @NgayHienTai date = COALESCE(TRY_CAST(SESSION_CONTEXT(N'NgayKipTruc') AS date), CAST(GETDATE() AS date));

    -- Khóa mọi thao tác thêm/sửa/xóa lệnh cấm của tuần đã kết thúc
    IF EXISTS (
        SELECT 1
        FROM (SELECT MaTuan FROM inserted UNION SELECT MaTuan FROM deleted) u
        INNER JOIN [dbo].[LichTuan] lt ON u.MaTuan = lt.MaTuan
        WHERE CAST(lt.DenNgayGio AS date) < @NgayHienTai
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51022, N'Tuần công tác đã kết thúc, không được phép thêm, sửa hoặc gỡ lệnh cấm tranh thủ Đại đội của tuần đã qua.', 1;
    END;

    -- Kiểm tra thẩm quyền NguoiCam khi INSERT / UPDATE
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN [dbo].[CanBo] cb ON i.NguoiCam = cb.MaCB
        WHERE NOT (
            (cb.CapQuanLy = 'DaiDoi'   AND cb.MaDaiDoi = i.MaDaiDoi)
            OR (cb.CapQuanLy = 'TieuDoan' AND cb.ChucVu NOT LIKE N'%Trợ lý%')
        )
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51020, N'Chỉ Thủ trưởng Tiểu đoàn hoặc Chỉ huy thuộc đúng Đại đội mới được ban hành lệnh cấm tranh thủ Đại đội.', 1;
    END;
END;
GO

-- Đảm bảo quyền EXECUTE đầy đủ sau khi ALTER các SP
GRANT EXECUTE ON [dbo].[sp_QuanLyLichTuan]         TO [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyCamTranhThuDaiDoi] TO [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_QuanLyAnPhatCam]        TO [Role_HocVien], [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_GhiNhanViPhamCaNhan]    TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_GhiNhanViPhamPhong]     TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi];
GRANT EXECUTE ON [dbo].[sp_SuaViPhamTrongKipTruc]  TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GRANT EXECUTE ON [dbo].[sp_XoaViPhamTrongKipTruc]  TO [Role_TrucBan], [Role_TroLyTieuDoan], [Role_ChiHuyDaiDoi], [Role_ThuTruongTieuDoan];
GO
