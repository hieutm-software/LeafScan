<div align="center">
  <img src="assets/icon/leafscan_icon.png" alt="LeafScan Logo" width="88" height="88" />
  <h1>LeafScan</h1>
  <p><strong>100% Offline Android Document Scanner built with Flutter and OpenCV</strong></p>
  <p>
    <code>Version 1.0.1+2</code> · <code>Android minSdk 24+</code> · <code>MIT License</code>
  </p>
</div>

---

## Features

- **Offline Edge Detection & Perspective Dewarp** — Multi-pass OpenCV (`opencv_dart`) corner detection (Canny edge passes with Otsu threshold fallback) and `INTER_CUBIC` perspective correction executed inside Dart `Isolate.run`, with manual 4-corner adjustment and 90° rotation.
- **5 Non-Destructive Filters** — `Original`, `Magic Color`, `Document`, `Grayscale`, and `Black & White`. Raw captures are preserved so pages can be re-cropped, rotated, or re-filtered anytime.
- **Single, Batch & Gallery Capture** — Android CameraX single and multi-page batch capture with Off/Auto/Torch flash modes, user-initiated multi-image gallery import via the system photo picker, drag-and-drop page reordering, and zoomable preview.
- **Local Document Library & PDF Export** — Offline SQLite (WAL mode) library with folders and search, plus background-isolate multi-page PDF generation (`A4` or `Fit to image` mode) with system print/save, share sheet, and external PDF viewer intents.
- **UI Language** — The current in-app UI, filter labels, and dialogs are in Vietnamese.

## Privacy & Permissions

LeafScan is built to operate offline with minimal Android permissions:

- **Camera Only (Release)** — Declares `android.permission.CAMERA` only in release builds (`android:required="false"` hardware feature).
- **Explicitly Stripped Permissions** — `INTERNET`, `ACCESS_NETWORK_STATE` (in `release`), `RECORD_AUDIO`, `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, and `READ_MEDIA_AUDIO` are explicitly removed with `tools:node="remove"`.
- **Zero Cloud or Network Transmission** — Sets `android:usesCleartextTraffic="false"`, `android:allowBackup="false"`, and `android:fullBackupContent="false"`, and excludes `root`, `file`, `database`, `sharedpref`, and `external` domains from both `<cloud-backup>` and `<device-transfer>` in `data_extraction_rules.xml`.
- **User-Initiated System Handoffs** — Gallery import (`image_picker`) and PDF share/open/print rely strictly on user-initiated Android system pickers and intents, while scanning, image processing, local database storage, and PDF generation run 100% offline.

## Tech Stack & Project Structure

- **Core Stack**: Flutter (Dart SDK constraint `^3.14.0`, verified with Flutter `3.50.1`), `provider`, `opencv_dart` (`imgproc`, `imgcodecs`), `camera` / `camera_android_camerax`, `image_picker`, `sqflite`, `pdf` / `printing` / `share_plus` / `open_filex`, and `permission_handler`.

```text
lib/
├── main.dart         # App entry point, MultiProvider DI, Material 3 setup
├── models/           # Document, folder, page, corner, and filter models
├── providers/        # LibraryProvider and ScanSessionProvider state management
├── scanner/          # OpenCV corner detection, geometry ordering, warp/filters, isolates
├── screens/          # Home, Camera, Crop, Filter, and DocumentDetail screens
├── services/         # SQLite WAL database, local file storage, and PDF export
├── theme/            # Material 3 light and dark scanner themes
└── widgets/          # Interactive 4-corner crop overlay
```

## Requirements & Build

### Prerequisites

- **Android**: `minSdk 24` (Android 7.0+), `targetSdk 36`
- **Java**: JDK 17
- **Flutter / Dart**: Flutter SDK supporting Dart `^3.14.0` (verified with Flutter `3.50.1`)

### Build Commands

```bash
flutter pub get
flutter analyze
flutter build apk --release --split-per-abi
```

### Release Output & Signing Notes

- Release builds enable R8 code and resource shrinking (`isMinifyEnabled = true`, `isShrinkResources = true`).
- `--split-per-abi` generates per-ABI APKs (`app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk`) under `build/app/outputs/flutter-apk/`.
- If `android/key.properties` is present, Gradle signs release builds with the configured keystore; otherwise, it falls back to the debug signing config for local/fork builds (note that debug-signed builds cannot overwrite an existing release-signed installation).

## License

Licensed under the **[MIT License](./LICENSE)** — Copyright (c) 2026 **hieutm-software (LeafScan)**.
