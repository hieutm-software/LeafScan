<div align="center">
  <img src="assets/icon/leafscan_icon.png" alt="LeafScan Logo" width="88" height="88" />
  <h1>LeafScan</h1>
  <p><strong>100% Offline Android Document Scanner Powered by Flutter &amp; OpenCV</strong></p>
  <p><strong>English</strong> · <a href="./README.vi.md">Tiếng Việt</a></p>

  <p>
    <a href="https://github.com/hieutm-software/LeafScan/releases/latest">
      <img src="https://img.shields.io/badge/Android-Download_APK-00C896?style=for-the-badge&logo=android&logoColor=white" alt="Download Android APK" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-3.50+-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Engine-OpenCV_Offline-0B1F33?style=for-the-badge&logoColor=white" alt="OpenCV Offline" />
    <a href="./LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge" alt="MIT License" />
    </a>
  </p>
  <sub>Click the button above to download the latest Android APK directly from GitHub Releases.</sub>
</div>

---

## Key Features

- **Offline Auto-Crop & Perspective Warp** — Multi-pass OpenCV corner detection (`Canny + CLAHE + Otsu`) and sub-pixel dewarping running on background isolates with zero Google Play Services dependency.
- **5 Non-Destructive Document Filters** — `Original`, `Magic Color` (flat white paper while preserving colored ink & red stamps), `Document` (crisp PDF-like text), `Grayscale`, and `Black & White`; re-crop, rotate 90°, or switch filters anytime.
- **Single, Batch & Gallery Scanning** — Capture multi-page documents in one session, import multiple images from gallery, drag-and-drop page reordering, and tap-to-zoom (`1x–4x`).
- **Local Folder & Library Manager** — Offline SQLite (`WAL` mode) folders, rename, move across folders, and instant search.
- **Fast PDF Export & Strict Privacy** — Background-isolate multi-page PDF (`A4` or `Fit to image`) with Share / Preview / Open. Release APK strips `INTERNET`, `RECORD_AUDIO`, and storage permissions, and disables Cloud Backup & Device-to-Device transfer.

## Tech Stack

`Flutter (Dart)` · `OpenCV (opencv_dart / dartcv4)` · `SQLite (sqflite)` · `CameraX` · `pdf / printing` · `Provider` · `Material 3`

## Build

```bash
flutter pub get
flutter analyze
flutter build apk --release --split-per-abi
```

<sub>Release APK output: `build/app/outputs/flutter-apk/leafscan-v1.0.1.apk` (`arm64-v8a`, R8 enabled).</sub>

## License & Attribution

Licensed under the **[MIT License](./LICENSE)** — Copyright © 2026 **hieutm-software**.

You are free to **fork, clone, modify, and redistribute** this project for personal or commercial use, provided that you **keep the original copyright notice and `LICENSE` file**.
