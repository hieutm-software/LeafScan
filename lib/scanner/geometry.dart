import 'dart:math' as math;

import '../models/scan_models.dart';

class OutputDimensions {
  const OutputDimensions(this.width, this.height);
  final int width;
  final int height;
}

/// Orders 4 arbitrary points into distinct canonical [topLeft, topRight, bottomRight, bottomLeft].
QuadCorners orderCorners(List<Point2D> points) {
  if (points.length != 4) {
    return QuadCorners.defaultQuad;
  }

  final cx = points.fold<double>(0, (s, p) => s + p.x) / 4.0;
  final cy = points.fold<double>(0, (s, p) => s + p.y) / 4.0;

  // Sort clockwise around centroid in screen coordinates (x right, y down)
  final sorted = List<Point2D>.from(points)
    ..sort((a, b) {
      final angA = math.atan2(a.y - cy, a.x - cx);
      final angB = math.atan2(b.y - cy, b.x - cx);
      return angA.compareTo(angB);
    });

  // Rotate cyclic order so the point with minimum (x + y) is topLeft
  var tlIndex = 0;
  var minSum = double.infinity;
  for (var i = 0; i < 4; i++) {
    final sum = sorted[i].x + sorted[i].y;
    if (sum < minSum) {
      minSum = sum;
      tlIndex = i;
    }
  }

  final result = QuadCorners(
    topLeft: sorted[tlIndex].clamped(),
    topRight: sorted[(tlIndex + 1) % 4].clamped(),
    bottomRight: sorted[(tlIndex + 2) % 4].clamped(),
    bottomLeft: sorted[(tlIndex + 3) % 4].clamped(),
  );
  if (quadArea(result) < 1e-4) {
    return QuadCorners.defaultQuad;
  }
  return result;
}

/// Computes target warped width and height preserving document aspect ratio.
OutputDimensions computeOutputSize(
  QuadCorners corners,
  int imageWidth,
  int imageHeight, {
  int maxSide = 2400,
  int minSide = 200,
}) {
  double dist(Point2D a, Point2D b) {
    final dx = (a.x - b.x) * imageWidth;
    final dy = (a.y - b.y) * imageHeight;
    return math.sqrt(dx * dx + dy * dy);
  }

  final topWidth = dist(corners.topLeft, corners.topRight);
  final bottomWidth = dist(corners.bottomLeft, corners.bottomRight);
  final leftHeight = dist(corners.topLeft, corners.bottomLeft);
  final rightHeight = dist(corners.topRight, corners.bottomRight);

  var w = math.max(topWidth, bottomWidth);
  var h = math.max(leftHeight, rightHeight);

  if (w < 1 || h < 1) {
    return OutputDimensions(
      math.max(minSide, imageWidth.clamp(minSide, maxSide)),
      math.max(minSide, imageHeight.clamp(minSide, maxSide)),
    );
  }

  final shortest = math.min(w, h);
  if (shortest < minSide) {
    final upScale = minSide / shortest;
    w *= upScale;
    h *= upScale;
  }

  final longest = math.max(w, h);
  if (longest > maxSide) {
    final downScale = maxSide / longest;
    w *= downScale;
    h *= downScale;
  }

  return OutputDimensions(
    math.max(1, w.round()),
    math.max(1, h.round()),
  );
}

/// Computes normalized polygon area using the shoelace formula (0.0 .. 1.0).
double quadArea(QuadCorners corners) {
  final pts = corners.asList;
  double sum = 0;
  for (var i = 0; i < 4; i++) {
    final next = (i + 1) % 4;
    sum += pts[i].x * pts[next].y - pts[next].x * pts[i].y;
  }
  return sum.abs() * 0.5;
}
