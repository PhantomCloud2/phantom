import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 预光栅化为单张 [ui.Image] 的虚线轨道环，旋转时仅作为 GPU 纹理四边形提交，
/// 避免旋转多段描边 `Path` 在每帧退化到 CPU `SoftwarePathRenderer`。
class CachedOrbitRing extends StatefulWidget {
  final double size;
  final Color color;

  const CachedOrbitRing({
    super.key,
    required this.size,
    required this.color,
  });

  @override
  State<CachedOrbitRing> createState() => _CachedOrbitRingState();
}

class _CachedOrbitRingState extends State<CachedOrbitRing> {
  ui.Image? _image;
  double? _cachedLogicalSize;
  double? _cachedDpr;
  Color? _cachedColor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebuildIfNeeded();
  }

  @override
  void didUpdateWidget(covariant CachedOrbitRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.size != widget.size || oldWidget.color != widget.color) {
      _rebuildIfNeeded();
    }
  }

  void _rebuildIfNeeded() {
    final logicalSize = widget.size;
    if (!logicalSize.isFinite || logicalSize <= 0) return;
    final dpr = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0)
        .clamp(1.0, 4.0);
    if (_image != null &&
        _cachedLogicalSize == logicalSize &&
        _cachedDpr == dpr &&
        _cachedColor == widget.color) {
      return;
    }

    final pixelSize = math.max(1, (logicalSize * dpr).ceil());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, pixelSize.toDouble(), pixelSize.toDouble()),
    );
    canvas.scale(dpr, dpr);
    OrbitPainter(color: widget.color).paint(
      canvas,
      Size(logicalSize, logicalSize),
    );
    final picture = recorder.endRecording();
    final newImage = picture.toImageSync(pixelSize, pixelSize);
    picture.dispose();

    _image?.dispose();
    _image = newImage;
    _cachedLogicalSize = logicalSize;
    _cachedDpr = dpr;
    _cachedColor = widget.color;
  }

  @override
  void dispose() {
    _image?.dispose();
    _image = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_image == null) {
      return SizedBox(width: widget.size, height: widget.size);
    }
    return RawImage(
      image: _image,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.low,
    );
  }
}

// ── Dashed Orbit Ring Painter ──────────────────────────────────────────────
class OrbitPainter extends CustomPainter {
  final Color color;
  OrbitPainter({required this.color});

  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  Size? _cachedSize;
  Path? _cachedPath;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (_cachedSize != size || _cachedPath == null) {
      _cachedSize = size;
      final double radius = size.width / 2;
      final rect = Rect.fromCircle(
        center: Offset(radius, radius),
        radius: radius,
      );
      const double dashWidth = 5.0;
      const double dashSpace = 4.0;
      final double perimeter = 2 * math.pi * radius;
      final int dashCount = math.max(
        1,
        (perimeter / (dashWidth + dashSpace)).floor(),
      );
      final double angleStep = 2 * math.pi / dashCount;
      final double dashAngle =
          angleStep * (dashWidth / (dashWidth + dashSpace));

      final path = Path();
      double startAngle = 0.0;
      for (int i = 0; i < dashCount; i++) {
        path.addArc(rect, startAngle, dashAngle);
        startAngle += angleStep;
      }
      _cachedPath = path;
    }

    _paint.color = color;
    canvas.drawPath(_cachedPath!, _paint);
  }

  @override
  bool shouldRepaint(covariant OrbitPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ── Idle Halo Painter (静态无实时 blur，由外层 GPU Transform/Opacity 驱动呼吸) ──
class IdleHaloPainter extends CustomPainter {
  final double scale;
  final double opacity;

  const IdleHaloPainter({this.scale = 1.46, this.opacity = 1.0});

  static final Shader _unitShader = const RadialGradient(
    colors: [
      Color(0x78785AEB), // 0.47
      Color(0x52785AEB), // 0.32
      Color(0x2B8264EB), // 0.17
      Color(0x148C6EEB), // 0.08
      Color(0x068C6EEB), // 0.025
      Color(0x008C6EEB), // 0.0
    ],
    stops: [0.0, 0.24, 0.46, 0.66, 0.84, 1.0],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..shader = _unitShader;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 * scale;
    if (radius <= 0 || opacity <= 0) return;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(radius);
    _paint.color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    canvas.drawCircle(Offset.zero, 1.0, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant IdleHaloPainter oldDelegate) {
    return oldDelegate.scale != scale || oldDelegate.opacity != opacity;
  }
}

// ── Active Halo Painter (静态无实时 blur，由外层 GPU Transform/Opacity 驱动脉冲) ─
class ActiveHaloPainter extends CustomPainter {
  final double scale;
  final double opacity;

  const ActiveHaloPainter({this.scale = 1.24, this.opacity = 1.0});

  static final Shader _unitShader = const RadialGradient(
    colors: [
      Color(0xFF8F7EF8),
      Color(0xB88F7EF8),
      Color(0x4D8F7EF8),
      Color(0x148F7EF8),
      Color(0x008F7EF8),
    ],
    stops: [0.0, 0.28, 0.56, 0.78, 1.0],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..shader = _unitShader;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 * scale;
    if (radius <= 0 || opacity <= 0) return;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(radius);
    _paint.color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    canvas.drawCircle(Offset.zero, 1.0, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ActiveHaloPainter oldDelegate) {
    return oldDelegate.scale != scale || oldDelegate.opacity != opacity;
  }
}

// ── Face Glare (Glass Reflection) Painter ──────────────────────────────────
class FaceGlarePainter extends CustomPainter {
  final bool isDark;

  const FaceGlarePainter({this.isDark = false});

  static final Shader _lightShader = const RadialGradient(
    colors: [Color(0xD9FFFFFF), Color(0x00FFFFFF)],
    stops: [0.0, 0.7],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Shader _darkShader = const RadialGradient(
    colors: [Color(0x38D6C7FF), Color(0x00D6C7FF)],
    stops: [0.0, 0.7],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final double rx = size.width * 0.23;
    final double ry = size.height * 0.16;
    if (rx <= 0 || ry <= 0) return;

    final cx = size.width * 0.14 + rx;
    final cy = size.height * 0.08 + ry;

    _paint.shader = isDark ? _darkShader : _lightShader;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-18 * math.pi / 180);
    canvas.scale(rx, ry);
    canvas.drawCircle(Offset.zero, 1.0, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FaceGlarePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

// ── Face Glow (Connecting Glow) Painter ────────────────────────────────────
class FaceGlowPainter extends CustomPainter {
  final ValueListenable<double> clock;

  FaceGlowPainter({required this.clock}) : super(repaint: clock);

  static final Shader _unitShader = const RadialGradient(
    colors: [Color(0xFFCBBBF7), Color(0x00CBBBF7)],
    stops: [0.0, 0.85],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..shader = _unitShader;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    if (radius <= 0) return;
    final v = (clock.value / 1.1) % 1.0;
    final progress = 1.0 - (2 * v - 1).abs();
    final opacity = 0.15 + 0.25 * progress;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(radius);
    _paint.color = Color.fromRGBO(255, 255, 255, opacity);
    canvas.drawCircle(Offset.zero, 1.0, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FaceGlowPainter oldDelegate) =>
      oldDelegate.clock != clock;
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
  final ValueListenable<double> clock;

  BouncingDotsPainter({required this.clock}) : super(repaint: clock);

  static final Paint _paint = Paint()..style = PaintingStyle.fill;

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final double val = (clock.value / 1.1) % 1.0;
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
      oldDelegate.clock != clock;
}

// ── Corner Sparks Painter (合并四角星芒至单画布，复用单位圆 Shader 零分配) ─────
class CornerSparksPainter extends CustomPainter {
  final ValueListenable<double>? clock;
  final String state;

  CornerSparksPainter({required this.clock, required this.state})
      : super(repaint: state == 'idle' ? null : clock);

  static final Shader _unitSparkShader = const RadialGradient(
    colors: [
      Color(0xF2FFFFFF), // 0.95
      Color(0xA6E6D7FA), // 0.65
      Color(0x40B99BF0), // 0.25
      Color(0x00B99BF0), // 0.0
    ],
    stops: [0.0, 0.3, 0.62, 1.0],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..shader = _unitSparkShader;

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final double parentSize = size.width;
    final double inset = parentSize * 0.12;
    final double sparkSize = parentSize * 0.10;
    final double halfSpark = sparkSize / 2;
    final double sec = clock?.value ?? 0.0;

    for (int index = 0; index < 4; index++) {
      double opacity = 0.72;
      double scale = 1.0;

      if (state == 'connecting') {
        final double val = (sec / 1.1) % 1.0;
        final double delay = index * 0.18 / 1.1;
        double t = (val - delay) % 1.0;
        if (t < 0) t += 1.0;
        final double progress = (t <= 0.5) ? (t / 0.5) : ((1.0 - t) / 0.5);
        opacity = _lerp(0.4, 1.0, progress);
        scale = _lerp(0.8, 1.2, progress);
      } else if (state == 'connected') {
        final double val = (sec / 2.4) % 1.0;
        final double delay = index * 0.3 / 2.4;
        double t = (val - delay) % 1.0;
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
      final double radius = halfSpark * scale * 1.12;

      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(radius);
      _paint.color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
      canvas.drawCircle(Offset.zero, 1.0, _paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CornerSparksPainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.state != state;
}
