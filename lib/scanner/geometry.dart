import 'dart:math' as math;

import '../models/scan_models.dart';

class OutputDimensions {
  const OutputDimensions(this.width, this.height);
  final int width;
  final int height;
}

/// Orders 4 arbitrary points into canonical [topLeft, topRight, bottomRight, bottomLeft].
QuadCorners orderCorners(List<Point2D> points) {
  if (points.length != 4) {
    return QuadCorners.defaultQuad;
  }

  Point2D tl = points.first;
  Point2D br = points.first;
  Point2D tr = points.first;
  Point2D bl = points.first;

  var minSum = double.infinity;
  var maxSum = double.negativeInfinity;
  var minDiff = double.infinity;
  var maxDiff = double.negativeInfinity;

  for (final pt in points) {
    final sum = pt.x + pt.y;
    final diff = pt.y - pt.x;
    if (sum < minSum) {
      minSum = sum;
      tl = pt;
    }
    if (sum > maxSum) {
      maxSum = sum;
      br = pt;
    }
    if (diff < minDiff) {
      minDiff = diff;
      tr = pt;
    }
    if (diff > maxDiff) {
      maxDiff = diff;
      bl = pt;
    }
  }

  return QuadCorners(
    topLeft: tl.clamped(),
    topRight: tr.clamped(),
    bottomRight: br.clamped(),
    bottomLeft: bl.clamped(),
  );
}

/// Computes target warped width and height preserving document aspect ratio.
OutputDimensions computeOutputSize(
  QuadCorners corners,
  int imageWidth,
  int imageHeight, {
  int maxSide = 2200,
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

  if (w < minSide || h < minSide) {
    return OutputDimensions(
      math.max(minSide, imageWidth.clamp(minSide, maxSide)),
      math.max(minSide, imageHeight.clamp(minSide, maxSide)),
    );
  }

  final longest = math.max(w, h);
  if (longest > maxSide) {
    final scale = maxSide / longest;
    w *= scale;
    h *= scale;
  }

  return OutputDimensions(w.round(), h.round());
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
