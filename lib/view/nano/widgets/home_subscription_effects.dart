import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_sparkler_effect.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';

/// 套餐卡动态背景特效（磨砂柔光 + 右上角渐变点阵 + 三重信号波纹 + 斜向流光）
/// 完全对齐 `连接页(套餐卡片).html` 的 `.pa-bg`
class PlanCardBackground extends StatefulWidget {
  const PlanCardBackground({super.key});

  @override
  State<PlanCardBackground> createState() => _PlanCardBackgroundState();
}

class _PlanCardBackgroundState extends State<PlanCardBackground> {
  late final NanoThrottledClock _clock;
  late _PlanAnimatedBgPainter _bgPainter;
  bool _disableAnimations = false;
  bool _tickersEnabled = true;
  bool _isDark = false;

  @override
  void initState() {
    super.initState();
    _clock = NanoThrottledClock(targetFps: 20);
    _bgPainter = _PlanAnimatedBgPainter(clock: _clock.listenable, calm: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = NanoPalette.of(context).isDark;
    final disable = MediaQuery.disableAnimationsOf(context);
    final tickersEnabled = TickerMode.valuesOf(context).enabled;
    _isDark = isDark;
    _tickersEnabled = tickersEnabled;
    if (_disableAnimations != disable) {
      _disableAnimations = disable;
      _bgPainter = _PlanAnimatedBgPainter(
        clock: _clock.listenable,
        calm: _disableAnimations,
      );
    }
    _clock.setEnabled(!_isDark && !_disableAnimations && _tickersEnabled);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
    if (isDark) return const SizedBox.shrink();

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // .ga1: 左上柔白/星云高光
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-0.92, -0.38),
                end: const Alignment(0.92, 0.38),
                colors: isDark
                    ? const [Color(0x2E7C5CF5), Color(0x007C5CF5)]
                    : const [Color(0xF2FFFFFF), Color(0x00FFFFFF)],
                stops: const [0.0, 0.42],
              ),
            ),
          ),

          // .ga2: 右上柔紫径向光晕（同色相透明终点，避免灰暗插值）
          Positioned(
            right: -40,
            top: -50,
            width: 170,
            height: 130,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: isDark
                      ? const [Color(0x478A63F5), Color(0x008A63F5)]
                      : const [Color(0x269B7DF5), Color(0x009B7DF5)],
                  radius: math.sqrt1_2,
                  stops: const [0.0, 0.7],
                ),
              ),
            ),
          ),

          // .ga4: 底部信息区淡紫托底
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 70,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: isDark
                      ? const [Color(0x66110D22), Color(0x00110D22)]
                      : const [Color(0xB3ECE7F8), Color(0x00ECE7F8)],
                ),
              ),
            ),
          ),

          // 顶部 1px 静态内高光（位于 1px 外边框内侧）
          Positioned(
            left: 1,
            right: 1,
            top: 1,
            height: 1,
            child: ColoredBox(
              color: isDark ? const Color(0x24D6C7FF) : const Color(0xE6FFFFFF),
            ),
          ),

          // .dots: 静态右上角点阵纹理（独立 RepaintBoundary 仅绘制一次）
          RepaintBoundary(
            child: CustomPaint(painter: _PlanDotsPainter(isDark: isDark)),
          ),

          // .rp1 / .rp2 / .rp3 + .sheen（24fps 节流 + 单位圆 Shader 复用）
          RepaintBoundary(
            child: CustomPaint(painter: _bgPainter),
          ),
        ],
      ),
    );
  }
}

class _PlanDotsPainter extends CustomPainter {
  final bool isDark;

  const _PlanDotsPainter({this.isDark = false});

  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    // .dots: 右上角点阵纹理（10x10 栅格，对齐 CSS radial-gradient(120% 130% at 100% 0%, #000 0, transparent 68%)）
    final w = math.min(190.0, size.width);
    final h = math.min(96.0, size.height);
    if (w <= 0 || h <= 0) return;

    final startX = size.width - w;
    final invRx = 1.0 / (w * 1.2 * 0.68);
    final invRy = 1.0 / (h * 1.3 * 0.68);

    for (double dy = 5.0; dy < h; dy += 10.0) {
      final ny = dy * invRy;
      final ny2 = ny * ny;
      for (double dx = startX + 5.0; dx < size.width; dx += 10.0) {
        final nx = (size.width - dx) * invRx;
        final dist2 = nx * nx + ny2;
        if (dist2 >= 1.0) continue;
        final mask = (1.0 - math.sqrt(dist2)).clamp(0.0, 1.0);
        _dotPaint.color = isDark
            ? Color.fromRGBO(186, 165, 255, 0.36 * mask)
            : Color.fromRGBO(140, 110, 240, 0.30 * mask);
        canvas.drawCircle(Offset(dx, dy), 1.15, _dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PlanDotsPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _PlanAnimatedBgPainter extends CustomPainter {
  final ValueListenable<double> clock;
  final bool calm;

  _PlanAnimatedBgPainter({required this.clock, required this.calm})
      : super(repaint: calm ? null : clock);

  static const double _ripplePeriod = 4.2;
  static const double _sheenPeriod = 7.0;
  static const List<double> _rippleDelays = [0.0, 1.4, 2.8];
  static const List<double> _rippleStops = [0.0, 0.6, 1.0];
  static const List<double> _sheenStops = [0.0, 0.5, 1.0];
  static const List<Color> _sheenColors = [
    Color(0x00A587FF),
    Color(0x26A587FF),
    Color(0x00A587FF),
  ];

  // 静态单位圆波纹 Shader，通过画布缩放与 Paint.color 透明度复用，消除逐帧 createShader 分配
  static final Shader _purpleRippleShader = const RadialGradient(
    colors: [
      Color(0x00A082FF),
      Color(0x00A082FF),
      Color(0x1FA082FF), // alpha ≈ 0.12
    ],
    stops: _rippleStops,
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Shader _tealRippleShader = const RadialGradient(
    colors: [
      Color(0x0012A594),
      Color(0x0012A594),
      Color(0x1A12A594), // alpha ≈ 0.10
    ],
    stops: _rippleStops,
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _strokePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _sheenPaint = Paint()..style = PaintingStyle.fill;

  Size? _cachedSheenSize;
  Rect? _cachedSheenBand;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = clock.value;

    // 三重信号波纹（center: right -23 + 75 = width - 52, top -41 + 75 = 34）
    final center = Offset(size.width - 52.0, 34.0);
    const maxRadius = 75.0;

    if (calm) {
      _drawRipple(
        canvas,
        center,
        maxRadius * 0.7,
        0.7,
        0.35,
        const Color(0xFF8C6EF0),
        0.42,
        _purpleRippleShader,
      );
      return;
    }

    for (int i = 0; i < 3; i++) {
      final elapsed = t - _rippleDelays[i];
      if (elapsed < 0) continue;
      final p = (elapsed % _ripplePeriod) / _ripplePeriod;
      final scale = 0.15 + 0.85 * Curves.easeOut.transform(p);
      final double opacity = p < 0.12
          ? Curves.easeOut.transform(p / 0.12) * 0.95
          : (1.0 - Curves.easeOut.transform((p - 0.12) / 0.88)) * 0.95;
      if (opacity <= 0.01) continue;

      if (i == 1) {
        _drawRipple(
          canvas,
          center,
          maxRadius * scale,
          scale,
          opacity,
          const Color(0xFF12A594),
          0.40,
          _tealRippleShader,
        );
      } else {
        _drawRipple(
          canvas,
          center,
          maxRadius * scale,
          scale,
          opacity,
          const Color(0xFF8C6EF0),
          0.42,
          _purpleRippleShader,
        );
      }
    }

    // .sheen 斜向流光（延迟 1.5s，周期 7s，55%~100% 区间扫过；按尺寸缓存 Shader 与带状矩形）
    final sheenElapsed = t - 1.5;
    if (sheenElapsed >= 0) {
      final sp = (sheenElapsed % _sheenPeriod) / _sheenPeriod;
      if (sp >= 0.55) {
        final u = Curves.easeInOut.transform((sp - 0.55) / 0.45);
        final bandW = size.width * 0.24;
        final tx = (-1.2 + 2.4 * u) * size.width;
        if (tx + bandW >= 0 && tx - bandW <= size.width) {
          if (_cachedSheenSize != size || _cachedSheenBand == null) {
            _cachedSheenSize = size;
            _cachedSheenBand = Rect.fromLTWH(
              -bandW * 0.5,
              0,
              bandW,
              size.height,
            );
            _sheenPaint.shader = const LinearGradient(
              begin: Alignment(-0.966, -0.259),
              end: Alignment(0.966, 0.259),
              colors: _sheenColors,
              stops: _sheenStops,
            ).createShader(_cachedSheenBand!);
          }
          canvas.save();
          canvas.translate(tx, 0);
          canvas.drawRect(_cachedSheenBand!, _sheenPaint);
          canvas.restore();
        }
      }
    }
  }

  void _drawRipple(
    Canvas canvas,
    Offset center,
    double radius,
    double scale,
    double opacity,
    Color borderColor,
    double maxBorderAlpha,
    Shader unitFillShader,
  ) {
    if (radius <= 0) return;
    _fillPaint
      ..shader = unitFillShader
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(radius);
    canvas.drawCircle(Offset.zero, 1.0, _fillPaint);
    canvas.restore();

    _strokePaint
      ..color = borderColor.withValues(alpha: maxBorderAlpha * opacity)
      ..strokeWidth = scale.clamp(0.25, 1.0);
    canvas.drawCircle(center, radius, _strokePaint);
  }

  @override
  bool shouldRepaint(covariant _PlanAnimatedBgPainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.calm != calm;
}

/// 脉冲状态圆点（对齐 HTML `.pa-st i` 的 6px 呼吸脉冲光环，24fps 节流 + 静默段零重绘）
class PulsingStatusDot extends StatefulWidget {
  final Color color;
  final bool animate;

  const PulsingStatusDot({
    super.key,
    required this.color,
    this.animate = true,
  });

  @override
  State<PulsingStatusDot> createState() => _PulsingStatusDotState();
}

class _PulsingStatusDotState extends State<PulsingStatusDot> {
  static const double _periodSec = 2.4;

  late final NanoThrottledTicker _ticker;
  final ValueNotifier<double> _phase = ValueNotifier<double>(0.0);
  bool _disableAnimations = false;
  bool _tickersEnabled = true;
  bool _isDark = false;
  bool _emittedQuietFrame = false;

  @override
  void initState() {
    super.initState();
    _ticker = NanoThrottledTicker(
      targetFps: 20,
      onStep: (elapsed, _) {
        final v = (elapsed.inMicroseconds / (_periodSec * 1e6)) % 1.0;
        if (v <= 0.7) {
          _emittedQuietFrame = false;
          _phase.value = v;
        } else if (!_emittedQuietFrame) {
          // 周期末 30% 无波纹显示，仅发出一次清除帧后跳过重绘
          _emittedQuietFrame = true;
          _phase.value = 1.0;
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isDark = NanoPalette.of(context).isDark;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(covariant PulsingStatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _sync();
  }

  void _sync() {
    _ticker.setEnabled(
      !_isDark && !_disableAnimations && _tickersEnabled && widget.animate,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(8, 8),
        painter: _PulsingDotPainter(
          phase: _phase,
          color: widget.color,
          animate: widget.animate && !_disableAnimations && !isDark,
        ),
      ),
    );
  }
}

class _PulsingDotPainter extends CustomPainter {
  final ValueListenable<double> phase;
  final Color color;
  final bool animate;

  _PulsingDotPainter({
    required this.phase,
    required this.color,
    required this.animate,
  }) : super(repaint: animate ? phase : null);

  final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    if (animate) {
      final v = phase.value;
      if (v <= 0.7) {
        final p = Curves.easeOut.transform(v / 0.7);
        final radius = 3.0 + 6.0 * p;
        final alpha = (1.0 - p) * 0.45;
        _paint.color = color.withValues(alpha: alpha);
        canvas.drawCircle(center, radius, _paint);
      }
    }
    _paint.color = color;
    canvas.drawCircle(center, 3.0, _paint);
  }

  @override
  bool shouldRepaint(covariant _PulsingDotPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.animate != animate;
}

/// 底部三列图标绘制器（严格对齐 HTML `.pa-row svg`）
enum PlanMetaIconType { clock, device, calendar }

class PlanMetaIconPainter extends CustomPainter {
  final PlanMetaIconType type;
  final Color color;

  const PlanMetaIconPainter({required this.type, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * sx
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (type) {
      case PlanMetaIconType.clock:
        canvas.drawCircle(Offset(12 * sx, 12 * sy), 9 * sx, paint);
        final hand = Path()
          ..moveTo(12 * sx, 7 * sy)
          ..lineTo(12 * sx, 12 * sy)
          ..lineTo(15 * sx, 14 * sy);
        canvas.drawPath(hand, paint);
      case PlanMetaIconType.device:
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(7 * sx, 2.5 * sy, 10 * sx, 19 * sy),
          Radius.circular(2.6 * sx),
        );
        canvas.drawRRect(rect, paint);
        canvas.drawLine(
          Offset(11 * sx, 18.5 * sy),
          Offset(13 * sx, 18.5 * sy),
          paint,
        );
      case PlanMetaIconType.calendar:
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(3.5 * sx, 5 * sy, 17 * sx, 15.5 * sy),
          Radius.circular(3 * sx),
        );
        canvas.drawRRect(rect, paint);
        canvas.drawLine(Offset(8 * sx, 3 * sy), Offset(8 * sx, 7 * sy), paint);
        canvas.drawLine(
          Offset(16 * sx, 3 * sy),
          Offset(16 * sx, 7 * sy),
          paint,
        );
        canvas.drawLine(
          Offset(3.5 * sx, 10.5 * sy),
          Offset(20.5 * sx, 10.5 * sy),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant PlanMetaIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}

/// 套餐卡进度条 + 仙女棒火花画布（对齐 `连接页(套餐卡片).html` `.pa-bar` & `#paFx`）
/// 合并单 30fps 节流 Ticker 同时驱动斜纹流动与火花粒子仿真。
class PlanSparklerProgressBar extends StatefulWidget {
  final double factor;
  final bool isLow;
  final bool showSparkler;

  const PlanSparklerProgressBar({
    super.key,
    required this.factor,
    this.isLow = false,
    this.showSparkler = true,
  });

  @override
  State<PlanSparklerProgressBar> createState() =>
      _PlanSparklerProgressBarState();
}

class _PlanSparklerProgressBarState extends State<PlanSparklerProgressBar> {
  late final NanoThrottledTicker _fxTicker;
  final NanoSparkSimulation _sparkSim = NanoSparkSimulation();
  final ValueNotifier<double> _stripePhase = ValueNotifier<double>(0.0);
  final ValueNotifier<int> _sparkFrame = ValueNotifier<int>(0);
  late final _DiagonalStripePainter _stripePainter;
  double _currentFillX = 0.0;
  bool _disableAnimations = false;
  bool _tickersEnabled = true;
  bool _isDark = false;

  static const _normalFillGradient = LinearGradient(
    colors: [
      Color(0xFF957BFD),
      Color(0xFF7958E8),
      Color(0xFF6542FF),
      Color(0xFFB9A4FF),
      Colors.white,
    ],
    stops: [0.0, 0.58, 0.86, 0.96, 1.0],
  );

  static const _normalFillGradientDark = LinearGradient(
    colors: [
      Color(0xFF957BFD),
      Color(0xFF7958E8),
      Color(0xFF6542FF),
    ],
    stops: [0.0, 0.58, 1.0],
  );

  static const _lowFillGradient = LinearGradient(
    colors: [
      Color(0xFFE5902A),
      Color(0xFFF5AD52),
      Color(0xFFFFD9A0),
      Colors.white,
    ],
    stops: [0.0, 0.70, 0.94, 1.0],
  );

  static const _lowFillGradientDark = LinearGradient(
    colors: [
      Color(0xFFE5902A),
      Color(0xFFF5AD52),
    ],
  );

  static const _trackInnerShadow = DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x1F5032A0), Color(0x005032A0)],
        stops: [0.0, 0.45],
      ),
    ),
  );

  static const _fillTopHighlight = Align(
    alignment: Alignment.topCenter,
    child: FractionallySizedBox(
      heightFactor: 0.45,
      widthFactor: 1.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x61FFFFFF), Color(0x00FFFFFF)],
          ),
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    _stripePainter = _DiagonalStripePainter(phase: _stripePhase);
    _fxTicker = NanoThrottledTicker(
      targetFps: 20,
      onStep: _onStep,
    );
  }

  void _onStep(Duration elapsed, double dt) {
    if (widget.factor > 0) {
      _stripePhase.value = (elapsed.inMicroseconds / 1600000.0) % 1.0;
    }

    if (widget.showSparkler && widget.factor > 0) {
      _sparkSim.step(dt, elapsed.inMilliseconds.toDouble(), _currentFillX, 5.0);
      _sparkFrame.value++;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isDark = NanoPalette.of(context).isDark;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant PlanSparklerProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.factor != widget.factor ||
        oldWidget.showSparkler != widget.showSparkler) {
      _syncAnimations();
    }
  }

  void _syncAnimations() {
    if (_isDark ||
        _disableAnimations ||
        !_tickersEnabled ||
        widget.factor <= 0 ||
        !widget.showSparkler) {
      _sparkSim.sparks.clear();
    }
    _fxTicker.setEnabled(
      !_isDark &&
          !_disableAnimations &&
          _tickersEnabled &&
          widget.factor > 0,
    );
  }

  @override
  void dispose() {
    _fxTicker.dispose();
    _stripePhase.dispose();
    _sparkFrame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
    final clampedFactor = widget.factor.clamp(0.0, 1.0);
    final duration = _disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 1600);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;

        // 静态轨道背景仅构建一次，复用为 TweenAnimationBuilder.child
        final staticTrack = SizedBox(
          width: totalWidth,
          height: 6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: isDark
                    ? const Color(0xFF2A2246)
                    : const Color(0xFFEFEAFB),
              ),
              if (!isDark) _trackInnerShadow,
              RepaintBoundary(
                child: CustomPaint(painter: _TrackTicksPainter(isDark: isDark)),
              ),
            ],
          ),
        );

        return SizedBox(
          height: 10,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: clampedFactor),
            duration: duration,
            curve: const Cubic(0.16, 1.0, 0.3, 1.0),
            child: staticTrack,
            builder: (context, currentFactor, trackChild) {
              final fillWidth = totalWidth * currentFactor;
              _currentFillX = math.max(0.0, fillWidth - 0.5);

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  // 轨道与渐变填充条
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      width: totalWidth,
                      height: 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ?trackChild,
                          if (fillWidth > 0)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ClipRRect(
                                borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(4),
                                  right: Radius.circular(2),
                                ),
                                child: SizedBox(
                                  width: fillWidth,
                                  height: 6,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: isDark
                                              ? (widget.isLow
                                                    ? _lowFillGradientDark
                                                    : _normalFillGradientDark)
                                              : (widget.isLow
                                                    ? _lowFillGradient
                                                    : _normalFillGradient),
                                        ),
                                      ),
                                      if (!_disableAnimations && !isDark)
                                        RepaintBoundary(
                                          child: CustomPaint(
                                            painter: _stripePainter,
                                          ),
                                        ),
                                      if (!isDark) _fillTopHighlight,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // 仙女棒火花画布（#paFx），深色模式下取消
                  if (widget.showSparkler && clampedFactor > 0 && !isDark)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: NanoSparklerPainter(
                              frame: _sparkFrame,
                              sim: _sparkSim,
                              isLow: widget.isLow,
                              calm: _disableAnimations,
                              fallbackX: _currentFillX,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _TrackTicksPainter extends CustomPainter {
  final bool isDark;

  const _TrackTicksPainter({this.isDark = false});

  static final Paint _tickPaint = Paint()..strokeWidth = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    _tickPaint.color = isDark
        ? const Color(0x24FFFFFF)
        : const Color(0x121B1A3A);
    for (int i = 1; i <= 9; i++) {
      final x = size.width * (i * 0.1);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrackTicksPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _DiagonalStripePainter extends CustomPainter {
  final ValueListenable<double> phase;

  _DiagonalStripePainter({required this.phase}) : super(repaint: phase);

  // 单次重复线性渐变替代 ~80 段 drawPath，彻底消除 CPU SoftwarePathRenderer
  // 水平周期 7.0，斜率 dxTop = height * 0.46 -> 垂直周期矢量 (5.7775, 2.6577)
  static final Paint _stripePaint = Paint()
    ..shader = ui.Gradient.linear(
      Offset.zero,
      const Offset(5.7775, 2.6577),
      const [
        Color(0x3DFFFFFF),
        Color(0x3DFFFFFF),
        Color(0x00FFFFFF),
        Color(0x00FFFFFF),
      ],
      const [0.0, 0.30, 0.36, 1.0],
      ui.TileMode.repeated,
    );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final offset = phase.value * 14.0;
    canvas.save();
    canvas.translate(offset, 0);
    canvas.drawRect(
      Rect.fromLTWH(-offset, 0, size.width, size.height),
      _stripePaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripePainter oldDelegate) =>
      oldDelegate.phase != phase;
}
