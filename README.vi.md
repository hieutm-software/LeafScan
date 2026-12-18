<div align="center">
  <img src="assets/icon/leafscan_icon.png" alt="LeafScan Logo" width="88" height="88" />
  <h1>LeafScan</h1>
  <p><strong>Ứng dụng Quét Tài liệu Android 100% Offline với Flutter &amp; OpenCV</strong></p>
  <p><a href="./README.md">English</a> · <strong>Tiếng Việt</strong></p>

  <p>
    <a href="https://github.com/hieutm-software/LeafScan/releases/latest">
      <img src="https://img.shields.io/badge/Android-Download_APK-00C896?style=for-the-badge&logo=android&logoColor=white" alt="Tải Android APK" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-3.50+-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Engine-OpenCV_Offline-0B1F33?style=for-the-badge&logoColor=white" alt="OpenCV Offline" />
    <a href="./LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge" alt="MIT License" />
    </a>
  </p>
  <sub>Nhấn nút phía trên để tải trực tiếp file cài đặt Android APK mới nhất từ GitHub Releases.</sub>
</div>

---

## Tính năng chính

- **Tự động cắt viền & nắn phẳng Offline** — Nhận diện 4 góc đa tầng bằng OpenCV (`Canny + CLAHE + Otsu`) và nắn phẳng dưới mức pixel chạy trên background `Isolate`, không phụ thuộc Google Play Services.
- **5 chế độ lọc & chỉnh sửa không phá hủy** — `Gốc`, `Tài liệu màu` (nền trắng phẳng, giữ màu mực & dấu đỏ), `Văn bản` (sắc nét kiểu PDF), `Xám`, và `Trắng đen`; luôn giữ ảnh gốc để cắt lại, xoay 90° hoặc đổi bộ lọc bất cứ lúc nào.
- **Chụp đơn, hàng loạt (Batch) & nhập thư viện** — Quét nhiều trang liên tiếp, nhập nhiều ảnh cùng lúc, kéo-thả sắp xếp thứ tự trang và chạm phóng to `1x–4x`.
- **Quản lý thư mục cục bộ** — SQLite (`WAL`) hỗ trợ tạo/đổi tên/xóa thư mục (giữ nguyên tài liệu bên trong), di chuyển tài liệu và tìm kiếm tức thì.
- **Xuất PDF & Bảo mật tuyệt đối** — Tạo PDF nhiều trang trên background `Isolate` (`Khổ A4` / `Vừa khít ảnh`), hỗ trợ Chia sẻ / Xem / Mở PDF. Bản Release khóa cứng `INTERNET`, `RECORD_AUDIO`, quyền bộ nhớ và chặn Cloud Backup / chuyển dữ liệu D2D.

## Công nghệ

`Flutter (Dart)` · `OpenCV (opencv_dart / dartcv4)` · `SQLite (sqflite)` · `CameraX` · `pdf / printing` · `Provider` · `Material 3`

## Build từ mã nguồn

```bash
flutter pub get
flutter analyze
flutter build apk --release --split-per-abi
```

<sub>File Release APK: `build/app/outputs/flutter-apk/leafscan-v1.0.1.apk` (`arm64-v8a`, đã bật R8).</sub>

## Giấy phép & Bản quyền

Phát hành theo **[MIT License](./LICENSE)** — Copyright © 2026 **hieutm-software**.

Bạn được toàn quyền **fork, clone, chỉnh sửa và phân phối** cho mục đích cá nhân hoặc thương mại, miễn là **giữ nguyên thông báo bản quyền và tệp `LICENSE`**.
