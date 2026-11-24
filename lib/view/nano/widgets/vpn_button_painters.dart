import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

// ── Dashed Orbit Ring Painter ──────────────────────────────────────────────
class OrbitPainter extends CustomPainter {
  final Color color;
  const OrbitPainter({required this.color});

  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    _paint.color = color;

    final double radius = size.width / 2;
    final center = Offset(radius, radius);

    const double dashWidth = 5.0;
    const double dashSpace = 4.0;
    double startAngle = 0.0;
    final double perimeter = 2 * math.pi * radius;
    final int dashCount = (perimeter / (dashWidth + dashSpace)).floor();
    final double angleStep = 2 * math.pi / dashCount;
    final double dashAngle = angleStep * (dashWidth / (dashWidth + dashSpace));

    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        dashAngle,
        false,
        _paint,
      );
      startAngle += angleStep;
    }
  }

  @override
  bool shouldRepaint(covariant OrbitPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ── Idle Halo Painter ──────────────────────────────────────────────────────
class IdleHaloPainter extends CustomPainter {
  final double scale;
  final double opacity;

  const IdleHaloPainter({required this.scale, required this.opacity});

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16.0);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 * scale;

    final colors = [
      Color(0xFF785AEB).withValues(alpha: 0.5 * opacity),
      Color(0xFF785AEB).withValues(alpha: 0.32 * opacity),
      Color(0xFF8264EB).withValues(alpha: 0.14 * opacity),
      Color(0xFF8C6EEB).withValues(alpha: 0.05 * opacity),
      const Color(0x008C6EEB),
    ];
    const stops = [0.0, 0.28, 0.5, 0.70, 0.88];

    _paint.shader = RadialGradient(
      colors: colors,
      stops: stops,
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, _paint);
  }

  @override
  bool shouldRepaint(covariant IdleHaloPainter oldDelegate) {
    return oldDelegate.scale != scale || oldDelegate.opacity != opacity;
  }
}

// ── Active Halo Painter ────────────────────────────────────────────────────
class ActiveHaloPainter extends CustomPainter {
  final double scale;
  final double opacity;

  const ActiveHaloPainter({required this.scale, required this.opacity});

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 * scale;

    final colors = [
      Color(0xFF8F7EF8).withValues(alpha: opacity),
      const Color(0x008F7EF8),
    ];
    const stops = [0.0, 0.7];

    _paint.shader = RadialGradient(
      colors: colors,
      stops: stops,
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, _paint);
  }

  @override
  bool shouldRepaint(covariant ActiveHaloPainter oldDelegate) {
    return oldDelegate.scale != scale || oldDelegate.opacity != opacity;
  }
}

// ── Face Glare (Glass Reflection) Painter ──────────────────────────────────
class FaceGlarePainter extends CustomPainter {
  const FaceGlarePainter();

  static final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final double ellipseWidth = size.width * 0.46;
    final double ellipseHeight = size.height * 0.32;
    final double left = size.width * 0.14;
    final double top = size.height * 0.08;

    canvas.save();
    final cx = left + ellipseWidth / 2;
    final cy = top + ellipseHeight / 2;
    canvas.translate(cx, cy);
    canvas.rotate(-18 * math.pi / 180);

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: ellipseWidth,
      height: ellipseHeight,
    );

    _paint.shader = RadialGradient(
      colors: [
        Colors.white.withValues(alpha: 0.85),
        Colors.white.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.7],
    ).createShader(rect);

    canvas.drawOval(rect, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FaceGlarePainter oldDelegate) => false;
}

// ── Face Glow (Connecting Glow) Painter ────────────────────────────────────
class FaceGlowPainter extends CustomPainter {
  final double opacity;
  const FaceGlowPainter(this.opacity);

  static final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    _paint.shader = RadialGradient(
      colors: [
        Color(0xFFCBBBF7).withValues(alpha: opacity),
        const Color(0x00CBBBF7),
      ],
      stops: const [0.0, 0.85],
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, _paint);
  }

  @override
  bool shouldRepaint(covariant FaceGlowPainter oldDelegate) {
    return oldDelegate.opacity != opacity;
  }
}

// ── Triangle Icon Painter ──────────────────────────────────────────────────
class TriangleIconPainter extends CustomPainter {
  final Color color;
  const TriangleIconPainter({required this.color});

  static final Paint _paint = Paint()..style = PaintingStyle.fill;
  static final Path _path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    _paint.color = color;
    _path.reset();

    final double sx = size.width / 24;
    final double sy = size.height / 24;

    _path.moveTo(7 * sx, 6.7 * sy);
    _path.lineTo(7 * sx, 17.3 * sy);
    _path.quadraticBezierTo(7 * sx, 19.5 * sy, 8.905 * sx, 18.4 * sy);
    _path.lineTo(18.095 * sx, 13.1 * sy);
    _path.quadraticBezierTo(20 * sx, 12 * sy, 18.095 * sx, 10.9 * sy);
    _path.lineTo(8.905 * sx, 5.6 * sy);
    _path.quadraticBezierTo(7 * sx, 4.5 * sy, 7 * sx, 6.7 * sy);
    _path.close();

    canvas.drawPath(_path, _paint);
  }

  @override
  bool shouldRepaint(covariant TriangleIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ── Power Icon Painter ─────────────────────────────────────────────────────
class PowerIconPainter extends CustomPainter {
  final Color color;
  const PowerIconPainter({required this.color});

  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static final Path _path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    _paint.color = color;
    _path.reset();

    final double sx = size.width / 24;
    final double sy = size.height / 24;
    _paint.strokeWidth = 2.0 * sx;

    canvas.drawLine(Offset(12 * sx, 2 * sy), Offset(12 * sx, 10 * sy), _paint);

    _path.arcTo(
      Rect.fromCircle(center: Offset(12 * sx, 12 * sy), radius: 9 * sx),
      -60 * math.pi / 180,
      300 * math.pi / 180,
      true,
    );

    canvas.drawPath(_path, _paint);
  }

  @override
  bool shouldRepaint(covariant PowerIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ── Bouncing Dots Painter (Connecting loader, 零 Widget 重建) ────────────────
class BouncingDotsPainter extends CustomPainter {
  final Animation<double> animation;

  BouncingDotsPainter({required this.animation}) : super(repaint: animation);

  static final Paint _paint = Paint()..style = PaintingStyle.fill;

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final double val = animation.value;
    final double dotDiameter = size.width * 0.22;
    final double spacing = size.width * 0.16;
    final double totalWidth = dotDiameter * 3 + spacing * 2;
    final double startX = (size.width - totalWidth) / 2 + dotDiameter / 2;
    final double centerY = size.height / 2;

    for (int index = 0; index < 3; index++) {
      final double delay = index * 0.15 / 1.1;
      double t = (val - delay) % 1.0;
      if (t < 0) t += 1.0;

      double opacity = 0.35;
      double scale = 0.7;
      double translateY = 0.0;

      if (t <= 0.3) {
        final double progress = t / 0.3;
        opacity = _lerp(0.35, 1.0, progress);
        scale = _lerp(0.7, 1.0, progress);
        translateY = _lerp(0.0, -0.12 * dotDiameter, progress);
      } else if (t <= 0.6) {
        final double progress = (t - 0.3) / 0.3;
        opacity = _lerp(1.0, 0.35, progress);
        scale = _lerp(1.0, 0.7, progress);
        translateY = _lerp(-0.12 * dotDiameter, 0.0, progress);
      }

      _paint.color = const Color(0xFF8A6BF5).withValues(alpha: opacity);
      final double cx = startX + index * (dotDiameter + spacing);
      final double cy = centerY + translateY;
      canvas.drawCircle(Offset(cx, cy), (dotDiameter / 2) * scale, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant BouncingDotsPainter oldDelegate) =>
      oldDelegate.animation != animation;
}

// ── Corner Sparks Painter (合并四角星芒至单画布，零 AnimatedBuilder 重建) ────
class CornerSparksPainter extends CustomPainter {
  final Animation<double> animation;
  final String state;

  CornerSparksPainter({required this.animation, required this.state})
      : super(repaint: animation);

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);

  static const _stops = [0.0, 0.3, 0.56, 0.78];

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final double parentSize = size.width;
    final double inset = parentSize * 0.12;
    final double sparkSize = parentSize * 0.10;
    final double halfSpark = sparkSize / 2;
    final double animationValue = animation.value;

    for (int index = 0; index < 4; index++) {
      double opacity = 0.72;
      double scale = 1.0;

      if (state == 'connecting') {
        final double delay = index * 0.18 / 1.1;
        double t = (animationValue - delay) % 1.0;
        if (t < 0) t += 1.0;
        final double progress = (t <= 0.5) ? (t / 0.5) : ((1.0 - t) / 0.5);
        opacity = _lerp(0.4, 1.0, progress);
        scale = _lerp(0.8, 1.2, progress);
      } else if (state == 'connected') {
        final double delay = index * 0.3 / 2.4;
        double t = (animationValue - delay) % 1.0;
        if (t < 0) t += 1.0;
        final double progress = (t <= 0.5) ? (t / 0.5) : ((1.0 - t) / 0.5);
        opacity = _lerp(0.5, 1.0, progress);
        scale = _lerp(0.85, 1.15, progress);
      }

      final double cx = (index == 0 || index == 2)
          ? (inset + halfSpark)
          : (size.width - inset - halfSpark);
      final double cy = (index == 0 || index == 1)
          ? (inset + halfSpark)
          : (size.height - inset - halfSpark);
      final center = Offset(cx, cy);
      final double radius = halfSpark * scale;

      _paint.shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: (0.95 * opacity).clamp(0.0, 1.0)),
          const Color(0xFFE6D7FA)
              .withValues(alpha: (0.65 * opacity).clamp(0.0, 1.0)),
          const Color(0xFFB99BF0)
              .withValues(alpha: (0.25 * opacity).clamp(0.0, 1.0)),
          const Color(0x00B99BF0),
        ],
        stops: _stops,
      ).createShader(Rect.fromCircle(center: center, radius: radius));

      canvas.drawCircle(center, radius, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant CornerSparksPainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.state != state;
}
