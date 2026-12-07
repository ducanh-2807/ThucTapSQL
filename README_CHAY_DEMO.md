# HƯỚNG DẪN CHẠY DEMO HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT & NỘI VỤ HỌC VIÊN

Hệ thống được đóng gói gọn nhẹ gồm **Backend FastAPI** (100% `EXEC dbo.sp_...`, **0 dòng SQL viết tay**, kết nối SQL Server qua **Windows Authentication**) và **Frontend React + Vite** (đã build sẵn vào `backend/static/` để phục vụ trên cùng một cổng `8000`).

---

## 1. Điều kiện tiên quyết

1. Đã cài đặt và chạy các tệp SQL theo đúng thứ tự trong SQL Server (`QuanLyRenLuyenNoiVu`):
   - `QuanLyRenLuyenNoiVu_Bai1-v2.sql`
   - `QuanLyRenLuyenNoiVu_Bai2-v3.sql`
   - `QuanLyRenLuyenNoiVu_Bai3-v2.sql`
   - `QuanLyRenLuyenNoiVu_Bai4.sql`
   - `QuanLyRenLuyenNoiVu_WebQueries.sql`
2. Máy đã cài **ODBC Driver 17 for SQL Server** (hoặc **ODBC Driver 18 for SQL Server**) và Python đã cài các gói trong `backend/requirements.txt`.
3. Tạo file `backend/.env` từ `backend/.env.example` (chỉ cần chỉnh `SQL_SERVER` nếu dùng SQL Server Express, ví dụ `SQL_SERVER=.\SQLEXPRESS`).

---

## 2. Chạy Demo chỉ với 01 lệnh duy nhất

Mở terminal tại thư mục `backend/` và chạy:

```powershell
cd backend
uvicorn main:app --host 127.0.0.1 --port 8000
```

Sau khi server khởi động, mở trình duyệt tại:

- **Giao diện Web:** `http://127.0.0.1:8000`
- **Tài liệu API (Swagger):** `http://127.0.0.1:8000/docs`

*(Nếu có chỉnh sửa code React trong `frontend/`, chỉ cần chạy lại `npm run build` bên trong `frontend/` — script đã cấu hình sẵn `vite build --outDir ../backend/static --emptyOutDir` để cập nhật thẳng vào `backend/static/`.)*

---

## 3. Bảng 06 tài khoản Demo (chọn Ngày làm việc `2026-11-25`, Tuần 4)

Tại màn hình Đăng nhập, bấm nút chọn nhanh **`2026-11-25 (Mẫu)`** ở ô **Ngày làm việc** để khớp trọn dữ liệu mẫu tháng 11/2026:

| STT | Vai trò / Ngữ cảnh ngày `2026-11-25` | Tên đăng nhập | Mật khẩu | Điểm kiểm chứng nổi bật |
| :-: | :--- | :---: | :---: | :--- |
| 1 | **Học viên bình thường** | `202400002` | `0910000002` | Trang chủ cá nhân (Nhãn Xanh/Đỏ, thanh tiến độ ngưỡng), chi tiết lỗi tuần, thi đua lớp & lịch trực ĐĐ (chỉ xem). |
| 2 | **Lớp trưởng BDATTT** | `202400001` | `0910000001` | Thêm 2 mục: Vi phạm thành viên lớp (bấm tên mở chi tiết) & Án phạt lớp (1 HV gắn lỗi gốc tùy chọn, >= 2 HV phạt đồng loạt; khóa Sửa/Xóa với án phạt của Chỉ huy ĐĐ). |
| 3 | **Học viên đang Trực ban Đại đội** *(ngày 25/11)* | `202400040` | `0910000040` | Tự động bật thêm tab nổi bật **Trực ban** (chấm nhiều HV × nhiều lỗi, chấm phòng `RoomPreviewCard` với GSAP `Flip`, sửa/xóa trong kíp trực hôm nay). |
| 4 | **Chỉ huy Đại đội 160** | `CB004` | `0980000004` | Đủ 07 mục cố định (Quân số 1 chạm auto-save + hàng loạt, lịch trực ĐĐ, 05 tab thống kê/lỗi ĐĐ, tham số ĐĐ, cấm riêng ĐĐ bị chặn gỡ lệnh của Thủ trưởng TĐ, án phạt, tài khoản). |
| 5 | **Trợ lý Tiểu đoàn** *(kiêm Trực ban TĐ ngày 25/11)* | `CB015` | `0980000015` | Đủ 04 mục cố định (Quân số 3 cấp, thống kê TĐ, cảnh báo/Nhãn Xanh-Đỏ, lịch trực TĐ loại bỏ Thủ trưởng TĐ) + tự động bật tab **Trực ban** cấp Tiểu đoàn. |
| 6 | **Thủ trưởng Tiểu đoàn** | `CB012` | `0980000012` | Đủ 05 mục cố định, **không có** tab Trực ban; Sửa/Xóa lỗi cấp TĐ (không thêm lỗi mới), tra cứu sâu 2 cấp, tạo tuần/cấm toàn TĐ/cấm nhiều ĐĐ hàng loạt, ban hành danh mục lỗi 4 ô, quản lý tài khoản (khóa tự khóa mình). |
