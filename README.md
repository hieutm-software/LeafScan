# LeafScan

Personal, 100% offline Android document scanner built with Flutter and OpenCV (`opencv_dart`), with zero Google Play Services dependency, no ads, and no telemetry.

## Features
- **Offline Document Detection & Dewarping:** Multi-pass corner detection (Canny + CLAHE + Otsu) and sub-pixel perspective correction via OpenCV (`dart:ffi`) running on background isolates.
- **Non-destructive Editing:** Keeps original captures alongside processed scans so you can re-crop, rotate 90°, or switch between 5 filters (`Original`, `Magic Color`, `Document`, `Grayscale`, `B&W`) anytime.
- **Multi-page & Batch Capture:** Camera capture (single/batch) and multi-image gallery import with drag-and-drop page reordering and full-screen zoom viewer.
- **Local Library Management:** SQLite (`leafscan.db`, WAL mode) folders, rename, move across folders, and instant search.
- **PDF Export:** Multi-page PDF generation on background isolate (`A4` or `Fit to image`) with share/preview/open support.
- **Strict Offline Privacy:** Release APK strips `INTERNET`, `ACCESS_NETWORK_STATE`, `RECORD_AUDIO`, and storage permissions; disables Android Cloud Backup & Device-to-Device transfer.

## Development
```bash
flutter pub get
flutter analyze
flutter build apk --release --split-per-abi
```
