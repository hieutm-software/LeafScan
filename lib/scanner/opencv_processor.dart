import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../models/scan_models.dart';
import 'geometry.dart';

/// Synchronous OpenCV operations intended to run inside a background Isolate.
class OpenCvProcessor {
  const OpenCvProcessor._();

  static QuadCorners detectDocumentCorners(String imagePath) {
    cv.Mat? src;
    cv.Mat? resized;
    cv.Mat? gray;
    cv.Mat? blurred;
    cv.Mat? morphed;
    cv.Mat? edges;
    cv.Mat? dilated;
    cv.Mat? morphKernel;
    cv.Mat? dilateKernel;

    try {
      src = cv.imread(imagePath);
      if (src.isEmpty) return QuadCorners.defaultQuad;

      final longest = math.max(src.cols, src.rows);
      final scale = longest > 800 ? 800.0 / longest : 1.0;
      final rw = math.max(1, (src.cols * scale).round());
      final rh = math.max(1, (src.rows * scale).round());

      resized = scale < 1.0
          ? cv.resize(src, (rw, rh), interpolation: cv.INTER_AREA)
          : src.clone();

      gray = cv.cvtColor(resized, cv.COLOR_BGR2GRAY);
      morphKernel = cv.getStructuringElement(cv.MORPH_RECT, (9, 9));
      morphed = cv.morphologyEx(gray, cv.MORPH_CLOSE, morphKernel, iterations: 2);
      blurred = cv.gaussianBlur(morphed, (5, 5), 0);
      edges = cv.canny(blurred, 50, 150);

      dilateKernel = cv.getStructuringElement(cv.MORPH_RECT, (3, 3));
      dilated = cv.dilate(edges, dilateKernel, iterations: 1);

      final (contours, hierarchy) = cv.findContours(
        dilated,
        cv.RETR_EXTERNAL,
        cv.CHAIN_APPROX_SIMPLE,
      );

      try {
        final imageArea = rw * rh;
        double bestArea = imageArea * 0.15;
        QuadCorners? bestQuad;

        for (var i = 0; i < contours.length; i++) {
          final contour = contours[i];
          final area = cv.contourArea(contour);
          if (area <= bestArea) continue;

          final peri = cv.arcLength(contour, true);
          final approx = cv.approxPolyDP(contour, 0.02 * peri, true);
          try {
            if (approx.length == 4) {
              final pts = <Point2D>[];
              for (var j = 0; j < 4; j++) {
                final p = approx[j];
                pts.add(Point2D(p.x / rw, p.y / rh));
              }
              final ordered = orderCorners(pts);
              if (quadArea(ordered) >= 0.15) {
                bestArea = area;
                bestQuad = ordered;
              }
            }
          } finally {
            approx.dispose();
          }
        }

        return bestQuad ?? QuadCorners.defaultQuad;
      } finally {
        contours.dispose();
        hierarchy.dispose();
      }
    } catch (_) {
      return QuadCorners.defaultQuad;
    } finally {
      dilateKernel?.dispose();
      morphKernel?.dispose();
      dilated?.dispose();
      edges?.dispose();
      blurred?.dispose();
      morphed?.dispose();
      gray?.dispose();
      resized?.dispose();
      src?.dispose();
    }
  }

  static String warpAndEnhance({
    required String rawPath,
    required String outputPath,
    required QuadCorners corners,
    required FilterType filter,
    int rotationDeg = 0,
    int jpegQuality = 90,
    int maxOutputSide = 2200,
  }) {
    cv.Mat? src;
    cv.Mat? rotated;
    cv.Mat? transform;
    cv.Mat? warped;
    cv.Mat? enhanced;
    cv.VecPoint? srcPts;
    cv.VecPoint? dstPts;
    cv.VecI32? encodeParams;

    try {
      src = cv.imread(rawPath);
      if (src.isEmpty) {
        throw StateError('Không thể đọc file ảnh: $rawPath');
      }

      rotated = _applyRotation(src, rotationDeg);
      final w = rotated.cols;
      final h = rotated.rows;

      final outSize = computeOutputSize(
        corners,
        w,
        h,
        maxSide: maxOutputSide,
      );

      srcPts = cv.VecPoint.fromList([
        cv.Point((corners.topLeft.x * w).round(), (corners.topLeft.y * h).round()),
        cv.Point((corners.topRight.x * w).round(), (corners.topRight.y * h).round()),
        cv.Point(
          (corners.bottomRight.x * w).round(),
          (corners.bottomRight.y * h).round(),
        ),
        cv.Point(
          (corners.bottomLeft.x * w).round(),
          (corners.bottomLeft.y * h).round(),
        ),
      ]);

      dstPts = cv.VecPoint.fromList([
        cv.Point(0, 0),
        cv.Point(outSize.width - 1, 0),
        cv.Point(outSize.width - 1, outSize.height - 1),
        cv.Point(0, outSize.height - 1),
      ]);

      transform = cv.getPerspectiveTransform(srcPts, dstPts);
      warped = cv.warpPerspective(
        rotated,
        transform,
        (outSize.width, outSize.height),
      );

      enhanced = _applyFilter(warped, filter);

      encodeParams = cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, jpegQuality]);
      final ok = cv.imwrite(outputPath, enhanced, params: encodeParams);
      if (!ok) {
        throw StateError('Không thể lưu ảnh sau xử lý: $outputPath');
      }
      return outputPath;
    } finally {
      encodeParams?.dispose();
      dstPts?.dispose();
      srcPts?.dispose();
      enhanced?.dispose();
      warped?.dispose();
      transform?.dispose();
      rotated?.dispose();
      src?.dispose();
    }
  }

  static cv.Mat _applyRotation(cv.Mat src, int rotationDeg) {
    final normalized = ((rotationDeg % 360) + 360) % 360;
    return switch (normalized) {
      90 => cv.rotate(src, cv.ROTATE_90_CLOCKWISE),
      180 => cv.rotate(src, cv.ROTATE_180),
      270 => cv.rotate(src, cv.ROTATE_90_COUNTERCLOCKWISE),
      _ => src.clone(),
    };
  }

  static cv.Mat _applyFilter(cv.Mat input, FilterType filter) {
    switch (filter) {
      case FilterType.original:
        return input.clone();

      case FilterType.grayscale:
        final gray = cv.cvtColor(input, cv.COLOR_BGR2GRAY);
        final clahe = cv.createCLAHE(clipLimit: 2.0, tileGridSize: (8, 8));
        try {
          return clahe.apply(gray);
        } finally {
          clahe.dispose();
          gray.dispose();
        }

      case FilterType.blackAndWhite:
        final gray = cv.cvtColor(input, cv.COLOR_BGR2GRAY);
        final denoised = cv.gaussianBlur(gray, (3, 3), 0);
        try {
          return cv.adaptiveThreshold(
            denoised,
            255,
            cv.ADAPTIVE_THRESH_GAUSSIAN_C,
            cv.THRESH_BINARY,
            21,
            10,
          );
        } finally {
          denoised.dispose();
          gray.dispose();
        }

      case FilterType.magicColor:
        // Enhance luminance with CLAHE in Lab space + unsharp mask for crisp text
        final lab = cv.cvtColor(input, cv.COLOR_BGR2Lab);
        final channels = cv.split(lab);
        final clahe = cv.createCLAHE(clipLimit: 2.5, tileGridSize: (8, 8));
        cv.Mat? enhancedL;
        cv.Mat? mergedLab;
        cv.Mat? bgr;
        cv.Mat? blurred;
        cv.VecMat? mergedChannels;
        try {
          enhancedL = clahe.apply(channels[0]);
          mergedChannels = cv.VecMat.fromList([
            enhancedL,
            channels[1],
            channels[2],
          ]);
          mergedLab = cv.merge(mergedChannels);
          bgr = cv.cvtColor(mergedLab, cv.COLOR_Lab2BGR);
          blurred = cv.gaussianBlur(bgr, (0, 0), 2.0);
          return cv.addWeighted(bgr, 1.35, blurred, -0.35, 0);
        } finally {
          blurred?.dispose();
          bgr?.dispose();
          mergedLab?.dispose();
          mergedChannels?.dispose();
          enhancedL?.dispose();
          clahe.dispose();
          channels.dispose();
          lab.dispose();
        }
    }
  }
}
