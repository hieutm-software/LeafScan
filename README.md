# LeafScan

Ứng dụng quét tài liệu Android **100% offline**, mã nguồn mở, xây dựng bằng **Flutter** và **OpenCV (`opencv_dart`)**. Không quảng cáo, không watermark, không thu thập dữ liệu, không phụ thuộc Google Play Services.

---

## Tính năng chính

- **Quét & nắn phẳng tài liệu hoàn toàn offline (OpenCV 4.13 / `dart:ffi`):**
  - Tự động nhận diện 4 góc đa tầng (**Canny + CLAHE + Otsu**, kiểm tra đa giác lồi).
  - Kéo chỉnh tay 4 góc trực quan, chọn **Toàn ảnh**, **Tự động bắt lại**, **Xoay 90°** (tự động đồng bộ tọa độ góc cắt).
  - Nắn phẳng dưới mức pixel (`getPerspectiveTransform2f` + `INTER_CUBIC` + `BORDER_REPLICATE`), chạy trên background `Isolate` giữ UI mượt.
- **5 chế độ lọc tài liệu & chỉnh sửa không phá hủy:**
  - `Gốc` · `Tài liệu màu` (nền trắng phẳng, giữ màu mực & dấu đỏ) · `Văn bản` (phẳng sắc nét kiểu PDF) · `Xám` · `Trắng đen` (nhị phân adaptive).
  - Luôn giữ ảnh gốc để cắt lại, xoay hoặc đổi bộ lọc bất cứ lúc nào mà không suy giảm chất lượng.
- **Chụp đơn / Hàng loạt (Batch) & Nhập thư viện:**
  - Hỗ trợ chụp nhiều trang liên tiếp, bật/tắt Flash (`Tắt / Tự động / Đèn pin`), nhập nhiều ảnh từ thư viện, kéo-thả sắp xếp lại thứ tự trang và chạm phóng to `1x–4x`.
- **Quản lý thư viện cục bộ (SQLite WAL):**
  - Tạo / đổi tên / xóa thư mục (xóa thư mục vẫn giữ nguyên tài liệu), di chuyển tài liệu giữa các thư mục, đổi tên và tìm kiếm tức thì.
- **Xuất & chia sẻ PDF:**
  - Tạo file PDF nhiều trang trực tiếp trên background `Isolate` với 2 chế độ **Khổ A4 chuẩn** hoặc **Vừa khít ảnh**.
  - Hỗ trợ **Chia sẻ PDF**, **Xem / Lưu PDF** tích hợp và **Mở bằng ứng dụng PDF khác**.

---

## Bảo mật & Quyền riêng tư

- **Khóa mạng tuyệt đối ở bản Release:** `INTERNET` và `ACCESS_NETWORK_STATE` bị loại bỏ bằng `tools:node="remove"` trong `android/app/src/release/AndroidManifest.xml`.
- **Nguyên tắc quyền tối thiểu:** Chỉ giữ duy nhất quyền `CAMERA`; gỡ toàn bộ `RECORD_AUDIO`, `READ/WRITE_EXTERNAL_STORAGE`, `READ_MEDIA_*` từ plugin.
- **Chặn sao lưu ngầm lên Cloud / D2D:** Cấu hình `allowBackup="false"`, `fullBackupContent="false"`, `usesCleartextTraffic="false"` và `data_extraction_rules.xml` chặn cả `cloud-backup` lẫn `device-transfer` (Android 12+).
- **Lưu trữ an toàn cục bộ:** SQLite bật `WAL` + `foreign_keys = ON` và ghi tài liệu nguyên tử theo transaction.

---

## Công nghệ sử dụng

- **Framework:** Flutter `3.50+` / Dart `3.14+` (`material_ui`, `provider`)
- **Xử lý ảnh:** `opencv_dart` (`dartcv4`, chỉ đóng gói module `core`, `imgproc`, `imgcodecs`)
- **Camera & Thư viện:** `camera`, `camera_android_camerax`, `image_picker`, `permission_handler`
- **Lưu trữ & PDF:** `sqflite`, `path_provider`, `pdf`, `printing`, `share_plus`, `open_filex`

---

## Cài đặt & Build từ mã nguồn

### Yêu cầu
- Flutter SDK `>= 3.50.0` (Dart `>= 3.14.0`)
- Android SDK (`minSdk 24`, `compileSdk 36`, JDK 17)

### Lệnh cơ bản
```bash
git clone https://github.com/hieutm-software/LeafScan.git
cd LeafScan
flutter pub get
flutter analyze
```

### Build bản Release APK (tách ABI, đã bật R8)
```bash
flutter build apk --release --split-per-abi
```
File APK đầu ra nằm tại `build/app/outputs/flutter-apk/` (`app-arm64-v8a-release.apk` dành cho đa số thiết bị Android hiện đại).

> **Ký Release riêng (tùy chọn):** Tạo file `android/key.properties` trỏ tới keystore `.jks` của bạn (cả hai đều đã được bỏ qua trong `android/.gitignore`). Nếu không có `key.properties`, Gradle sẽ tự dùng debug key để bạn dễ build thử.

---

## Giấy phép & Bản quyền (License)

Dự án được phát hành theo giấy phép **MIT License** — xem chi tiết tại file [LICENSE](LICENSE).

Bạn được toàn quyền **clone, fork, chỉnh sửa, phân phối và sử dụng** cho mục đích cá nhân hoặc thương mại, **với điều kiện giữ nguyên thông báo bản quyền (`Copyright (c) 2026 hieutm-software`) và tệp `LICENSE`** trong mã nguồn/sản phẩm phái sinh.
