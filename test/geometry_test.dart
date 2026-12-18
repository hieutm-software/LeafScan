import 'package:camscan_app/models/scan_models.dart';
import 'package:camscan_app/scanner/geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Geometry', () {
    test('orderCorners orders scrambled points into TL, TR, BR, BL', () {
      final scrambled = [
        const Point2D(0.9, 0.85), // BR
        const Point2D(0.1, 0.12), // TL
        const Point2D(0.12, 0.88), // BL
        const Point2D(0.88, 0.1), // TR
      ];

      final ordered = orderCorners(scrambled);
      expect(ordered.topLeft, const Point2D(0.1, 0.12));
      expect(ordered.topRight, const Point2D(0.88, 0.1));
      expect(ordered.bottomRight, const Point2D(0.9, 0.85));
      expect(ordered.bottomLeft, const Point2D(0.12, 0.88));
    });

    test('computeOutputSize caps longest side to maxSide preserving ratio', () {
      final size = computeOutputSize(
        QuadCorners.fullImage,
        4000,
        3000,
        maxSide: 2000,
      );
      expect(size.width, 2000);
      expect(size.height, 1500);
    });

    test('quadArea computes area of unit square accurately', () {
      expect(quadArea(QuadCorners.fullImage), closeTo(1.0, 1e-6));
      expect(quadArea(QuadCorners.defaultQuad), closeTo(0.84 * 0.84, 1e-6));
    });

    test('QuadCorners JSON round-trip preserves coordinates', () {
      const quad = QuadCorners(
        topLeft: Point2D(0.1, 0.2),
        topRight: Point2D(0.8, 0.15),
        bottomRight: Point2D(0.85, 0.9),
        bottomLeft: Point2D(0.15, 0.88),
      );
      final decoded = QuadCorners.fromJsonString(quad.toJsonString());
      expect(decoded.topLeft, quad.topLeft);
      expect(decoded.topRight, quad.topRight);
      expect(decoded.bottomRight, quad.bottomRight);
      expect(decoded.bottomLeft, quad.bottomLeft);
    });
  });
}
