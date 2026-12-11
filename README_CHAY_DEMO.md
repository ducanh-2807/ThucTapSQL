# HƯỚNG DẪN CHẠY DEMO HỆ THỐNG QUẢN LÝ RÈN LUYỆN KỶ LUẬT & NỘI VỤ HỌC VIÊN

Hệ thống gồm **Backend FastAPI** (100% `EXEC dbo.sp_...`, **0 dòng SQL viết tay**, xác thực **JWT Bearer độc lập theo từng tab**, kết nối SQL Server qua **Windows Authentication**) và **Frontend React + Vite** (Light Liquid Glass + GSAP, 100% lọc & tìm kiếm tại SQL Server, đã build sẵn vào `backend/static/` để phục vụ cùng cổng `8000`).

---

## 1. Điều kiện tiên quyết

1. Đã chạy đầy đủ các tệp SQL theo đúng thứ tự trong SQL Server (CSDL `QuanLyRenLuyenNoiVu`):
   - `QuanLyRenLuyenNoiVu_Bai1-v2.sql`
   - `QuanLyRenLuyenNoiVu_Bai2-v3.sql`
   - `QuanLyRenLuyenNoiVu_Bai3-v2.sql`
   - `QuanLyRenLuyenNoiVu_Bai4.sql`
   - `docs/QuanLyRenLuyenNoiVu_Patch_Bai3_Bai4_KhoaTuanQua.sql` _(bản vá khóa tuần đã qua & án phạt hết hạn)_
   - `docs/QuanLyRenLuyenNoiVu_WebQueries-v3.sql` _(20 Stored Procedure đọc & lọc 100% tại SQL Server)_
2. Máy đã cài **ODBC Driver 17 for SQL Server** (hoặc **ODBC Driver 18 for SQL Server**) và Python đã cài các gói trong `backend/requirements.txt`.
3. Tạo file `backend/.env` từ [backend/.env.example](backend/.env.example) (nếu dùng SQL Server Express thì đặt `SQL_SERVER=.\SQLEXPRESS`).

---

## 2. Chạy Demo chỉ với 01 lệnh duy nhất

Mở terminal tại thư mục gốc dự án hoặc thư mục `backend/` và chạy:

```powershell
cd backend
uvicorn main:app --host 127.0.0.1 --port 8000
```

Sau khi server khởi động, mở trình duyệt tại:

- **Giao diện Web:** `http://127.0.0.1:8000`
- **Tài liệu API (Swagger):** `http://127.0.0.1:8000/docs`

_(Nếu chỉnh sửa giao diện trong `frontend/`, chạy lại `npm run build` hoặc `npm.cmd run build` bên trong `frontend/` — script đã cấu hình `vite build --outDir ../backend/static --emptyOutDir` để xuất thẳng ra `backend/static/`.)_

---

## 3. Các điểm kiểm chứng chính trên phiên bản v3

1. **Đăng nhập đa tab song song (`sessionStorage` + `Authorization: Bearer`):**
   - Có thể mở cùng lúc nhiều tab trình duyệt tại `http://127.0.0.1:8000` và đăng nhập nhiều vai trò khác nhau (ví dụ Tab 1: `CB012`, Tab 2: `CB004`, Tab 3: `202400040`) mà **không bị ghi đè hay mất quyền lẫn nhau**.
   - F5 tải lại từng tab vẫn giữ đúng tài khoản của tab đó; mở tab mới sẽ hiển thị màn hình đăng nhập độc lập.
2. **Ngày hệ thống tự động từ SQL Server (`GETDATE()`):**
   - Màn hình đăng nhập không còn ô chọn ngày làm việc; Topbar luôn hiển thị ngày thực tế và tuần công tác hiện tại lấy từ `/api/system/today` (ví dụ `Thứ Sáu, 11/12/2026 • Tuần 6 (07/12 - 13/12)`).
3. **Bộ lọc Tuần tại từng màn hình & 100% lọc trong SQL Server:**
   - Mọi ô tìm kiếm (debounce ~280ms) và mọi dropdown/tab lọc đều bắn request API kèm tham số về SQL Server (kiểm chứng trên DevTools → tab **Network**, hỗ trợ `ds_ma_tuan=5,6` khi tích chọn nhiều tuần ở **Chi tiết lỗi**, **Án phạt**, **Lịch sử lệnh cấm Đại đội**).
4. **Khóa cứng tuần đã qua & án phạt hết hiệu lực:**
   - Khi chọn tuần đã kết thúc (`DaQua = true` / `TuanDaQua = true`) ở **Cấu hình lịch tuần**, **Cấm Đại đội**, hoặc xem các lỗi thuộc tuần cũ: giao diện hiển thị nhãn *"Tuần đã kết thúc — chỉ xem"* và khóa toàn bộ nút Thêm/Sửa/Xóa/Bật/Gỡ.
   - Trên bảng **Án phạt cấm**: khóa Sửa/Xóa với án phạt `DaHetHieuLuc = true`, còn án phạt bắt đầu từ tuần trước nhưng vẫn đang hiệu lực sang tuần hiện tại (`CoTheSua = true`) vẫn mở Sửa/Xóa bình thường; form thêm mới chỉ cho chọn từ tuần hiện tại trở đi.
5. **Chấm lỗi cá nhân 2 chế độ (`Xem theo cá nhân` | `Xem theo phòng`):**
   - Trong màn hình chấm lỗi của **Trực ban** và **Chỉ huy Đại đội**, có thể chuyển đổi qua lại giữa **Xem theo cá nhân** và **Xem theo phòng** (bấm mở phòng gọi SQL `/api/students?ma_phong=...`, hỗ trợ **"Chọn cả phòng" / "Bỏ chọn phòng"**) mà vẫn giữ nguyên toàn bộ học viên đã tích chọn trước đó.

---

## 4. Bảng 06 tài khoản Demo mẫu (theo ngày hệ thống thực tế)

Mật khẩu mặc định được nạp sẵn theo tài khoản mẫu trong CSDL:

| STT | Vai trò / Ngữ cảnh                                   | Tên đăng nhập |   Mật khẩu   | Điểm kiểm chứng nổi bật                                                                                                                                                                     |
| :-: | :--------------------------------------------------- | :-----------: | :----------: | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
|  1  | **Học viên bình thường** _(Trần Minh Đức)_           |  `202400002`  | `0910000002` | Trang chủ cá nhân (chọn 1 tuần mặc định tuần hiện tại, Nhãn Xanh/Đỏ, thanh tiến độ), chi tiết lỗi (lọc 1 hoặc nhiều tuần), thi đua lớp & lịch trực ĐĐ (chỉ xem).                          |
|  2  | **Lớp trưởng BDATTT** _(Hồ Quang Vinh)_              |  `202400001`  | `0910000001` | Thêm 2 mục: Vi phạm thành viên lớp (chọn tuần, bấm tên mở chi tiết) & Án phạt lớp (1 HV gắn lỗi gốc tùy chọn, >= 2 HV phạt đồng loạt; sửa/xóa án phạt còn hiệu lực, khóa án phạt hết hạn). |
|  3  | **Học viên Trực ban Đại đội 160** _(Nguyễn Bảo Long)_ |  `202400040`  | `0910000040` | Khi có ca trực ngày hôm nay (ví dụ `2026-12-11`), tự động bật tab **Trực ban**: chấm lỗi cá nhân (`Xem theo cá nhân` / `Xem theo phòng`), chấm phòng `RoomPreviewCard`, nhật ký hôm nay. |
|  4  | **Chỉ huy Đại đội 160** _(Thiếu tá Vũ Xuân Mạnh)_    |    `CB004`    | `0980000004` | Đủ 07 mục cố định (Quân số 1 chạm auto-save + hàng loạt, lịch trực ĐĐ, 05 tab thống kê/lỗi ĐĐ, tham số ĐĐ, cấm riêng ĐĐ khóa tuần cũ & chặn gỡ lệnh TĐ, án phạt, tài khoản ĐĐ).          |
|  5  | **Trợ lý Tiểu đoàn** _(Đại úy Lê Văn Sơn)_           |    `CB015`    | `0980000015` | Đủ 04 mục cố định (Quân số 3 cấp, thống kê TĐ, cảnh báo/Nhãn Xanh-Đỏ, lịch trực TĐ loại bỏ Thủ trưởng TĐ); khi có ca trực ngày hôm nay (ví dụ `2026-12-11`) tự động bật tab **Trực ban**. |
|  6  | **Thủ trưởng Tiểu đoàn** _(Thượng tá Vũ Tất Khoa)_   |    `CB012`    | `0980000012` | Đủ 05 mục cố định, **không có** tab Trực ban; Sửa/Xóa lỗi cấp TĐ (khóa tuần đã qua, không thêm lỗi mới), tra cứu sâu 2 cấp, lịch tuần/cấm toàn TĐ/cấm nhiều ĐĐ, danh mục lỗi, tài khoản.   |
