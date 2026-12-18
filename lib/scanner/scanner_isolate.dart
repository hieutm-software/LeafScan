import 'dart:isolate';

import '../models/scan_models.dart';
import 'opencv_processor.dart';

class ScannerIsolate {
  const ScannerIsolate._();

  static Future<QuadCorners> detectCorners(
    String rawPath, {
    int rotationDeg = 0,
  }) {
    return Isolate.run(
      () => OpenCvProcessor.detectDocumentCorners(
        rawPath,
        rotationDeg: rotationDeg,
      ),
    );
  }

  static Future<String> processPage({
    required String rawPath,
    required String outputPath,
    required QuadCorners corners,
    required FilterType filter,
    int rotationDeg = 0,
    int jpegQuality = 90,
    int maxOutputSide = 2400,
  }) {
    final cornersJson = corners.toJsonString();
    final filterName = filter.name;

    return Isolate.run(() {
      return OpenCvProcessor.warpAndEnhance(
        rawPath: rawPath,
        outputPath: outputPath,
        corners: QuadCorners.fromJsonString(cornersJson),
        filter: FilterType.fromName(filterName),
        rotationDeg: rotationDeg,
        jpegQuality: jpegQuality,
        maxOutputSide: maxOutputSide,
      );
    });
  }
}
