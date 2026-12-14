# HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT, NỘI VỤ & ĐÁNH GIÁ TRANH THỦ HỌC VIÊN

Tài liệu hướng dẫn kiến trúc, cài đặt cơ sở dữ liệu, chạy phát triển (Dev), đóng gói demo một lệnh và kiểm thử đầy đủ 06 vai trò trên trạng thái mã nguồn & SQL hiện tại.

---

## 1. Tổng quan đề tài & Kiến trúc hệ thống

Hệ thống phục vụ công tác quản lý quân số hằng ngày, chấm điểm kỷ luật – nội vụ cá nhân / nội vụ phòng ở, quản lý lịch trực ban 2 cấp (Đại đội & Tiểu đoàn), xử lý án phạt cấm tranh thủ và tổng hợp đánh giá **Nhãn Xanh / Nhãn Đỏ** + **Cảnh báo 04 mức** theo tuần công tác.

| Tầng | Công nghệ sử dụng | Vai trò chính |
| :--- | :--- | :--- |
| **Frontend** | React 19, Vite 6 (Node.js 22+), Tailwind CSS v4, GSAP (`gsap`, `@gsap/react`, `Flip`), Lucide Icons | Giao diện **Apple Light Liquid Glass** đa tầng (`LiquidBackground` mesh `#EDF5F2`, `GlassCard` ánh sáng gương `--mx`/`--my`, `GlassRail` & `SegmentedGlassTabs` dùng GSAP `Flip`, chuyển cảnh không gian, KPI roll-up, `SqlMultiFilterPopover`). |
| **Backend** | Python FastAPI, Uvicorn, `pyodbc`, Pydantic v2, `itsdangerous`, `python-dotenv` | Cung cấp REST API (`/api/*`), kết nối SQL Server qua **Windows Authentication** (`Trusted_Connection=yes`), tự fallback `ODBC Driver 17` → `ODBC Driver 18 for SQL Server`, truyền `SESSION_CONTEXT` (`VaiTroThaoTac`, `NguoiThaoTac`, `NgayKipTruc`) và bọc lô thao tác bằng giao dịch **All-or-Nothing** (`autocommit=False`). |
| **Database** | Microsoft SQL Server (`QuanLyRenLuyenNoiVu`) | Toàn bộ logic nghiệp vụ, ràng buộc tuần quá khứ, đồng bộ lịch tự động, 02 Cursor nghiệp vụ và lọc/tìm kiếm dữ liệu. |

### Nguyên tắc thiết kế bắt buộc đang áp dụng
1. **0 dòng SQL viết tay trong Python:** Mọi endpoint FastAPI trong `backend/routers/*.py` chỉ gọi `EXEC dbo.sp_...` qua `exec_sp_read`, `exec_sp_write` hoặc `exec_batch_transaction` trong `backend/db.py`.
2. **100% lọc & tìm kiếm tại SQL Server:** Mọi ô tìm kiếm (debounce ~250–280ms + `AbortController`) và bộ lọc phân tầng (`@DsMaDaiDoi`, `@DsMaLCN`, `@DsMaPhong`, `@DsMaTuan`, thuộc tính đơn) đều gửi tham số thẳng xuống Stored Procedure (`WHERE ... STRING_SPLIT(...)`); Backend và Frontend không tự `.filter()` mảng dữ liệu.
3. **Đăng nhập đa tab độc lập (`sessionStorage` + Bearer JWT):** `POST /api/auth/login` trả `access_token` trong JSON (không set Cookie); mỗi tab trình duyệt lưu token riêng trong `sessionStorage` và gửi kèm header `Authorization: Bearer <token>`, giúp mở song song nhiều tài khoản trên nhiều tab không ghi đè quyền nhau.

---

## 2. Thứ tự chạy các tệp SQL trên SSMS (`QuanLyRenLuyenNoiVu`)

Các tệp SQL trong thư mục `docs/` của dự án được viết cho CSDL `QuanLyRenLuyenNoiVu`. Nếu dựng mới từ đầu trên SSMS, thực hiện đúng theo thứ tự phụ thuộc sau:

1. **Tệp nền tảng bảng & dữ liệu mẫu ban đầu** *(điều kiện tiên quyết được ghi chú trong header của các tệp `docs/*.sql`; không nằm trực tiếp trong `docs/` của repo web)*:
   - `QuanLyRenLuyenNoiVu_Bai1-v2.sql` — Tạo database `QuanLyRenLuyenNoiVu`, các bảng, khóa ngoại và ràng buộc toàn vẹn.
   - `QuanLyRenLuyenNoiVu_Bai2-v3.sql` — Nạp dữ liệu mẫu ban đầu (Tiểu đoàn, các Đại đội, Lớp chuyên ngành, Phòng ở, Học viên, Cán bộ, Tài khoản, Danh mục lỗi, Lịch tuần, Lịch trực ban).
2. **[`docs/QuanLyRenLuyenNoiVu_Bai3-v2.sql`](docs/QuanLyRenLuyenNoiVu_Bai3-v2.sql)** — Cài đặt 18 Stored Procedure ghi/xử lý nghiệp vụ (gồm 02 Cursor `sp_TongHopDanhGiaTranhThuTuan`, `sp_CanhBaoViPhamTuan`) và phân quyền 05 role.
3. **Tệp Trigger/Function Bài 4** *(điều kiện tiên quyết trước bản vá khóa tuần)*:
   - `QuanLyRenLuyenNoiVu_Bai4.sql` — Cài đặt bộ Function và Trigger kiểm tra nghiệp vụ.
4. **[`docs/QuanLyRenLuyenNoiVu_Patch_Bai3_Bai4_KhoaTuanQua.sql`](docs/QuanLyRenLuyenNoiVu_Patch_Bai3_Bai4_KhoaTuanQua.sql)** — Bản vá nâng cấp 07 Stored Procedure Bài 3 và các Trigger Bài 4: tự động gán tuần hiện tại khi ghi nhận lỗi mới; khóa cứng thêm/sửa/xóa/bật/gỡ cho mọi tuần đã qua (`DaQua`) và án phạt đã hết hiệu lực (`DaHetHieuLuc`).
5. **[`docs/QuanLyRenLuyenNoiVu_WebQueries-v4.sql`](docs/QuanLyRenLuyenNoiVu_WebQueries-v4.sql)** — Lớp truy vấn đọc Web V4 gồm 20 Stored Procedure (`sp_Web_LayThongTinNgayHienTai`, 17 `sp_Web_*` và 02 Cursor nâng cấp) hỗ trợ lọc đa chọn phân tầng qua `STRING_SPLIT` và khóa trần phân quyền tại SQL.

> **Lưu ý:** Khi gọi `sp_DangNhap` hoặc `sp_Web_LayThongTinNgayHienTai` theo ngày hệ thống (`GETDATE()`), SQL Server tự động kích hoạt `sp_DongBoLichHeThong` để tự sinh tuần công tác mới (Thứ 2 → Chủ Nhật) và phân công trực ban xoay vòng nếu tuần hiện tại chưa có dữ liệu.

---

## 3. Hướng dẫn cài đặt & Chạy ở chế độ phát triển (Dev)

### Yêu cầu môi trường
- **Python 3.10+** và **ODBC Driver 17 for SQL Server** (hoặc **ODBC Driver 18 for SQL Server**).
- **Node.js 22+** và `npm`.
- Microsoft SQL Server đang chạy và đã cấp quyền Windows Authentication cho tài khoản Windows hiện tại trên CSDL `QuanLyRenLuyenNoiVu`.

### Bước 1: Cấu hình biến môi trường Backend
Sao chép [`backend/.env.example`](backend/.env.example) thành `backend/.env` và chỉnh tên server phù hợp:

```env
SQL_SERVER=.\SQLEXPRESS
SQL_DATABASE=QuanLyRenLuyenNoiVu
ODBC_DRIVER=ODBC Driver 17 for SQL Server
ODBC_FALLBACK_DRIVER=ODBC Driver 18 for SQL Server

JWT_SECRET=thay-bang-chuoi-bi-mat-dai
JWT_EXPIRE_MINUTES=720
CORS_ORIGINS=http://localhost:5173,http://127.0.0.1:5173
```

*(Nếu dùng SQL Server instance mặc định, đặt `SQL_SERVER=localhost`.)*

### Bước 2: Cài đặt thư viện
Mở terminal tại thư mục gốc dự án (`newweb/`):

```powershell
# Cài đặt thư viện Python cho Backend
pip install -r backend/requirements.txt

# Cài đặt thư viện Node.js cho Frontend
cd frontend
npm install
cd ..
```

*(Nếu chạy trên Windows PowerShell báo lỗi script policy với `npm`, dùng `npm.cmd install`.)*

### Bước 3: Chạy đồng thời Backend & Frontend (2 terminal)

- **Terminal 1 — Chạy Backend FastAPI (cổng `8000`):**
  ```powershell
  uvicorn backend.main:app --reload --host 127.0.0.1 --port 8000
  ```
- **Terminal 2 — Chạy Frontend Vite (cổng `5173`, tự proxy `/api` về `:8000`):**
  ```powershell
  cd frontend
  npm run dev
  ```

Mở trình duyệt tại `http://localhost:5173` (Swagger UI của API ở `http://127.0.0.1:8000/docs`).

---

## 4. Đóng gói & Chạy Demo bảo vệ bằng 1 lệnh duy nhất

### Bước 1: Đóng gói Frontend ra `backend/static/`
Script `build` trong `frontend/package.json` chạy `vite build --outDir ../backend/static --emptyOutDir`:

```powershell
cd frontend
npm run build
cd ..
```

### Bước 2: Chạy Demo bằng 1 lệnh duy nhất trên cổng `8000`
Khi thư mục `backend/static/` tồn tại, `backend/main.py` tự động mount để phục vụ trọn bộ giao diện React lẫn API trên cùng một cổng:

```powershell
uvicorn backend.main:app --host 127.0.0.1 --port 8000
```

*(Hoặc `cd backend` rồi chạy `uvicorn main:app --host 127.0.0.1 --port 8000`.)*

Mở trình duyệt tại:
- **Ứng dụng Web:** `http://127.0.0.1:8000`
- **Tài liệu API (Swagger):** `http://127.0.0.1:8000/docs`

---

## 5. Các luồng nghiệp vụ nổi bật & Tài khoản test nhanh

### Các điểm nhấn nghiệp vụ khi kiểm tra / bảo vệ
1. **Phân quyền 06 vai trò & Khóa trần 2 lớp (Backend + SQL):**
   - `ThuTruongTieuDoan` (05 mục cố định, không có tab Trực ban): Quản lý/Sửa/Xóa lỗi cấp Tiểu đoàn (không thêm lỗi mới), tra cứu sâu học viên 2 cấp, cấu hình lịch tuần / cấm toàn Tiểu đoàn / bật-gỡ cấm nhiều Đại đội, ban hành danh mục lỗi chuẩn (SQL tự sinh mã, ẩn mã nội bộ), quản lý tài khoản toàn đơn vị.
   - `TroLyTieuDoan` (04 mục cố định): Xem quân số 3 cấp, thống kê TĐ + đồng bộ 1x, cảnh báo 04 mức & Nhãn Xanh/Đỏ, phân công lịch trực ban cấp Tiểu đoàn (loại trừ Thủ trưởng TĐ).
   - `ChiHuyDaiDoi` (07 mục cố định): Quân số 1 chạm auto-save + gán hàng loạt + Đặt tất cả Có mặt, lịch trực ban Đại đội, 05 tab thống kê & chấm/sửa/xóa lỗi ĐĐ, cấu hình hệ số & ngưỡng ĐĐ, lệnh cấm riêng ĐĐ (khóa gỡ lệnh của TĐ), án phạt ĐĐ, tài khoản ĐĐ. Backend tự ép trần `MaDaiDoi` (ngoại trừ bảng xếp hạng Đại đội chỉ xem).
   - `LopTruong` (06 mục cố định): 04 mục học viên + Vi phạm thành viên lớp + Án phạt trong lớp (Backend khóa trần `MaDaiDoi` & `MaLCN`).
   - `HocVien` (04 mục cố định): Trang chủ cá nhân (Nhãn Xanh/Đỏ + thanh tiến độ điểm trừ), Chi tiết lỗi cá nhân (khóa chỉ xem lỗi của chính mình), Thi đua các Lớp trong ĐĐ, Lịch trực ban ĐĐ.
2. **Tab Trực ban động (`truc-ban`):** Tự động xuất hiện với ánh sáng nhấn trên thanh điều hướng & Topbar đúng ngày người dùng được phân công trực (`CapTrucBanHomNay = 'DaiDoi'` hoặc `'TieuDoan'`, trừ Thủ trưởng TĐ), gồm: *Ghi nhận & Nhật ký kíp trực*, *Thống kê lỗi*, *Cảnh báo 04 mức*.
3. **Lọc đa chọn phân tầng Cascading (`SqlMultiFilterPopover` + nút `Áp dụng`):**
   - Bấm `[Đại đội ▾]`, `[Lớp ▾]`, `[Phòng ▾]`, `[Tuần ▾]` để tìm kiếm SQL trực tiếp và tích nhiều mục; chỉ tải lại bảng khi bấm **Áp dụng**; chọn lại `Đại đội` tự xóa chọn `Lớp`/`Phòng` và thu hẹp danh sách cấp con từ SQL; các bộ lọc thuộc tính đặc thù (Trạng thái quân số, Nhóm lỗi, Cấp chấm, Mức cảnh báo, Nhãn Xanh/Đỏ, Phòng ghép...) giữ dạng chọn đơn tức thì.
4. **Chấm lỗi cá nhân 2 chế độ (`Xem theo cá nhân` | `Xem theo phòng`):** Khi chọn `Xem theo phòng`, bấm mở phòng sẽ gọi SQL `/api/students?ma_phong=...` và hỗ trợ **"Chọn cả phòng" / "Bỏ chọn phòng"**, đồng thời bảo toàn danh sách học viên đã tích chọn khi chuyển chế độ hoặc tìm kiếm.
5. **Khóa cứng tuần đã qua & án phạt hết hiệu lực:** Mọi lỗi, lịch tuần, lệnh cấm thuộc tuần đã kết thúc (`DaQua = true`) đều hiện nhãn *"Tuần đã kết thúc — chỉ xem"* và khóa nút Sửa/Xóa/Bật/Gỡ; án phạt đã hết hiệu lực (`DaHetHieuLuc = true`) bị khóa, còn án phạt bắt đầu từ tuần trước nhưng đang hiệu lực sang tuần hiện tại vẫn sửa/xóa bình thường.

### Bảng tài khoản test nhanh (khớp dữ liệu hiện tại trong `QuanLyRenLuyenNoiVu`)

*(Dữ liệu ngày hệ thống hiện tại khi kiểm tra: `2026-12-14` — **Tuần 18 (14/12 - 20/12)**.)*

| STT | Vai trò hiển thị | Tài khoản | Mật khẩu | Đơn vị / Ngữ cảnh kiểm chứng |
| :-: | :--- | :---: | :---: | :--- |
| 1 | **Thủ trưởng Tiểu đoàn** *(Thượng tá Vũ Tất Khoa)* | `CB001` | `0980000001` | Ban Chỉ huy Tiểu đoàn 1 — 05 mục cố định, **không** có tab Trực ban, toàn quyền cấm nhiều ĐĐ, danh mục lỗi, tài khoản toàn đơn vị. |
| 2 | **Trợ lý Tiểu đoàn** *(Thượng úy Lê Văn Sơn)* | `CB004` | `0980000004` | Ban Chỉ huy Tiểu đoàn 1 — 04 mục cố định (Quân số 3 cấp, Thống kê TĐ, Cảnh báo/Nhãn Xanh-Đỏ, Lịch trực TĐ). |
| 3 | **Chỉ huy Đại đội 160** *(Thiếu tá Vũ Xuân Mạnh)* | `CB012` | `0980000012` | Đại đội 160 — 07 mục cố định (Quân số 1 chạm, 05 tab Thống kê & Lỗi ĐĐ, Tham số, Cấm ĐĐ, Án phạt, Tài khoản ĐĐ). |
| 4 | **Lớp trưởng BDATTT** *(Thượng sĩ Hồ Quang Vinh)* | `202400001` | `0910000001` | Đại đội 160 • Bảo đảm An toàn thông tin — 06 mục (4 mục HV + Vi phạm thành viên lớp + Án phạt lớp bị khóa trần lớp). |
| 5 | **Học viên bình thường** *(Trung sĩ Trần Phú Quý)* | `202400002` | `0910000002` | Đại đội 160 • Bảo đảm An toàn thông tin — 04 mục cố định (Trang chủ cá nhân, Chi tiết lỗi cá nhân, Thi đua lớp, Lịch trực ĐĐ). |
| 6 | **Ca trực ban trong ngày** *(xoay vòng theo `GETDATE()`)* | `202400035` *(HV trực ĐĐ 160 ngày `14/12`)* / `CB011` *(CB trực TĐ ngày `14/12`)* | `0910000035` / `0980000011` | Tự động bật thêm tab **Trực ban** đúng ngày phân công. Nếu test vào ngày khác, xem cột người trực nhãn **Hôm nay** ở mục *Lịch trực ban* (mật khẩu mặc định: `09100000xx` cho HV `2024000xx`, `09800000xx` cho CB `CB0xx`). |
