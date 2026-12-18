<div align="center">
  <img src="assets/icon/leafscan_icon.png" alt="LeafScan Logo" width="88" height="88" />
  <h1>LeafScan</h1>
  <p><strong>100% Offline Android Document Scanner</strong></p>

  <p>
    <a href="https://github.com/hieutm-software/LeafScan/releases/latest">
      <img src="https://img.shields.io/badge/Android-Download_APK-00C896?style=for-the-badge&logo=android&logoColor=white" alt="Download Android APK" />
    </a>
  </p>
  <sub>Click the button above to download the latest APK directly from GitHub Releases.</sub>
</div>

---

## Features

- **Offline Auto-Crop & Dewarp** — Multi-pass OpenCV corner detection and perspective correction with zero Google Play Services dependency.
- **5 Non-Destructive Filters** — `Original`, `Magic Color`, `Document`, `Grayscale`, and `Black & White`; re-crop or rotate anytime.
- **Single, Batch & Gallery Scan** — Multi-page capture, gallery import, drag-and-drop reordering, and zoom preview.
- **Local Library & PDF Export** — Offline SQLite folders/search and multi-page PDF export (`A4` / `Fit to image`).
- **Strict Offline Privacy** — No `INTERNET`, `RECORD_AUDIO`, or storage permissions; Cloud Backup & D2D transfer disabled.

## Build

```bash
flutter pub get
flutter build apk --release --split-per-abi
```

## License

Licensed under the **[MIT License](./LICENSE)** — Copyright © 2026 **hieutm-software**.
You may fork, clone, modify, and redistribute this project provided you keep the original copyright notice and `LICENSE` file.
