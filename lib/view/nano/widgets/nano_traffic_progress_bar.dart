import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:phantom/view/nano/widgets/nano_sparkler_effect.dart';

/// Nano 个人中心流量进度条（`#F0EAFF` 圆角轨道、`#A78BFA -> #7C5CF5` 渐变填充、
/// 1s 循环左移斜纹流光，以及对齐首页套餐卡的末端仙女棒火花特效）。
class NanoTrafficProgressBar extends StatefulWidget {
  /// 进度占比，范围 0.0 ~ 1.0
  final double factor;

  /// 宽度过渡动画时长（对齐 CSS `transition: width 1.1s cubic-bezier(.2,.8,.2,1)`）
  final Duration animationDuration;

  /// 是否处于低流量告警配色
  final bool isLow;

  /// 是否在进度条末端展示仙女棒火花特效
  final bool showSparkler;

  const NanoTrafficProgressBar({
    super.key,
    required this.factor,
    this.animationDuration = const Duration(milliseconds: 1100),
    this.isLow = false,
    this.showSparkler = true,
  });

  @override
  State<NanoTrafficProgressBar> createState() => _NanoTrafficProgressBarState();
}

class _NanoTrafficProgressBarState extends State<NanoTrafficProgressBar>
    with TickerProviderStateMixin {
  static const double _barHeight = 6.0;
  static const double _canvasHeight = 16.0;
  static const double _barTop = (_canvasHeight - _barHeight) / 2;

  late final AnimationController _flowController;
  late final Ticker _fxTicker;
  final NanoSparkSimulation _sparkSim = NanoSparkSimulation();
  final ValueNotifier<int> _sparkFrame = ValueNotifier<int>(0);
  double _currentFillX = 0.0;
  Duration? _lastElapsed;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _flowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fxTicker = createTicker(_onTick);
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;

    if (widget.showSparkler && (_clampedFactor > 0 || _currentFillX > 0)) {
      final dt = prev == null
          ? 0.016
          : ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _sparkSim.step(
        dt,
        elapsed.inMilliseconds.toDouble(),
        _currentFillX,
        _canvasHeight * 0.5,
      );
      _sparkFrame.value++;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncAnimations(allowStopOnZero: true);
  }

  @override
  void didUpdateWidget(covariant NanoTrafficProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.factor != widget.factor ||
        oldWidget.showSparkler != widget.showSparkler) {
      // 当进度降为 0 且开启动画时，等宽度收缩动画结束后在 onEnd 中停止循环动效
      _syncAnimations(allowStopOnZero: _disableAnimations);
    }
  }

  double get _clampedFactor =>
      widget.factor.isNaN ? 0.0 : widget.factor.clamp(0.0, 1.0);

  void _syncAnimations({required bool allowStopOnZero}) {
    if (_disableAnimations) {
      if (_flowController.isAnimating) _flowController.stop();
      if (_fxTicker.isActive) _fxTicker.stop();
      _sparkSim.sparks.clear();
      return;
    }

    final hasFactor = _clampedFactor > 0;
    if (hasFactor) {
      if (!_flowController.isAnimating) _flowController.repeat();
    } else if (allowStopOnZero) {
      if (_flowController.isAnimating) _flowController.stop();
    }

    final needsSparkler =
        widget.showSparkler &&
        (hasFactor || (!allowStopOnZero && _currentFillX > 0));
    if (needsSparkler) {
      if (!_fxTicker.isActive) {
        _lastElapsed = null;
        _fxTicker.start();
      }
    } else {
      if (_fxTicker.isActive) _fxTicker.stop();
      _sparkSim.sparks.clear();
    }
  }

  @override
  void dispose() {
    _flowController.dispose();
    _fxTicker.dispose();
    _sparkFrame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clampedFactor = _clampedFactor;
    final duration = _disableAnimations ? Duration.zero : widget.animationDuration;

    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 0.0;

            final track = Container(
              width: totalWidth,
              height: _barHeight,
              decoration: BoxDecoration(
                color: const Color(0xFFF0EAFF),
                borderRadius: BorderRadius.circular(99),
              ),
            );

            return SizedBox(
              height: _canvasHeight, // 上下预留空间容纳末端光晕与粒子外溢
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: clampedFactor),
                duration: duration,
                curve: const Cubic(0.2, 0.8, 0.2, 1),
                onEnd: () {
                  if (clampedFactor <= 0) {
                    _currentFillX = 0.0;
                    _syncAnimations(allowStopOnZero: true);
                  }
                },
                child: track,
                builder: (context, currentFactor, trackChild) {
                  final fillWidth = totalWidth * currentFactor;
                  _currentFillX = math.max(0.0, fillWidth - 0.5);

                  return Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      // 1. 轨道底色（.bar：6px 高度，#F0EAFF，全圆角）
                      ?trackChild,

                      // 2. 渐变填充与 115° 斜纹流光（.bar i）
                      if (fillWidth > 0)
                        Positioned(
                          left: 0,
                          top: _barTop,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: Container(
                              width: fillWidth,
                              height: _barHeight,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [Color(0xFFA78BFA), Color(0xFF7C5CF5)],
                                ),
                              ),
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: ProgressFlowStripePainter(
                                    progress: _flowController,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // 3. 末端仙女棒火花特效（对齐首页套餐卡片 PlanSparklerProgressBar）
                      if (widget.showSparkler &&
                          (clampedFactor > 0 || fillWidth > 0))
                        Positioned.fill(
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
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 进度条 115° 斜纹流光绘制器（对应 `.bar i` 的 12×6 重复斜纹与 `@keyframes flow`）
class ProgressFlowStripePainter extends CustomPainter {
  final Animation<double> progress;

  ProgressFlowStripePainter({required this.progress}) : super(repaint: progress);

  static final Paint _stripePaint = Paint()
    ..color = const Color(0x4DFFFFFF) // rgba(255, 255, 255, 0.3)
    ..style = PaintingStyle.fill;

  // 115deg 梯度方向（垂直于 25° 斜角），底边相对顶边向左偏移 height * tan(25°)
  static final double _tan25 = math.tan(25 * math.pi / 180);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final double shift = -12.0 * progress.value;
    final double slant = size.height * _tan25;
    final Path path = Path();

    for (double x = shift; x < size.width + slant; x += 6.0) {
      path
        ..moveTo(x, 0)
        ..lineTo(x + 3.0, 0)
        ..lineTo(x + 3.0 - slant, size.height)
        ..lineTo(x - slant, size.height)
        ..close();
    }

    canvas.drawPath(path, _stripePaint);
  }

  @override
  bool shouldRepaint(covariant ProgressFlowStripePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
