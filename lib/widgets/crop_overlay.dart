import 'package:material_ui/material_ui.dart';

import '../models/scan_models.dart';
import '../theme/app_theme.dart';

/// Interactive 4-corner polygon overlay mapped onto a displayed image rect.
class CropOverlay extends StatefulWidget {
  const CropOverlay({
    super.key,
    required this.corners,
    required this.imageRect,
    required this.onChanged,
  });

  final QuadCorners corners;
  final Rect imageRect;
  final ValueChanged<QuadCorners> onChanged;

  @override
  State<CropOverlay> createState() => _CropOverlayState();
}

class _CropOverlayState extends State<CropOverlay> {
  int? _activeHandle;

  Offset _toScreen(Point2D pt) {
    return Offset(
      widget.imageRect.left + pt.x * widget.imageRect.width,
      widget.imageRect.top + pt.y * widget.imageRect.height,
    );
  }

  Point2D _toNormalized(Offset screenPos) {
    if (widget.imageRect.width <= 0 || widget.imageRect.height <= 0) {
      return const Point2D(0.5, 0.5);
    }
    final nx = (screenPos.dx - widget.imageRect.left) / widget.imageRect.width;
    final ny = (screenPos.dy - widget.imageRect.top) / widget.imageRect.height;
    return Point2D(nx.clamp(0.0, 1.0), ny.clamp(0.0, 1.0));
  }

  void _updateCorner(int index, Offset globalPos) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(globalPos);
    final pt = _toNormalized(local);
    final updated = switch (index) {
      0 => widget.corners.copyWith(topLeft: pt),
      1 => widget.corners.copyWith(topRight: pt),
      2 => widget.corners.copyWith(bottomRight: pt),
      _ => widget.corners.copyWith(bottomLeft: pt),
    };
    widget.onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.corners.asList.map(_toScreen).toList();

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _QuadPainter(points: pts, imageRect: widget.imageRect),
            ),
          ),
        ),
        for (var i = 0; i < 4; i++)
          Positioned(
            left: pts[i].dx - 24,
            top: pts[i].dy - 24,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => setState(() => _activeHandle = i),
              onPanUpdate: (d) => _updateCorner(i, d.globalPosition),
              onPanEnd: (_) => setState(() => _activeHandle = null),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 100),
                    width: _activeHandle == i ? 28 : 22,
                    height: _activeHandle == i ? 28 : 22,
                    decoration: BoxDecoration(
                      color: AppTheme.teal.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter({required this.points, required this.imageRect});

  final List<Offset> points;
  final Rect imageRect;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length != 4) return;

    final quadPath = Path()
      ..moveTo(points[0].dx, points[0].dy)
      ..lineTo(points[1].dx, points[1].dy)
      ..lineTo(points[2].dx, points[2].dy)
      ..lineTo(points[3].dx, points[3].dy)
      ..close();

    final outerPath = Path()..addRect(imageRect);
    final maskPath = Path.combine(PathOperation.difference, outerPath, quadPath);
    canvas.drawPath(
      maskPath,
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    canvas.drawPath(
      quadPath,
      Paint()
        ..color = AppTheme.teal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _QuadPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.imageRect != imageRect;
}
