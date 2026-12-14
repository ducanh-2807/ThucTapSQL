# Chạy demo & Tài khoản test

## 1. Hướng dẫn chạy nhanh

1. Kiểm tra file `backend/.env` (sao chép từ `backend/.env.example`, điền `SQL_SERVER` đang dùng, ví dụ `.\SQLEXPRESS`).
2. Cài thư viện Backend nếu máy chưa có: `pip install -r backend/requirements.txt`
3. Tại thư mục gốc dự án, chạy lệnh:
   ```powershell
   uvicorn backend.main:app --host 0.0.0.0 --port 8000
   ```
4. Mở trình duyệt truy cập `http://127.0.0.1:8000`.

## 2. Danh sách tài khoản test

Có thể mở nhiều tab trình duyệt cùng lúc để đăng nhập song song nhiều tài khoản khác nhau khi kiểm thử.

| Vai trò | Tên đăng nhập | Mật khẩu | Đơn vị / Ghi chú |
| :--- | :--- | :--- | :--- |
| Thủ trưởng Tiểu đoàn | `CB001` | `0980000001` | Ban Chỉ huy Tiểu đoàn 1 (Vũ Tất Khoa) |
| Trợ lý Tiểu đoàn | `CB004` | `0980000004` | Ban Chỉ huy Tiểu đoàn 1 (Lê Văn Sơn) |
| Trực ban Tiểu đoàn | `CB011` | `0980000011` | Đại đội 159 (Nguyễn Hoàng Hiệp — trực ngày 14/12; ngày khác xem Lịch trực ban, mật khẩu `09800000xx`) |
| Chỉ huy Đại đội | `CB012` | `0980000012` | Đại đội 160 (Vũ Xuân Mạnh) |
| Lớp trưởng | `202400001` | `0910000001` | Đại đội 160, Lớp Bảo đảm An toàn thông tin (Hồ Quang Vinh) |
| Trực ban Đại đội | `202400035` | `0910000035` | Đại đội 160, Lớp Công nghệ thông tin 2 (Phạm Huyền Trang — trực ngày 14/12; ngày khác xem Lịch trực ban, mật khẩu `09100000xx`) |
| Học viên bình thường | `202400002` | `0910000002` | Đại đội 160, Lớp Bảo đảm An toàn thông tin (Trần Phú Quý) |
