# LeafScan

Personal, 100% offline Android document scanner built with Flutter and OpenCV (`opencv_dart`), with zero Google Play Services dependency, no ads, and no telemetry.

## Features
- **Offline Document Detection & Dewarping:** Automatic 4-corner contour detection and perspective correction via OpenCV (`dart:ffi`) running on background isolates.
- **Non-destructive Editing:** Keeps original captures alongside processed scans so you can re-crop, rotate, or switch filters (`Original`, `Magic Color`, `Grayscale`, `B&W`) anytime.
- **Multi-page & Batch Capture:** Camera capture (single/batch) and multi-image gallery import with drag-and-drop page reordering.
- **Local Library Management:** SQLite (`sqflite`) folders, rename, move across folders, and instant search.
- **PDF Export:** Multi-page PDF generation (`A4` or `Fit to image`) with share/open/print support.

## Development
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```
