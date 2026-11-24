import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:phantom/view/nano/widgets/nano_sparkler_effect.dart';

/// 套餐卡动态背景特效（磨砂柔光 + 右上角渐变点阵 + 三重信号波纹 + 斜向流光）
/// 完全对齐 `连接页(套餐卡片).html` 的 `.pa-bg`
class PlanCardBackground extends StatefulWidget {
  const PlanCardBackground({super.key});

  @override
  State<PlanCardBackground> createState() => _PlanCardBackgroundState();
}

class _PlanCardBackgroundState extends State<PlanCardBackground>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _clock = ValueNotifier<double>(0.0);
  late final Ticker _ticker;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _clock.value = elapsed.inMicroseconds / 1e6;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // .ga1: 左上柔白高光
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-0.92, -0.38),
                end: Alignment(0.92, 0.38),
                colors: [
                  Color(0xF2FFFFFF),
                  Color(0x00FFFFFF),
                ],
                stops: [0.0, 0.42],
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
                  colors: const [Color(0x269B7DF5), Color(0x009B7DF5)],
                  radius: math.sqrt1_2,
                  stops: const [0.0, 0.7],
                ),
              ),
            ),
          ),

          // .ga4: 底部信息区淡紫托底
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 70,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xB3ECE7F8), Color(0x00ECE7F8)],
                ),
              ),
            ),
          ),

          // inset 0 1px 0 #fff 顶部 1px 静态内高光（位于 1px 外边框内侧）
          const Positioned(
            left: 1,
            right: 1,
            top: 1,
            height: 1,
            child: ColoredBox(color: Color(0xE6FFFFFF)),
          ),

          // .dots: 静态右上角点阵纹理（独立 RepaintBoundary 仅绘制一次）
          const RepaintBoundary(
            child: CustomPaint(
              painter: _PlanDotsPainter(),
            ),
          ),

          // .rp1 / .rp2 / .rp3 + .sheen
          RepaintBoundary(
            child: CustomPaint(
              painter: _PlanAnimatedBgPainter(
                clock: _clock,
                calm: _disableAnimations,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanDotsPainter extends CustomPainter {
  const _PlanDotsPainter();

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
        _dotPaint.color = Color.fromRGBO(140, 110, 240, 0.30 * mask);
        canvas.drawCircle(Offset(dx, dy), 1.15, _dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PlanDotsPainter oldDelegate) => false;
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

  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _strokePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _sheenPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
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
        const Color(0xFFA082FF),
        const Color(0x00A082FF),
        0.12,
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
          const Color(0xFF12A594),
          const Color(0x0012A594),
          0.10,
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
          const Color(0xFFA082FF),
          const Color(0x00A082FF),
          0.12,
        );
      }
    }

    // .sheen 斜向流光（延迟 1.5s，周期 7s，55%~100% 区间扫过）
    final sheenElapsed = t - 1.5;
    if (sheenElapsed >= 0) {
      final sp = (sheenElapsed % _sheenPeriod) / _sheenPeriod;
      if (sp >= 0.55) {
        final u = Curves.easeInOut.transform((sp - 0.55) / 0.45);
        final tx = (-1.2 + 2.4 * u) * size.width;
        final bandW = size.width * 0.20;
        final rect = Rect.fromLTWH(tx - bandW * 0.5, 0, bandW, size.height);
        _sheenPaint.shader = const LinearGradient(
          begin: Alignment(-0.966, -0.259),
          end: Alignment(0.966, 0.259),
          colors: _sheenColors,
          stops: _sheenStops,
        ).createShader(rect);
        canvas.drawRect(Offset.zero & size, _sheenPaint);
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
    Color fillColor,
    Color fillClearColor,
    double maxFillAlpha,
  ) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    _fillPaint.shader = RadialGradient(
      colors: [
        fillClearColor,
        fillClearColor,
        fillColor.withValues(alpha: maxFillAlpha * opacity),
      ],
      stops: _rippleStops,
    ).createShader(rect);
    canvas.drawCircle(center, radius, _fillPaint);

    _strokePaint
      ..color = borderColor.withValues(alpha: maxBorderAlpha * opacity)
      ..strokeWidth = scale.clamp(0.25, 1.0);
    canvas.drawCircle(center, radius, _strokePaint);
  }

  @override
  bool shouldRepaint(covariant _PlanAnimatedBgPainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.calm != calm;
}

/// 脉冲状态圆点（对齐 HTML `.pa-st i` 的 6px 呼吸脉冲光环，基于 CustomPaint 零重建绘制）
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

class _PulsingStatusDotState extends State<PulsingStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(covariant PulsingStatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _sync();
  }

  void _sync() {
    if (_disableAnimations || !widget.animate) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(8, 8),
        painter: _PulsingDotPainter(
          animation: _controller,
          color: widget.color,
          animate: widget.animate && !_disableAnimations,
        ),
      ),
    );
  }
}

class _PulsingDotPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;
  final bool animate;

  _PulsingDotPainter({
    required this.animation,
    required this.color,
    required this.animate,
  }) : super(repaint: animate ? animation : null);

  final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    if (animate) {
      final v = animation.value;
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
/// 合并单 Ticker 同时驱动斜纹流动与火花粒子仿真。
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

class _PlanSparklerProgressBarState extends State<PlanSparklerProgressBar>
    with SingleTickerProviderStateMixin {
  late final Ticker _fxTicker;
  final NanoSparkSimulation _sparkSim = NanoSparkSimulation();
  final ValueNotifier<double> _stripePhase = ValueNotifier<double>(0.0);
  final ValueNotifier<int> _sparkFrame = ValueNotifier<int>(0);
  double _currentFillX = 0.0;
  bool _disableAnimations = false;
  Duration? _lastElapsed;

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

  static const _lowFillGradient = LinearGradient(
    colors: [
      Color(0xFFE5902A),
      Color(0xFFF5AD52),
      Color(0xFFFFD9A0),
      Colors.white,
    ],
    stops: [0.0, 0.70, 0.94, 1.0],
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
    _fxTicker = createTicker(_onTick);
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;

    if (widget.factor > 0) {
      _stripePhase.value = (elapsed.inMicroseconds / 1600000.0) % 1.0;
    }

    if (widget.showSparkler && widget.factor > 0) {
      final dt = prev == null
          ? 0.016
          : ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _sparkSim.step(dt, elapsed.inMilliseconds.toDouble(), _currentFillX, 5.0);
      _sparkFrame.value++;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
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
    if (_disableAnimations || widget.factor <= 0 || !widget.showSparkler) {
      _sparkSim.sparks.clear();
    }
    final needsTicker = !_disableAnimations && widget.factor > 0;
    if (needsTicker) {
      if (!_fxTicker.isActive) {
        _lastElapsed = null;
        _fxTicker.start();
      }
    } else if (_fxTicker.isActive) {
      _fxTicker.stop();
    }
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
          child: const Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Color(0xFFEFEAFB)),
              _trackInnerShadow,
              RepaintBoundary(
                child: CustomPaint(painter: _TrackTicksPainter()),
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
                                          gradient: widget.isLow
                                              ? _lowFillGradient
                                              : _normalFillGradient,
                                        ),
                                      ),
                                      if (!_disableAnimations)
                                        RepaintBoundary(
                                          child: CustomPaint(
                                            painter: _DiagonalStripePainter(
                                              phase: _stripePhase,
                                            ),
                                          ),
                                        ),
                                      _fillTopHighlight,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // 仙女棒火花画布（#paFx），仅在已用进度条有填充时在末端燃放
                  if (widget.showSparkler && clampedFactor > 0)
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
  const _TrackTicksPainter();

  static final Paint _tickPaint = Paint()
    ..color = const Color(0x121B1A3A)
    ..strokeWidth = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    for (int i = 1; i <= 9; i++) {
      final x = size.width * (i * 0.1);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrackTicksPainter oldDelegate) => false;
}

class _DiagonalStripePainter extends CustomPainter {
  final ValueListenable<double> phase;

  _DiagonalStripePainter({required this.phase}) : super(repaint: phase);

  static final Paint _stripePaint = Paint()
    ..color = const Color(0x3DFFFFFF)
    ..strokeWidth = 2.2
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    const period = 14.0;
    final offset = phase.value * period;
    final dxTop = size.height * 0.46;

    for (double x = -size.height - period + offset;
        x < size.width + size.height;
        x += 7.0) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + dxTop, 0),
        _stripePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripePainter oldDelegate) =>
      oldDelegate.phase != phase;
}
