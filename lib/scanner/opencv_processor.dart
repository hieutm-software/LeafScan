import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../models/scan_models.dart';
import 'geometry.dart';

class OpenCvProcessor {
  const OpenCvProcessor._();

  static QuadCorners detectDocumentCorners(
    String imagePath, {
    int rotationDeg = 0,
  }) {
    cv.Mat? src;
    cv.Mat? rotated;
    cv.Mat? resized;
    cv.Mat? gray;
    cv.Mat? morphKernel;
    cv.Mat? dilateKernel;
    cv.Mat? morphed;
    cv.Mat? blurred;
    cv.Mat? claheImg;
    cv.CLAHE? clahe;

    try {
      src = cv.imread(imagePath);
      if (src.isEmpty) return QuadCorners.defaultQuad;

      rotated = rotationDeg == 0 ? src.clone() : _applyRotation(src, rotationDeg);
      if (rotated.cols < 16 || rotated.rows < 16) {
        return QuadCorners.defaultQuad;
      }
      final longest = math.max(rotated.cols, rotated.rows);
      final scale = longest > 640 ? 640.0 / longest : 1.0;
      final rw = math.max(16, (rotated.cols * scale).round());
      final rh = math.max(16, (rotated.rows * scale).round());

      resized = scale < 1.0
          ? cv.resize(rotated, (rw, rh), interpolation: cv.INTER_AREA)
          : rotated.clone();

      gray = cv.cvtColor(resized, cv.COLOR_BGR2GRAY);
      morphKernel = cv.getStructuringElement(cv.MORPH_RECT, (9, 9));
      morphed = cv.morphologyEx(
        gray,
        cv.MORPH_CLOSE,
        morphKernel,
        iterations: 3,
        borderType: cv.BORDER_REPLICATE,
      );
      blurred = cv.gaussianBlur(morphed, (5, 5), 0);
      dilateKernel = cv.getStructuringElement(cv.MORPH_RECT, (3, 3));

      clahe = cv.createCLAHE(clipLimit: 2.5, tileGridSize: (8, 8));
      claheImg = clahe.apply(blurred);

      final imageArea = (rw * rh).toDouble();
      QuadCorners? bestQuad;
      double bestArea = imageArea * 0.12;

      void evaluateBinaryMap(cv.Mat binary) {
        final (contours, hierarchy) = cv.findContours(
          binary,
          cv.RETR_EXTERNAL,
          cv.CHAIN_APPROX_SIMPLE,
        );
        try {
          for (var i = 0; i < contours.length; i++) {
            final contour = contours[i];
            final area = cv.contourArea(contour);
            if (area <= bestArea || area >= imageArea * 0.96) continue;

            final peri = cv.arcLength(contour, true);
            final approx = cv.approxPolyDP(contour, 0.02 * peri, true);
            try {
              if (approx.length == 4 && cv.isContourConvex(approx)) {
                final pts = <Point2D>[
                  for (var j = 0; j < 4; j++)
                    Point2D(approx[j].x / rw, approx[j].y / rh),
                ];
                final ordered = orderCorners(pts);
                final normArea = quadArea(ordered);
                if (normArea >= 0.12 && normArea <= 0.96) {
                  bestArea = area;
                  bestQuad = ordered;
                }
              }
            } finally {
              approx.dispose();
            }
          }
        } finally {
          contours.dispose();
          hierarchy.dispose();
        }
      }

      void runCannyPass(cv.Mat input, double low, double high) {
        cv.Mat? edges;
        cv.Mat? closed;
        try {
          edges = cv.canny(input, low, high);
          closed = cv.dilate(edges, dilateKernel!, iterations: 1);
          evaluateBinaryMap(closed);
        } finally {
          closed?.dispose();
          edges?.dispose();
        }
      }

      runCannyPass(blurred, 20, 60);
      runCannyPass(blurred, 50, 150);
      runCannyPass(claheImg, 30, 100);

      if (bestQuad == null) {
        final (_, otsu) = cv.threshold(
          blurred,
          0,
          255,
          cv.THRESH_BINARY | cv.THRESH_OTSU,
        );
        try {
          evaluateBinaryMap(otsu);
        } finally {
          otsu.dispose();
        }
      }

      return bestQuad ?? QuadCorners.defaultQuad;
    } catch (_) {
      return QuadCorners.defaultQuad;
    } finally {
      claheImg?.dispose();
      clahe?.dispose();
      dilateKernel?.dispose();
      blurred?.dispose();
      morphed?.dispose();
      morphKernel?.dispose();
      gray?.dispose();
      resized?.dispose();
      rotated?.dispose();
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
    int maxOutputSide = 2400,
  }) {
    cv.Mat? src;
    cv.Mat? rotated;
    cv.Mat? transform;
    cv.Mat? warped;
    cv.Mat? enhanced;
    cv.VecPoint2f? srcPts;
    cv.VecPoint2f? dstPts;
    cv.VecI32? encodeParams;

    try {
      src = cv.imread(rawPath);
      if (src.isEmpty) {
        throw StateError('Không thể đọc file ảnh: $rawPath');
      }

      rotated = _applyRotation(src, rotationDeg);
      final w = rotated.cols.toDouble();
      final h = rotated.rows.toDouble();

      final outSize = computeOutputSize(
        corners,
        rotated.cols,
        rotated.rows,
        maxSide: maxOutputSide,
      );

      srcPts = cv.VecPoint2f.fromList([
        cv.Point2f(corners.topLeft.x * w, corners.topLeft.y * h),
        cv.Point2f(corners.topRight.x * w, corners.topRight.y * h),
        cv.Point2f(corners.bottomRight.x * w, corners.bottomRight.y * h),
        cv.Point2f(corners.bottomLeft.x * w, corners.bottomLeft.y * h),
      ]);

      dstPts = cv.VecPoint2f.fromList([
        cv.Point2f(0, 0),
        cv.Point2f(outSize.width - 1.0, 0),
        cv.Point2f(outSize.width - 1.0, outSize.height - 1.0),
        cv.Point2f(0, outSize.height - 1.0),
      ]);

      transform = cv.getPerspectiveTransform2f(srcPts, dstPts);
      warped = cv.warpPerspective(
        rotated,
        transform,
        (outSize.width, outSize.height),
        flags: cv.INTER_CUBIC,
        borderMode: cv.BORDER_REPLICATE,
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

  static cv.Mat _estimateBackground(cv.Mat input) {
    final w = input.cols;
    final h = input.rows;
    final longest = math.max(w, h);
    final scale = longest > 150 ? 150.0 / longest : 1.0;
    final sw = math.max(16, (w * scale).round());
    final sh = math.max(16, (h * scale).round());

    cv.Mat? small;
    cv.Mat? kernel;
    cv.Mat? dilated;
    cv.Mat? smoothed;
    cv.Mat? floorMat;
    cv.Mat? clamped;
    try {
      small = cv.resize(input, (sw, sh), interpolation: cv.INTER_AREA);
      kernel = cv.getStructuringElement(cv.MORPH_ELLIPSE, (25, 25));
      dilated = cv.dilate(small, kernel, iterations: 1);
      smoothed = cv.gaussianBlur(dilated, (25, 25), 0);
      floorMat = cv.Mat.fromScalar(sh, sw, smoothed.type, cv.Scalar.all(30));
      clamped = cv.max(smoothed, floorMat);
      return cv.resize(clamped, (w, h), interpolation: cv.INTER_LINEAR);
    } finally {
      clamped?.dispose();
      floorMat?.dispose();
      smoothed?.dispose();
      dilated?.dispose();
      kernel?.dispose();
      small?.dispose();
    }
  }

  static cv.Mat _normalizePaper(cv.Mat input) {
    final bg = _estimateBackground(input);
    try {
      return cv.divide(input, bg, scale: 255.0);
    } finally {
      bg.dispose();
    }
  }

  static cv.Mat _applyFilter(cv.Mat input, FilterType filter) {
    switch (filter) {
      case FilterType.original:
        return input.clone();

      case FilterType.magicColor:
        cv.Mat? lab;
        cv.VecMat? channels;
        cv.Mat? ch0;
        cv.Mat? ch1;
        cv.Mat? ch2;
        cv.Mat? normL;
        cv.Mat? stretchedL;
        cv.VecMat? mergedChannels;
        cv.Mat? mergedLab;
        cv.Mat? bgr;
        cv.Mat? blurred;
        try {
          lab = cv.cvtColor(input, cv.COLOR_BGR2Lab);
          channels = cv.split(lab);
          ch0 = channels[0];
          ch1 = channels[1];
          ch2 = channels[2];
          normL = _normalizePaper(ch0);
          stretchedL = cv.convertScaleAbs(normL, alpha: 1.25, beta: -45);
          mergedChannels = cv.VecMat.fromList([stretchedL, ch1, ch2]);
          mergedLab = cv.merge(mergedChannels);
          bgr = cv.cvtColor(mergedLab, cv.COLOR_Lab2BGR);
          blurred = cv.gaussianBlur(bgr, (0, 0), 1.5);
          return cv.addWeighted(bgr, 1.25, blurred, -0.25, 0);
        } finally {
          blurred?.dispose();
          bgr?.dispose();
          mergedLab?.dispose();
          mergedChannels?.dispose();
          stretchedL?.dispose();
          normL?.dispose();
          ch2?.dispose();
          ch1?.dispose();
          ch0?.dispose();
          channels?.dispose();
          lab?.dispose();
        }

      case FilterType.document:
        final gray = cv.cvtColor(input, cv.COLOR_BGR2GRAY);
        cv.Mat? normalized;
        cv.Mat? blurred;
        cv.Mat? sharpened;
        try {
          normalized = _normalizePaper(gray);
          blurred = cv.gaussianBlur(normalized, (0, 0), 1.2);
          sharpened = cv.addWeighted(normalized, 1.3, blurred, -0.3, 0);
          return cv.convertScaleAbs(sharpened, alpha: 1.65, beta: -85);
        } finally {
          sharpened?.dispose();
          blurred?.dispose();
          normalized?.dispose();
          gray.dispose();
        }

      case FilterType.grayscale:
        final gray = cv.cvtColor(input, cv.COLOR_BGR2GRAY);
        cv.Mat? normalized;
        try {
          normalized = _normalizePaper(gray);
          return cv.convertScaleAbs(normalized, alpha: 1.15, beta: -28);
        } finally {
          normalized?.dispose();
          gray.dispose();
        }

      case FilterType.blackAndWhite:
        final gray = cv.cvtColor(input, cv.COLOR_BGR2GRAY);
        cv.Mat? normalized;
        cv.Mat? denoised;
        try {
          normalized = _normalizePaper(gray);
          denoised = cv.gaussianBlur(normalized, (3, 3), 0);
          final block = math.max(31, ((input.cols ~/ 40) | 1));
          return cv.adaptiveThreshold(
            denoised,
            255,
            cv.ADAPTIVE_THRESH_GAUSSIAN_C,
            cv.THRESH_BINARY,
            block,
            14,
          );
        } finally {
          denoised?.dispose();
          normalized?.dispose();
          gray.dispose();
        }
    }
  }
}
