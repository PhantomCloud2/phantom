import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_sparkler_effect.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';

/// Nano 个人中心流量进度条（`#F0EAFF` 圆角轨道、`#A78BFA -> #7C5CF5` 渐变填充、
/// 1s 循环左移斜纹流光，以及对齐首页套餐卡的末端仙女棒火花特效）。
/// 合并单 30fps 节流 Ticker 同时驱动斜纹流光与火花粒子仿真。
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

class _NanoTrafficProgressBarState extends State<NanoTrafficProgressBar> {
  static const double _barHeight = 6.0;
  static const double _canvasHeight = 16.0;
  static const double _barTop = (_canvasHeight - _barHeight) / 2;

  late final NanoThrottledTicker _fxTicker;
  final NanoSparkSimulation _sparkSim = NanoSparkSimulation();
  final ValueNotifier<double> _flowPhase = ValueNotifier<double>(0.0);
  final ValueNotifier<int> _sparkFrame = ValueNotifier<int>(0);
  late final ProgressFlowStripePainter _stripePainter;
  double _currentFillX = 0.0;
  bool _disableAnimations = false;
  bool _tickersEnabled = true;
  bool _isDark = false;

  @override
  void initState() {
    super.initState();
    _stripePainter = ProgressFlowStripePainter(progress: _flowPhase);
    _fxTicker = NanoThrottledTicker(
      targetFps: 20,
      onStep: _onStep,
    );
  }

  void _onStep(Duration elapsed, double dt) {
    final hasProgress = _clampedFactor > 0 || _currentFillX > 0;
    if (hasProgress) {
      _flowPhase.value = (elapsed.inMicroseconds / 1000000.0) % 1.0;
    }

    if (widget.showSparkler && hasProgress) {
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
    _isDark = NanoPalette.of(context).isDark;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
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
    if (_isDark || _disableAnimations || !_tickersEnabled) {
      _fxTicker.stop();
      _sparkSim.sparks.clear();
      return;
    }

    final hasFactor = _clampedFactor > 0;
    final hasVisibleFill = hasFactor || (!allowStopOnZero && _currentFillX > 0);
    if (!widget.showSparkler || !hasVisibleFill) {
      _sparkSim.sparks.clear();
    }
    _fxTicker.setEnabled(hasVisibleFill);
  }

  @override
  void dispose() {
    _fxTicker.dispose();
    _flowPhase.dispose();
    _sparkFrame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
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
                color: isDark
                    ? const Color(0xFF2A2246)
                    : const Color(0xFFF0EAFF),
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
                              child: isDark
                                  ? null
                                  : RepaintBoundary(
                                      child: CustomPaint(
                                        painter: _stripePainter,
                                      ),
                                    ),
                            ),
                          ),
                        ),

                      // 3. 末端仙女棒火花特效（深色模式下取消）
                      if (widget.showSparkler &&
                          !isDark &&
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
  final ValueListenable<double> progress;

  ProgressFlowStripePainter({required this.progress}) : super(repaint: progress);

  // 115deg 梯度方向（垂直于 25° 斜角），水平周期 6.0 -> 垂直周期矢量 (4.9284, 2.2981)
  static final Paint _stripePaint = Paint()
    ..shader = ui.Gradient.linear(
      Offset.zero,
      const Offset(4.9284, 2.2981),
      const [
        Color(0x00FFFFFF),
        Color(0x4DFFFFFF),
        Color(0x4DFFFFFF),
        Color(0x00FFFFFF),
      ],
      const [0.0, 0.04, 0.48, 0.52],
      ui.TileMode.repeated,
    );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final double shift = -12.0 * progress.value;
    canvas.save();
    canvas.translate(shift, 0);
    canvas.drawRect(
      Rect.fromLTWH(-shift, 0, size.width, size.height),
      _stripePaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ProgressFlowStripePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
