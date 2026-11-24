import 'package:material_ui/material_ui.dart';

/// 带路径几何缓存的圆角虚线边框绘制器，避免同尺寸重绘时重复计算路径度量。
class NanoDashedRRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double borderRadius;

  const NanoDashedRRectPainter({
    required this.color,
    this.strokeWidth = 1.5,
    this.dashWidth = 5.0,
    this.dashSpace = 3.5,
    this.borderRadius = 12.0,
  });

  static final Map<String, Path> _pathCache = <String, Path>{};

  static Path _buildDashedPath(
    Size size,
    double strokeWidth,
    double borderRadius,
    double dashWidth,
    double dashSpace,
  ) {
    final key =
        '${size.width.toStringAsFixed(1)}_${size.height.toStringAsFixed(1)}_${strokeWidth}_${borderRadius}_${dashWidth}_$dashSpace';
    final cached = _pathCache[key];
    if (cached != null) return cached;

    if (_pathCache.length >= 32) {
      _pathCache.clear();
    }

    final half = strokeWidth / 2;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        half,
        half,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      Radius.circular(borderRadius),
    );

    final basePath = Path()..addRRect(rrect);
    final dashPath = Path();

    for (final metric in basePath.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final len = (distance + dashWidth < metric.length)
            ? dashWidth
            : metric.length - distance;
        dashPath.addPath(
          metric.extractPath(distance, distance + len),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }

    _pathCache[key] = dashPath;
    return dashPath;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= strokeWidth || size.height <= strokeWidth) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final dashPath = _buildDashedPath(
      size,
      strokeWidth,
      borderRadius,
      dashWidth,
      dashSpace,
    );
    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant NanoDashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.dashWidth != dashWidth ||
      oldDelegate.dashSpace != dashSpace ||
      oldDelegate.borderRadius != borderRadius;
}
