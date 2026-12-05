import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';
import 'package:phantom/view/shared/widgets/user_avatar.dart';

// =============================================================================
// 「我的」页动效绘制器（对齐 用户中心.html 的 @keyframes：rot / tw2 / gl / edge /
// flow / sp / sweep）。所有绘制器共用一个以「秒」为单位的时钟 [ValueListenable]，
// 通过 `repaint:` 驱动，仅重绘自身（外层各自包 RepaintBoundary），不触发 Widget 重建。
// =============================================================================

/// 对应 CSS `animation-delay` 为正值时的相位：延迟结束前不播放（保持静态样式）。
double _phase(double t, double period, double delay) {
  return ((t - delay) % period) / period;
}

double _easeInOut(double x) => Curves.easeInOut.transform(x.clamp(0.0, 1.0));

/// `tw2`：0%,100% → 0.15 透明度 / 0.4 缩放；50% → 1。返回 0~1。
double twinkleValue(double t, {double delay = 0}) {
  if (t < delay) return 1;
  final p = _phase(t, 2.6, delay);
  return p < 0.5 ? _easeInOut(p / 0.5) : 1 - _easeInOut((p - 0.5) / 0.5);
}

/// 单位半径四角星芒（使用正交椭圆 + 核心圆点走 GPU OvalOp，避免 SoftwarePathRenderer）
const Rect _starH = Rect.fromLTWH(-1.0, -0.22, 2.0, 0.44);
const Rect _starV = Rect.fromLTWH(-0.22, -1.0, 0.44, 2.0);

void _drawUnitStar(Canvas canvas, Paint paint) {
  canvas.drawOval(_starH, paint);
  canvas.drawOval(_starV, paint);
  canvas.drawCircle(Offset.zero, 0.26, paint);
}

void _drawStar(
  Canvas canvas,
  Offset c,
  double r,
  double v,
  Paint paint, {
  Color color = Colors.white,
}) {
  final rr = r * (0.4 + 0.6 * v);
  paint.color = color.withValues(alpha: 0.15 + 0.85 * v);
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.scale(rr);
  _drawUnitStar(canvas, paint);
  canvas.restore();
}

/// 皇冠底座宝石闪耀星芒（`@keyframes fs2`：2.4s 周期，0~68% 隐去，84% 放大至 1.6× 并旋转 45°）。
double _flashStarValue(double t, double delay) {
  if (t < delay) return 0;
  final p = _phase(t, 2.4, delay);
  if (p < 0.68) return 0;
  if (p < 0.84) return _easeInOut((p - 0.68) / 0.16);
  return 1 - _easeInOut((p - 0.84) / 0.16);
}

// -----------------------------------------------------------------------------
// 头像外环与挂件特效（对齐 头像特效+信息布局.html 的 .cr / .cr2 / .hl / .pd）：
//  - [AvatarHaloPainter]：静态外环发光底影、.cr2 细白环、.hl 静态高光弧（缓存）
//  - [AvatarHaloFxPainter]：.cr 7s 旋转幻彩流光环（逐帧）
//  - [AvatarPendantFxPainter]：.pd（8s 旋转轨道弧+彗星圆点、6 颗闪烁星芒、3 颗上升气泡）
// 均使用 128×128 viewBox 坐标（inset: -22px，中心 64,64）。
// -----------------------------------------------------------------------------
class AvatarHaloPainter extends CustomPainter {
  const AvatarHaloPainter();

  // .cr/.hl 位于 inset:-6px（96×96 → 半径 48），mask 带宽 4.2px → 中心半径 45.9
  static const double _ringRadius = 45.9;
  static const double _ringStroke = 4.2;

  static final Paint _crGlow = Paint()
    ..color = const Color(0xD99673FF) // rgba(150,115,255,.85)
    ..style = PaintingStyle.stroke
    ..strokeWidth = _ringStroke
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);

  // .cr2：inset:-2.4px（半径 44.4），0.8px 外扩阴影 → 半径 44.8
  static final Paint _cr2Paint = Paint()
    ..color = const Color(0xE6FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;

  // .hl：from 285deg（CSS 12 点起算 285° = Flutter 3 点起算 195°）
  static final Rect _ringRect = Rect.fromCircle(
    center: const Offset(64, 64),
    radius: _ringRadius,
  );
  static final Shader _hlShader = SweepGradient(
    colors: const [
      Color(0x00FFFFFF),
      Color(0xFFFFFFFF),
      Color(0x00FFFFFF),
      Color(0x00FFFFFF),
      Color(0xB3FFFFFF),
      Color(0x00FFFFFF),
      Color(0x00FFFFFF),
    ],
    stops: const [0.0, 0.06, 0.15, 0.50, 0.56, 0.62, 1.0],
    transform: const GradientRotation(285 * math.pi / 180 - math.pi / 2),
  ).createShader(_ringRect);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 128);
    const c = Offset(64, 64);

    // .cr 外围紫光晕（静态同色扩散，避免逐帧模糊）
    canvas.drawCircle(c, _ringRadius, _crGlow);

    // .cr2 贴合头像外侧的白亮细线
    canvas.drawCircle(c, 44.8, _cr2Paint);

    // .hl 顶部与右下高光弧 + 柔和辉光
    canvas.drawCircle(
      c,
      _ringRadius,
      Paint()
        ..shader = _hlShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ringStroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.drawCircle(
      c,
      _ringRadius,
      Paint()
        ..shader = _hlShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ringStroke,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarHaloPainter old) => false;
}

class AvatarHaloFxPainter extends CustomPainter {
  final ValueListenable<double> clock;

  AvatarHaloFxPainter(this.clock) : super(repaint: clock);

  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = AvatarHaloPainter._ringStroke
    ..shader = const SweepGradient(
      colors: [
        Color(0xFFFFFFFF),
        Color(0xFFC9B8FF),
        Color(0xFF9D84FB),
        Color(0xFFB9C8FF),
        Color(0xFFFFFFFF),
        Color(0xFFD6C6FF),
        Color(0xFFA68BFF),
        Color(0xFF8B6CF6),
        Color(0xFFE8DEFF),
        Color(0xFFFFFFFF),
      ],
      stops: [0.0, 0.14, 0.28, 0.40, 0.50, 0.62, 0.76, 0.86, 0.94, 1.0],
      transform: GradientRotation(-math.pi / 2),
    ).createShader(
      Rect.fromCircle(
        center: Offset.zero,
        radius: AvatarHaloPainter._ringRadius,
      ),
    );

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    canvas.save();
    canvas.scale(size.width / 128);

    // .cr：7s 匀速旋转幻彩环（直接旋转画布复用静态 Shader）
    canvas.translate(64, 64);
    canvas.rotate(_phase(t, 7.0, 0) * 2 * math.pi);
    canvas.drawCircle(Offset.zero, AvatarHaloPainter._ringRadius, _ringPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarHaloFxPainter old) => old.clock != clock;
}

class AvatarPendantFxPainter extends CustomPainter {
  final ValueListenable<double> clock;

  AvatarPendantFxPainter(this.clock) : super(repaint: clock);

  // 周长 2π·57 ≈ 358.14：淡弧(70) + 亮弧(34，偏移 36) + 末端彗星点(83.1, 117.7)
  static final Rect _orbRect = Rect.fromCircle(center: Offset.zero, radius: 57);
  static final Paint _orbFaint = Paint()
    ..color = const Color(0x47FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.2;
  static final Paint _orbBright = Paint()
    ..color = const Color(0xB3FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.4;
  static const Offset _cometTip = Offset(83.1 - 64, 117.7 - 64);

  // 静态径向渐变替代 MaskFilter.blur(2.5)，避免每帧离屏高斯模糊
  static final Paint _orbDotGlow = Paint()
    ..shader = const RadialGradient(
      colors: [
        Color(0xD9FFFFFF),
        Color(0x66FFFFFF),
        Color(0x00FFFFFF),
      ],
      stops: [0.0, 0.45, 1.0],
    ).createShader(Rect.fromCircle(center: _cometTip, radius: 5.2));
  static final Paint _orbDot = Paint()..color = Colors.white;

  static const _stars = [
    (Offset(94, 116), 0.9, 0.0, Color(0xFFFFFFFF)),
    (Offset(29, 113), 0.7, 0.9, Color(0xFFE6DCFF)),
    (Offset(8, 44), 1.0, 1.6, Color(0xFFFFFFFF)),
    (Offset(34, 11), 0.6, 0.5, Color(0xFFE6DCFF)),
    (Offset(122, 74), 0.7, 1.2, Color(0xFFFFFFFF)),
    (Offset(118, 30), 0.5, 2.0, Color(0xFFE6DCFF)),
  ];

  static const _bubbles = [
    (Offset(22, 96), 1.8, 0.0, Color(0xFFFFFFFF)),
    (Offset(108, 100), 1.4, 1.1, Color(0xFFE6DCFF)),
    (Offset(14, 70), 1.2, 2.2, Color(0xFFFFFFFF)),
  ];

  final Paint _fxPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    canvas.save();
    canvas.scale(size.width / 128);

    // 1. .orb：8s 旋转轨道弧与亮头圆点
    canvas.save();
    canvas.translate(64, 64);
    canvas.rotate(_phase(t, 8.0, 0) * 2 * math.pi);
    canvas.drawArc(_orbRect, 0, 70 / 57, false, _orbFaint);
    canvas.drawArc(_orbRect, 36 / 57, 34 / 57, false, _orbBright);
    canvas.drawCircle(_cometTip, 5.2, _orbDotGlow);
    canvas.drawCircle(_cometTip, 2.4, _orbDot);
    canvas.restore();

    // 2. 6 颗错相闪烁星芒 (.tw)
    for (final s in _stars) {
      _drawStar(
        canvas,
        s.$1,
        6 * s.$2,
        twinkleValue(t, delay: s.$3),
        _fxPaint,
        color: s.$4,
      );
    }

    // 3. 3 颗漂浮上升气泡 (.bub，@keyframes fl 3.4s)
    for (final b in _bubbles) {
      if (t < b.$3) continue;
      final p = _phase(t, 3.4, b.$3);
      final e = _easeInOut(p);
      final dy = 4.0 - 16.0 * e;
      final alpha = p < 0.3
          ? 0.9 * _easeInOut(p / 0.3)
          : 0.9 * (1 - _easeInOut((p - 0.3) / 0.7));
      if (alpha <= 0.01) continue;
      _fxPaint.color = b.$4.withValues(alpha: alpha);
      canvas.drawCircle(b.$1.translate(0, dy), b.$2, _fxPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarPendantFxPainter old) => old.clock != clock;
}

// -----------------------------------------------------------------------------
// 王冠（.crown）。拆成两层，使用 HTML 的 84×84 viewBox 坐标（围绕中心旋转 40° 并偏移）：
//  - [AvatarCrownPainter]：静态弧底冠身（含投影、宝石，由 RepaintBoundary 缓存）
//  - [AvatarCrownFxPainter]：3.2s 斜向扫光(.glint) + 3 颗底座宝石闪耀(.fs) + 3 颗星芒（逐帧）
// -----------------------------------------------------------------------------
final Path _crownPath = Path()
  ..moveTo(6, 28.2)
  ..lineTo(4, 14.5)
  ..lineTo(13, 19.5)
  ..lineTo(20, 10.5)
  ..lineTo(27, 19.5)
  ..lineTo(36, 14.5)
  ..lineTo(34, 28.2)
  ..arcToPoint(
    const Offset(6, 28.2),
    radius: const Radius.circular(54.5),
    largeArc: false,
    clockwise: false,
  )
  ..close();

final Path _crownBase = Path()
  ..moveTo(5, 34.5)
  ..arcToPoint(
    const Offset(35, 34.5),
    radius: const Radius.circular(48.5),
    largeArc: false,
    clockwise: true,
  )
  ..lineTo(34.6, 28.6)
  ..arcToPoint(
    const Offset(5.4, 28.6),
    radius: const Radius.circular(54.5),
    largeArc: false,
    clockwise: false,
  )
  ..close();

final Path _crownHighlight = Path()
  ..moveTo(6.5, 29.2)
  ..arcToPoint(
    const Offset(33.5, 29.2),
    radius: const Radius.circular(53.5),
    largeArc: false,
    clockwise: true,
  );

void _applyCrownTransform(Canvas canvas) {
  canvas.translate(42, 42);
  canvas.rotate(40 * math.pi / 180);
  canvas.translate(-42, -42);
  canvas.translate(22, -38.5);
}

class AvatarCrownPainter extends CustomPainter {
  const AvatarCrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 84);

    // drop-shadow(0 3px 4px rgba(80,40,190,.35))（屏幕垂直方向投影）
    final shadow = Paint()
      ..color = const Color.fromRGBO(80, 40, 190, 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    canvas.save();
    canvas.translate(0, 3);
    _applyCrownTransform(canvas);
    canvas.drawPath(_crownPath, shadow);
    canvas.drawPath(_crownBase, shadow);
    canvas.restore();

    // 冠身旋转变换：rotate(40 42 42) translate(22 -38.5)
    _applyCrownTransform(canvas);

    // 白色外描边
    final white = Paint()..color = Colors.white;
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_crownPath, white);
    canvas.drawPath(_crownPath, outline..strokeWidth = 6);
    canvas.drawPath(_crownBase, white);
    canvas.drawPath(_crownBase, outline..strokeWidth = 3);

    // 渐变冠身
    final shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFF4EEFF), Color(0xFFC3AEFD), Color(0xFF8F6CF8)],
      stops: [0.0, 0.5, 1.0],
    ).createShader(_crownPath.getBounds());
    canvas.drawPath(_crownPath, Paint()..shader = shader);
    canvas.drawPath(
      _crownPath,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2,
    );

    // 弧形底座 + 顶部高光弧线
    canvas.drawPath(_crownBase, Paint()..color = const Color(0xFF7C5CF5));
    canvas.drawPath(
      _crownBase,
      Paint()
        ..color = const Color(0xFF7C5CF5)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1,
    );
    canvas.drawPath(
      _crownHighlight,
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6,
    );

    // 顶部三颗珍珠
    final jewelStroke = Paint()
      ..color = const Color(0xFFB79CFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final j in const [
      (Offset(4, 13.5), 2.4),
      (Offset(20, 9.5), 2.6),
      (Offset(36, 13.5), 2.4),
    ]) {
      canvas.drawCircle(j.$1, j.$2, white);
      canvas.drawCircle(j.$1, j.$2, jewelStroke);
    }

    // 底座三颗紫晶宝石 (.dt)
    final dtGlow = Paint()
      ..color = const Color(0xF2FFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    for (final c in const [
      Offset(13, 31.4),
      Offset(20, 30.9),
      Offset(27, 31.4),
    ]) {
      canvas.drawCircle(c, 1.7, dtGlow);
      canvas.drawCircle(
        c,
        1.7,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.2, -0.3),
            radius: 0.75,
            colors: [Colors.white, Color(0xFFD4C4FF), Color(0xFF8F6CF8)],
            stops: [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: 1.7)),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarCrownPainter old) => false;
}

/// 统一 -20° 水平斜切矩阵（王冠扫光与快捷卡片扫光共用）
final Float64List _skewX20 =
    (Matrix4.identity()..setEntry(0, 1, math.tan(-20 * math.pi / 180)))
        .storage;

class AvatarCrownFxPainter extends CustomPainter {
  final ValueListenable<double> clock;

  AvatarCrownFxPainter(this.clock) : super(repaint: clock);

  /// 扫光裁剪区域（冠身 ∪ 底座），只构造一次
  static final Path _clip = Path.combine(
    PathOperation.union,
    _crownPath,
    _crownBase,
  );
  static final Paint _glint = Paint()..color = const Color(0xE6FFFFFF);
  final Paint _fxPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    canvas.save();
    canvas.scale(size.width / 84);
    _applyCrownTransform(canvas);

    // .glint：gl 3.2s，0~55% 处于冠身外侧不可见区间，跳过 clipPath 与绘制以减少开销
    final p = _phase(t, 3.2, 0);
    if (p >= 0.55) {
      final dx = -8.0 + 60.0 * _easeInOut((p - 0.55) / 0.45);
      canvas.save();
      canvas.clipPath(_clip);
      canvas.transform(_skewX20);
      canvas.drawRect(Rect.fromLTWH(-4 + dx, 0, 7, 36), _glint);
      canvas.restore();
    }

    // 底座三颗宝石闪耀星芒 (.fs：0s, 0.8s, 1.6s)
    for (final gem in const [
      (Offset(13, 31.4), 0.0),
      (Offset(20, 30.9), 0.8),
      (Offset(27, 31.4), 1.6),
    ]) {
      final fv = _flashStarValue(t, gem.$2);
      if (fv <= 0.01) continue;
      _fxPaint.color = Colors.white.withValues(alpha: fv);
      canvas.save();
      canvas.translate(gem.$1.dx, gem.$1.dy);
      canvas.rotate(fv * math.pi / 4);
      canvas.scale(fv * 1.6 * 5.5);
      _drawUnitStar(canvas, _fxPaint);
      canvas.restore();
    }

    // 王冠周围三颗闪烁星芒
    _drawStar(canvas, const Offset(39, 6.5), 6, twinkleValue(t), _fxPaint);
    _drawStar(
      canvas,
      const Offset(-1, 20),
      6 * 0.7,
      twinkleValue(t, delay: 0.65),
      _fxPaint,
    );
    _drawStar(
      canvas,
      const Offset(20, 0.5),
      6 * 0.6,
      twinkleValue(t, delay: 1.3),
      _fxPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarCrownFxPainter old) => old.clock != clock;
}

// -----------------------------------------------------------------------------
// 套餐卡片流光描边（.plan::before：conic-gradient + 5s 旋转 --ang）
// -----------------------------------------------------------------------------
class PlanEdgePainter extends CustomPainter {
  final ValueListenable<double> clock;
  final double radius;
  final double strokeWidth;
  final bool isDark;

  PlanEdgePainter(
    this.clock, {
    this.radius = 20,
    this.strokeWidth = 1.6,
    this.isDark = false,
  }) : super(repaint: clock);

  static const Color _base = Color(0x2EA78BFA);
  static const List<Color> _lightColors = [
    _base,
    _base,
    Color(0xFFC9B8FF),
    Color(0xFF7C5CF5),
    Colors.white,
    _base,
  ];
  static const Color _darkBase = Color(0x24A78BFA);
  static const List<Color> _darkColors = [
    _darkBase,
    _darkBase,
    Color(0xFFA78BFF),
    Color(0xFF7C5CF5),
    Color(0xFFE0D4FF),
    _darkBase,
  ];
  static const List<double> _stops = [0, 0.55, 0.72, 0.86, 0.93, 1];

  final Paint _edgePaint = Paint()..style = PaintingStyle.stroke;
  Size? _cachedSize;
  Rect? _cachedRect;
  RRect? _cachedRRect;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (_cachedSize != size || _cachedRect == null || _cachedRRect == null) {
      _cachedSize = size;
      _cachedRect = Offset.zero & size;
      _cachedRRect = RRect.fromRectAndRadius(
        _cachedRect!.deflate(strokeWidth / 2),
        Radius.circular(radius - strokeWidth / 2),
      );
      _edgePaint.strokeWidth = strokeWidth;
    }

    final ang = _phase(clock.value, 5, 0) * 2 * math.pi;
    _edgePaint.shader = SweepGradient(
      colors: isDark ? _darkColors : _lightColors,
      stops: _stops,
      // CSS conic 起点在 12 点方向，Flutter SweepGradient 在 3 点方向
      transform: GradientRotation(ang - math.pi / 2),
    ).createShader(_cachedRect!);
    canvas.drawRRect(_cachedRRect!, _edgePaint);
  }

  @override
  bool shouldRepaint(covariant PlanEdgePainter old) =>
      old.clock != clock ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.isDark != isDark;
}

// -----------------------------------------------------------------------------
// 快捷卡片（.quick .q）：水印图标 + 渐变描边 + 4.5s 斜向扫光
// -----------------------------------------------------------------------------
enum QuickWatermark { calendar, share }

class QuickCardStyle {
  final Color c1;
  final Color c2;
  final double sweepDelay;
  final QuickWatermark watermark;
  final Color watermarkColor;

  const QuickCardStyle({
    required this.c1,
    required this.c2,
    required this.sweepDelay,
    required this.watermark,
    required this.watermarkColor,
  });
}

/// 静态层：135° 渐变描边(1.5px) + 水印（.wm：60×60，right:34 top:-10，旋转 12°，描边透明度 .2）
class QuickCardBackdropPainter extends CustomPainter {
  final QuickCardStyle style;
  final double radius;

  const QuickCardBackdropPainter(this.style, {this.radius = 18});

  static final RRect _calendarBody = RRect.fromRectAndRadius(
    const Rect.fromLTWH(3.5, 4.5, 17, 16),
    const Radius.circular(3.5),
  );
  static final Path _calendarLines = Path()
    ..moveTo(8, 3)
    ..lineTo(8, 6)
    ..moveTo(16, 3)
    ..lineTo(16, 6)
    ..moveTo(3.5, 10)
    ..lineTo(20.5, 10)
    ..moveTo(9, 15)
    ..lineTo(11, 17)
    ..lineTo(15, 13);
  static final Path _shareLines = Path()
    ..moveTo(8.2, 10.8)
    ..lineTo(15.8, 7.2)
    ..moveTo(8.2, 13.2)
    ..lineTo(15.8, 16.8);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // 渐变描边 1.5px：135° 对角渐变（等价于居中正方形边长 (w + h) / 2），中段保留半透明着色避免边缘视觉断裂
    final span = (size.width + size.height) / 2;
    canvas.drawRRect(
      rrect.deflate(0.75),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            style.c1,
            style.c1.withValues(alpha: 0.35),
            style.c2,
            style.c1,
          ],
          stops: const [0.0, 0.45, 0.75, 1.0],
        ).createShader(
          Rect.fromCenter(center: rect.center, width: span, height: span),
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    canvas.save();
    canvas.clipRRect(rrect);
    final origin = Offset(size.width - 34 - 60, -10);
    canvas.translate(origin.dx + 30, origin.dy + 30);
    canvas.rotate(12 * math.pi / 180);
    canvas.scale(60 / 24);
    canvas.translate(-12, -12);

    final p = Paint()
      ..color = style.watermarkColor.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.5;
    if (style.watermark == QuickWatermark.calendar) {
      canvas.drawRRect(_calendarBody, p);
      canvas.drawPath(_calendarLines, p);
    } else {
      for (final c in const [Offset(6, 12), Offset(18, 6), Offset(18, 18)]) {
        canvas.drawCircle(c, 2.5, p);
      }
      canvas.drawPath(_shareLines, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QuickCardBackdropPainter old) =>
      old.style != style || old.radius != radius;
}

/// 动态层：仅扫光（sweep 4.5s）；描边与水印见 [QuickCardBackdropPainter]
class QuickCardFxPainter extends CustomPainter {
  final ValueListenable<double> clock;
  final QuickCardStyle style;
  final double radius;

  QuickCardFxPainter(this.clock, this.style, {this.radius = 18})
    : super(repaint: clock);

  static const _sweepGradient = LinearGradient(
    colors: [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)],
  );

  final Paint _bandPaint = Paint();
  Size? _cachedSize;
  RRect? _cachedClip;
  Rect? _cachedBand;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // sweep 4.5s：0~55% 静止在 -60%，之后缓动扫到 130%
    final t = clock.value;
    final p = t < style.sweepDelay ? 0.0 : _phase(t, 4.5, style.sweepDelay);
    if (p < 0.55) return;
    final e = _easeInOut((p - 0.55) / 0.45);
    final bandW = size.width * 0.36;
    final left = -0.6 * size.width + e * 1.9 * size.width;
    if (left > size.width + bandW || left + bandW < -bandW) return;

    if (_cachedSize != size) {
      _cachedSize = size;
      _cachedClip = RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(radius),
      );
      _cachedBand = Rect.fromCenter(
        center: Offset.zero,
        width: bandW,
        height: size.height,
      );
      _bandPaint.shader = _sweepGradient.createShader(_cachedBand!);
    }

    canvas.save();
    canvas.clipRRect(_cachedClip!);
    canvas.translate(left + bandW / 2, size.height / 2);
    canvas.transform(_skewX20);
    canvas.drawRect(_cachedBand!, _bandPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QuickCardFxPainter old) =>
      old.clock != clock || old.style != style || old.radius != radius;
}

// -----------------------------------------------------------------------------
// 到期时间胶囊指示点（动态外放着火 / 呼吸扩散光环 + 到期变红）
// -----------------------------------------------------------------------------
enum ExpireDotStatus {
  /// 正常有效：翡翠绿动态外放着火 / 呼吸扩散光环
  active,

  /// 已到期：绯红动态外放着火 / 呼吸扩散光环
  expired,

  /// 未登录 / 离线 / 未购买：柔和中性微光
  inactive,
}

class _ExpireDotPalette {
  final Color primary;
  final Color highlight;
  final Color glow;
  final Color spark;
  final bool isDynamic;

  const _ExpireDotPalette({
    required this.primary,
    required this.highlight,
    required this.glow,
    required this.spark,
    required this.isDynamic,
  });

  static const active = _ExpireDotPalette(
    primary: Color(0xFF10B981),
    highlight: Color(0xFFA7F3D0),
    glow: Color(0xFF34D399),
    spark: Color(0xFFD1FAE5),
    isDynamic: true,
  );

  static const expired = _ExpireDotPalette(
    primary: Color(0xFFEF4444),
    highlight: Color(0xFFFECDD3),
    glow: Color(0xFFF43F5E),
    spark: Color(0xFFFFE4E6),
    isDynamic: true,
  );

  static const inactive = _ExpireDotPalette(
    primary: Color(0xFF94A3B8),
    highlight: Color(0xFFE2E8F0),
    glow: Color(0xFF94A3B8),
    spark: Color(0xFFF1F5F9),
    isDynamic: false,
  );

  static _ExpireDotPalette of(ExpireDotStatus status) => switch (status) {
        ExpireDotStatus.active => active,
        ExpireDotStatus.expired => expired,
        ExpireDotStatus.inactive => inactive,
      };
}

class ExpireDotFxPainter extends CustomPainter {
  final ValueListenable<double>? clock;
  final ExpireDotStatus status;
  final bool isDark;

  ExpireDotFxPainter({
    required ValueListenable<double>? clock,
    required this.status,
    this.isDark = false,
  }) : clock = (status == ExpireDotStatus.inactive || isDark) ? null : clock,
       super(
         repaint: (status == ExpireDotStatus.inactive || isDark) ? null : clock,
       );

  static const double _coreRadius = 3.2;
  static const List<double> _waveStops = [0.0, 0.65, 1.0];
  static const List<double> _auraStops = [0.0, 0.5, 1.0];
  static const List<double> _coreStops = [0.0, 1.0];
  static final Rect _unitRect = Rect.fromCircle(
    center: Offset.zero,
    radius: 1.0,
  );
  static final Paint _specularPaint = Paint()..color = const Color(0xD9FFFFFF);

  // 按状态缓存静态单位圆 Shader，零帧内 createShader 分配
  static final Shader _activeWaveShader = RadialGradient(
    colors: [
      _ExpireDotPalette.active.glow.withValues(alpha: 0.32),
      _ExpireDotPalette.active.glow.withValues(alpha: 0.12),
      _ExpireDotPalette.active.glow.withValues(alpha: 0.0),
    ],
    stops: _waveStops,
  ).createShader(_unitRect);

  static final Shader _expiredWaveShader = RadialGradient(
    colors: [
      _ExpireDotPalette.expired.glow.withValues(alpha: 0.32),
      _ExpireDotPalette.expired.glow.withValues(alpha: 0.12),
      _ExpireDotPalette.expired.glow.withValues(alpha: 0.0),
    ],
    stops: _waveStops,
  ).createShader(_unitRect);

  static final Shader _activeAuraShader = RadialGradient(
    colors: [
      _ExpireDotPalette.active.highlight.withValues(alpha: 0.85),
      _ExpireDotPalette.active.primary.withValues(alpha: 0.45),
      _ExpireDotPalette.active.primary.withValues(alpha: 0.0),
    ],
    stops: _auraStops,
  ).createShader(_unitRect);

  static final Shader _expiredAuraShader = RadialGradient(
    colors: [
      _ExpireDotPalette.expired.highlight.withValues(alpha: 0.85),
      _ExpireDotPalette.expired.primary.withValues(alpha: 0.45),
      _ExpireDotPalette.expired.primary.withValues(alpha: 0.0),
    ],
    stops: _auraStops,
  ).createShader(_unitRect);

  static final Shader _inactiveAuraShader = RadialGradient(
    colors: [
      _ExpireDotPalette.inactive.primary.withValues(alpha: 0.35),
      _ExpireDotPalette.inactive.primary.withValues(alpha: 0.0),
    ],
    stops: _coreStops,
  ).createShader(_unitRect);

  final Paint _washPaint = Paint();
  final Paint _ringPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _auraPaint = Paint();
  final Paint _flarePaint = Paint();
  final Paint _corePaint = Paint();
  final Path _flarePath = Path();

  Offset? _cachedCenter;
  ExpireDotStatus? _cachedStatus;

  void _paintWave(
    Canvas canvas,
    Offset c,
    Color glowColor,
    Shader waveShader,
    double p,
  ) {
    final curved = Curves.easeOutCubic.transform(p);
    final r = _coreRadius + curved * 8.8; // 3.2 -> 12.0
    final waveAlpha = (1.0 - curved) * 0.65;
    if (waveAlpha <= 0.01) return;

    // 外放柔和辐射光芒（复用单位圆 Shader + 画布缩放）
    _washPaint
      ..shader = waveShader
      ..color = Color.fromRGBO(255, 255, 255, waveAlpha.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(r);
    canvas.drawCircle(Offset.zero, 1.0, _washPaint);
    canvas.restore();

    // 外放波前描边
    _ringPaint
      ..color = glowColor.withValues(alpha: waveAlpha)
      ..strokeWidth = 1.3 * (1.0 - curved * 0.55);
    canvas.drawCircle(c, r, _ringPaint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final palette = _ExpireDotPalette.of(status);

    if (palette.isDynamic && !isDark) {
      final t = clock?.value ?? 0.0;
      final waveShader = status == ExpireDotStatus.expired
          ? _expiredWaveShader
          : _activeWaveShader;
      final auraShader = status == ExpireDotStatus.expired
          ? _expiredAuraShader
          : _activeAuraShader;

      // 1. 动态外放火焰脉冲光环（双波段错相外放扩散）
      const period = 2.0;
      _paintWave(canvas, c, palette.glow, waveShader, (t % period) / period);
      _paintWave(
        canvas,
        c,
        palette.glow,
        waveShader,
        ((t + 1.0) % period) / period,
      );

      // 2. 着火/呼吸微颤动光晕（复用单位圆 Shader + 画布缩放）
      final breath = 0.5 + 0.5 * math.sin(t * math.pi * 2 / 1.6);
      final flicker = 0.88 + 0.12 * math.sin(t * 8.3) * math.cos(t * 12.7);
      final auraRadius = 4.2 + 2.4 * breath;
      final auraAlpha = ((0.55 + 0.35 * breath) * flicker).clamp(0.0, 1.0);

      _auraPaint
        ..shader = auraShader
        ..color = Color.fromRGBO(255, 255, 255, auraAlpha);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(auraRadius);
      canvas.drawCircle(Offset.zero, 1.0, _auraPaint);
      canvas.restore();

      // 3. 微型火焰星芒/焰心（微小四角菱形柔和星芒）
      final coronaRadius = 3.6 + 1.2 * flicker;
      _flarePath
        ..reset()
        ..moveTo(c.dx, c.dy - coronaRadius)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + coronaRadius, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + coronaRadius)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - coronaRadius, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - coronaRadius)
        ..close();
      _flarePaint.color = palette.spark.withValues(alpha: 0.45 * flicker);
      canvas.drawPath(_flarePath, _flarePaint);
    } else if (!isDark) {
      // 静态底色柔光（复用静态单位圆 Shader）
      _auraPaint
        ..shader = _inactiveAuraShader
        ..color = Colors.white;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(5.5);
      canvas.drawCircle(Offset.zero, 1.0, _auraPaint);
      canvas.restore();
    }

    // 4. 实体核心圆点（宝石级径向立体渐变，按尺寸与状态缓存 Shader）
    if (_cachedCenter != c || _cachedStatus != status) {
      _cachedCenter = c;
      _cachedStatus = status;
      _corePaint.shader = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        radius: 0.9,
        colors: [palette.highlight, palette.primary],
        stops: _coreStops,
      ).createShader(Rect.fromCircle(center: c, radius: _coreRadius));
    }
    canvas.drawCircle(c, _coreRadius, _corePaint);

    // 5. 顶角高光点
    canvas.drawCircle(
      Offset(c.dx - 0.9, c.dy - 0.9),
      0.85,
      _specularPaint,
    );
  }

  @override
  bool shouldRepaint(covariant ExpireDotFxPainter old) =>
      old.clock != clock || old.status != status || old.isDark != isDark;
}

// -----------------------------------------------------------------------------
// 复用型流光头像组件（桌面端侧边栏 40px 无王冠 & 个人中心 84px 带王冠统一收口）
// -----------------------------------------------------------------------------
class NanoAvatarHalo extends StatefulWidget {
  final String? avatarUrl;
  final String? seed;
  final double avatarSize;
  final bool showCrown;

  /// 可选外部共享时钟；若为 null 则由组件内部维护按 [targetFps] 节流的时钟。
  final ValueListenable<double>? clock;
  final int targetFps;

  const NanoAvatarHalo({
    super.key,
    required this.avatarUrl,
    required this.seed,
    this.avatarSize = 84.0,
    this.showCrown = true,
    this.clock,
    this.targetFps = 20,
  });

  @override
  State<NanoAvatarHalo> createState() => _NanoAvatarHaloState();
}

class _NanoAvatarHaloState extends State<NanoAvatarHalo> {
  NanoThrottledClock? _ownedClock;
  late AvatarHaloFxPainter _haloFxPainter;
  late AvatarPendantFxPainter _pendantFxPainter;
  AvatarCrownFxPainter? _crownFxPainter;
  bool _isDark = false;

  ValueListenable<double> get _effectiveClock =>
      widget.clock ?? _ownedClock!.listenable;

  @override
  void initState() {
    super.initState();
    if (widget.clock == null) {
      _ownedClock = NanoThrottledClock(targetFps: widget.targetFps);
    }
    _initPainters();
  }

  void _initPainters() {
    final c = _effectiveClock;
    _haloFxPainter = AvatarHaloFxPainter(c);
    _pendantFxPainter = AvatarPendantFxPainter(c);
    _crownFxPainter = widget.showCrown ? AvatarCrownFxPainter(c) : null;
  }

  bool get _shouldAnimateOwnedClock =>
      !_isDark &&
      !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isDark = NanoPalette.of(context).isDark;
    _ownedClock?.setEnabled(_shouldAnimateOwnedClock);
  }

  @override
  void didUpdateWidget(covariant NanoAvatarHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock) {
      if (widget.clock == null && _ownedClock == null) {
        _ownedClock = NanoThrottledClock(targetFps: widget.targetFps)
          ..setEnabled(_shouldAnimateOwnedClock);
      } else if (widget.clock != null && _ownedClock != null) {
        _ownedClock!.dispose();
        _ownedClock = null;
      }
      _initPainters();
    } else if (oldWidget.showCrown != widget.showCrown) {
      _crownFxPainter = widget.showCrown
          ? AvatarCrownFxPainter(_effectiveClock)
          : null;
    }
  }

  @override
  void dispose() {
    _ownedClock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
    final avatarSize = widget.avatarSize;
    final scale = avatarSize / 84.0;
    final gringInset = -6.0 * scale;
    final gringSize = avatarSize - gringInset * 2;
    final fxSize = 128.0 * scale;
    final fxInset = (avatarSize - fxSize) / 2;
    final borderWidth = (3.0 * scale).clamp(1.5, 3.0);
    final innerRadius = (avatarSize - borderWidth * 2) / 2;

    return SizedBox(
      width: avatarSize,
      height: avatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 1. 外层圆环边框（.gring：深色模式下保留边框并变暗，取消发光投影）
          Positioned(
            left: gringInset,
            top: gringInset,
            width: gringSize,
            height: gringSize,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0x3D0E0B1C)
                      : const Color(0x29FFFFFF),
                  border: Border.all(
                    color: isDark
                        ? const Color(0x528B74D6)
                        : const Color(0xD9FFFFFF),
                    width: (0.7 * scale).clamp(0.6, 0.7),
                  ),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0x999673FF),
                            blurRadius: 18.0 * scale,
                          ),
                          BoxShadow(
                            color: const Color(0x38461EAA),
                            blurRadius: 14.0 * scale,
                            offset: Offset(0, 6.0 * scale),
                          ),
                        ],
                ),
              ),
            ),
          ),

          // 2. 旋转幻彩流光环 (.cr) + 贴边白细环 (.cr2) + 静态高光弧 (.hl)（深色模式下取消）
          if (!isDark)
            Positioned(
              left: fxInset,
              top: fxInset,
              width: fxSize,
              height: fxSize,
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(painter: _haloFxPainter),
                    ),
                    const RepaintBoundary(
                      child: CustomPaint(painter: AvatarHaloPainter()),
                    ),
                  ],
                ),
              ),
            ),

          // 3. 核心圆形头像 (.img)
          Container(
            width: avatarSize,
            height: avatarSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark ? const Color(0xFF3A3060) : Colors.white,
                width: borderWidth,
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: const Color(0x4D461EAA),
                        blurRadius: 20.0 * scale,
                        offset: Offset(0, 8.0 * scale),
                      ),
                    ],
            ),
            child: UserAvatar(
              avatarUrl: widget.avatarUrl,
              seed: widget.seed,
              radius: innerRadius,
              backgroundColor: Colors.white.withValues(alpha: isDark ? 0.12 : 0.2),
              fallback: Icon(
                Icons.person_rounded,
                size: (avatarSize * 0.5).roundToDouble(),
                color: Colors.white,
              ),
            ),
          ),

          // 4. 外围挂件特效 (.pd：8s 旋转轨道+彗星点+6 星芒+3 气泡，深色模式下取消)
          if (!isDark)
            Positioned(
              left: fxInset,
              top: fxInset,
              width: fxSize,
              height: fxSize,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _pendantFxPainter),
                ),
              ),
            ),

          // 5. 可选斜角紫晶弧底王冠 (.crown，深色模式下取消)
          if (!isDark && widget.showCrown && _crownFxPainter != null)
            Positioned(
              left: 0,
              top: 0,
              width: avatarSize,
              height: avatarSize,
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    const RepaintBoundary(
                      child: CustomPaint(painter: AvatarCrownPainter()),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(painter: _crownFxPainter),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
