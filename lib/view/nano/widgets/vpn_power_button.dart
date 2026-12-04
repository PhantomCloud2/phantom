import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';
import 'package:phantom/view/nano/widgets/vpn_button_painters.dart';

/// Nano 专属紫色发光呼吸 VPN 电源按钮
///
/// 使用单个按状态动态调频的 [NanoThrottledClock]（基于共享 20fps Timer）：
/// - idle / connected：20fps（外层纯 GPU Transform/Opacity 变换缓存静态光环，零 blur）
/// - connecting：60fps（短暂过渡态保证流畅旋转与跳动圆点）
class VpnStateButton extends StatefulWidget {
  final bool isRunning;
  final bool isTransitioning;
  final double size;
  final VoidCallback? onTap;

  const VpnStateButton({
    super.key,
    required this.isRunning,
    required this.isTransitioning,
    required this.size,
    this.onTap,
  });

  @override
  State<VpnStateButton> createState() => _VpnStateButtonState();
}

class _VpnStateButtonState extends State<VpnStateButton> {
  static const _faceDecorationLight = BoxDecoration(
    shape: BoxShape.circle,
    gradient: LinearGradient(
      begin: Alignment(-0.77, -0.64),
      end: Alignment(0.77, 0.64),
      colors: [Color(0xFFFFFFFF), Color(0xFFFBF9FF)],
    ),
    border: Border.fromBorderSide(
      BorderSide(color: Color(0xE6FFFFFF), width: 1.0),
    ),
  );

  static const _faceDecorationDark = BoxDecoration(
    shape: BoxShape.circle,
    gradient: LinearGradient(
      begin: Alignment(-0.77, -0.64),
      end: Alignment(0.77, 0.64),
      colors: [Color(0xFF211A3D), Color(0xFF140F28)],
    ),
    border: Border.fromBorderSide(
      BorderSide(color: Color(0x38C4B5FF), width: 1.0),
    ),
  );

  static const _idleRingDecorationLight = BoxDecoration(
    shape: BoxShape.circle,
    gradient: SweepGradient(
      transform: GradientRotation(-math.pi / 2),
      colors: [
        Color(0xFFDED4FB),
        Color(0xFFA58CF3),
        Color(0xFF4B32D9),
        Color(0xFFA58CF3),
        Color(0xFFDED4FB),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x3F7850EB),
        spreadRadius: 1.0,
      ),
      BoxShadow(
        color: Color(0x614B2FE0),
        blurRadius: 30,
        offset: Offset(0, 14),
        spreadRadius: -8,
      ),
    ],
  );

  static const _idleRingDecorationDark = BoxDecoration(
    shape: BoxShape.circle,
    gradient: SweepGradient(
      transform: GradientRotation(-math.pi / 2),
      colors: [
        Color(0xFF47377A),
        Color(0xFF8467E8),
        Color(0xFF5A3EE0),
        Color(0xFF8467E8),
        Color(0xFF47377A),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x4D7850EB),
        spreadRadius: 1.0,
      ),
      BoxShadow(
        color: Color(0x73000000),
        blurRadius: 30,
        offset: Offset(0, 14),
        spreadRadius: -8,
      ),
    ],
  );

  static const _connectedRingDecorationLight = BoxDecoration(
    shape: BoxShape.circle,
    gradient: SweepGradient(
      transform: GradientRotation(-math.pi / 2),
      colors: [
        Color(0xFF4B2FE0),
        Color(0xFF8A6BF5),
        Color(0xFF4B2FE0),
      ],
      stops: [0.0, 0.5, 1.0],
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x8C4B2FE0),
        blurRadius: 24,
        spreadRadius: 5,
      ),
      BoxShadow(
        color: Color(0x52785FF0),
        blurRadius: 54,
        spreadRadius: 14,
      ),
      BoxShadow(
        color: Color(0x28785FF0),
        blurRadius: 90,
        spreadRadius: 24,
      ),
    ],
  );

  static const _connectedRingDecorationDark = BoxDecoration(
    shape: BoxShape.circle,
    gradient: SweepGradient(
      transform: GradientRotation(-math.pi / 2),
      colors: [
        Color(0xFF5B3DF0),
        Color(0xFFA78BFF),
        Color(0xFF5B3DF0),
      ],
      stops: [0.0, 0.5, 1.0],
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x8C4B2FE0),
        blurRadius: 24,
        spreadRadius: 5,
      ),
      BoxShadow(
        color: Color(0x52785FF0),
        blurRadius: 54,
        spreadRadius: 14,
      ),
      BoxShadow(
        color: Color(0x28785FF0),
        blurRadius: 90,
        spreadRadius: 24,
      ),
    ],
  );

  static const _faceGlareLight = FaceGlarePainter(isDark: false);
  static const _faceGlareDark = FaceGlarePainter(isDark: true);
  static const _triangleIconLight = TriangleIconPainter(color: Color(0xFF4B32D9));
  static const _triangleIconDark = TriangleIconPainter(color: Color(0xFFD6C7FF));
  static const _powerIconLight = PowerIconPainter(color: Color(0xFF5B3DF0));
  static const _powerIconDark = PowerIconPainter(color: Color(0xFFE5DCFF));

  late final NanoThrottledClock _clock;
  late final FaceGlowPainter _faceGlowPainter;
  late final BouncingDotsPainter _bouncingDotsPainter;

  bool _disableAnimations = false;
  bool _tickersEnabled = true;

  // 保持轨道旋转相位在状态切换时平滑衔接，不跳变
  double _orbitPhaseOffset = 0.0;
  double _orbitAnchorSec = 0.0;
  double _orbitPeriodSec = 50.0;

  String get _state => widget.isTransitioning
      ? 'connecting'
      : (widget.isRunning ? 'connected' : 'idle');

  double _periodForState(String state) => switch (state) {
        'connecting' => 6.0,
        'connected' => 22.0,
        _ => 50.0,
      };

  int _fpsForState(String state) => switch (state) {
        'connecting' => 60,
        'connected' => 20,
        _ => 20,
      };

  @override
  void initState() {
    super.initState();
    _clock = NanoThrottledClock(targetFps: _fpsForState(_state));
    _orbitPeriodSec = _periodForState(_state);
    _faceGlowPainter = FaceGlowPainter(clock: _clock.listenable);
    _bouncingDotsPainter = BouncingDotsPainter(clock: _clock.listenable);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _syncClockState();
  }

  @override
  void didUpdateWidget(covariant VpnStateButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isRunning != widget.isRunning ||
        oldWidget.isTransitioning != widget.isTransitioning) {
      final now = _clock.value;
      _orbitPhaseOffset =
          (_orbitPhaseOffset + (now - _orbitAnchorSec) / _orbitPeriodSec) % 1.0;
      _orbitAnchorSec = now;
      _orbitPeriodSec = _periodForState(_state);
      _syncClockState();
    }
  }

  void _syncClockState() {
    _clock.setTargetFps(_fpsForState(_state));
    _clock.setEnabled(!_disableAnimations && _tickersEnabled);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  ColorFilter _getBrightnessFilter(double val) {
    final double b = 1.0 + 0.08 * (1.0 - math.cos(val * 2 * math.pi));
    return ColorFilter.matrix(<double>[
      b, 0, 0, 0, 0,
      0, b, 0, 0, 0,
      0, 0, b, 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }

  Widget _buildHaloLayer(double size, String state) {
    if (state == 'idle') {
      final staticHalo = RepaintBoundary(
        child: CustomPaint(
          size: Size(size, size),
          painter: const IdleHaloPainter(scale: 1.46),
        ),
      );
      if (_disableAnimations) {
        return Opacity(opacity: 0.75, child: staticHalo);
      }
      return ValueListenableBuilder<double>(
        valueListenable: _clock.listenable,
        child: staticHalo,
        builder: (context, t, child) {
          // 对齐原 5s reverse 往返呼吸（10s 完整周期，线性三角波）
          final phase = (t / 5.0) % 2.0;
          final v = phase <= 1.0 ? phase : 2.0 - phase;
          return Transform.scale(
            scale: 1.0 + 0.06 * v,
            child: Opacity(opacity: 0.75 + 0.25 * v, child: child),
          );
        },
      );
    }

    final staticActiveHalo = RepaintBoundary(
      child: CustomPaint(
        size: Size(size, size),
        painter: const ActiveHaloPainter(scale: 1.24),
      ),
    );

    if (state == 'connecting') {
      if (_disableAnimations) {
        return Opacity(opacity: 0.5, child: staticActiveHalo);
      }
      return ValueListenableBuilder<double>(
        valueListenable: _clock.listenable,
        child: staticActiveHalo,
        builder: (context, t, child) {
          final v = (t / 1.4) % 1.0;
          final progress = 1.0 - (2 * v - 1).abs();
          return Transform.scale(
            scale: 1.0 + 0.1 * progress,
            child: Opacity(opacity: 0.5 + 0.35 * progress, child: child),
          );
        },
      );
    }

    // connected
    if (_disableAnimations) {
      return Opacity(opacity: 0.75, child: staticActiveHalo);
    }
    return ValueListenableBuilder<double>(
      valueListenable: _clock.listenable,
      child: staticActiveHalo,
      builder: (context, t, child) {
        final v = (t / 2.8) % 1.0;
        final progress = 1.0 - (2 * v - 1).abs();
        return Transform.scale(
          scale: 1.0 + 0.1 * progress,
          child: Opacity(opacity: 0.75 + 0.1 * progress, child: child),
        );
      },
    );
  }

  Widget _buildOrbitLayer(double size, {required bool isDark}) {
    final ringSize = size * 1.16;
    final orbitColor = isDark
        ? (widget.isRunning
              ? const Color(0x8CA78BFF)
              : const Color(0x7A8C6DF5))
        : (widget.isRunning
              ? const Color(0x807864DC)
              : const Color(0x737850EB));

    // 预光栅化虚线轨道为单张 GPU 纹理，旋转时只变换纹理四边形（零 SoftwarePathRenderer）
    final cachedRing = RepaintBoundary(
      child: CachedOrbitRing(size: ringSize, color: orbitColor),
    );

    if (_disableAnimations) {
      return Positioned(
        width: ringSize,
        height: ringSize,
        child: cachedRing,
      );
    }

    return Positioned(
      width: ringSize,
      height: ringSize,
      child: ValueListenableBuilder<double>(
        valueListenable: _clock.listenable,
        child: cachedRing,
        builder: (context, t, child) {
          final turns =
              _orbitPhaseOffset + (t - _orbitAnchorSec) / _orbitPeriodSec;
          return Transform.rotate(angle: turns * 2 * math.pi, child: child);
        },
      ),
    );
  }

  Widget _buildRingLayer({
    required String state,
    required double ringSize,
    required double innerPadding,
    required Widget faceChild,
    required bool isDark,
  }) {
    if (state == 'idle') {
      // 未连接态外环完全静态：不订阅时钟，不套 ColorFiltered（避免离屏 saveLayer）
      return RepaintBoundary(
        child: Container(
          width: ringSize,
          height: ringSize,
          padding: EdgeInsets.all(innerPadding),
          decoration:
              isDark ? _idleRingDecorationDark : _idleRingDecorationLight,
          child: faceChild,
        ),
      );
    }

    if (state == 'connected') {
      final ringBox = Container(
        width: ringSize,
        height: ringSize,
        padding: EdgeInsets.all(innerPadding),
        decoration: isDark
            ? _connectedRingDecorationDark
            : _connectedRingDecorationLight,
        child: faceChild,
      );

      if (_disableAnimations) {
        return RepaintBoundary(child: ringBox);
      }

      return RepaintBoundary(
        child: ValueListenableBuilder<double>(
          valueListenable: _clock.listenable,
          child: ringBox,
          builder: (context, t, child) {
            return ColorFiltered(
              colorFilter: _getBrightnessFilter((t / 2.8) % 1.0),
              child: child,
            );
          },
        ),
      );
    }

    // connecting
    const connectingShadows = [
      BoxShadow(
        color: Color(0x386B4CE8),
        blurRadius: 18,
        spreadRadius: 3,
      ),
      BoxShadow(
        color: Color(0x1F6B4CE8),
        blurRadius: 34,
        spreadRadius: 6,
      ),
    ];

    final connectingColors = isDark
        ? const [
            Color(0xFF2D2352),
            Color(0xFF2D2352),
            Color(0xFF7B5EE8),
            Color(0xFFA78BFF),
            Color(0xFF2D2352),
          ]
        : const [
            Color(0xFFE7DFFC),
            Color(0xFFE7DFFC),
            Color(0xFFB6A2F5),
            Color(0xFF6B4CE8),
            Color(0xFFE7DFFC),
          ];

    if (_disableAnimations) {
      return RepaintBoundary(
        child: Container(
          width: ringSize,
          height: ringSize,
          padding: EdgeInsets.all(innerPadding),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              transform: const GradientRotation(-math.pi / 2),
              colors: connectingColors,
              stops: const [0.0, 0.55, 0.78, 0.90, 1.0],
            ),
            boxShadow: connectingShadows,
          ),
          child: faceChild,
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: ringSize,
        height: ringSize,
        child: ValueListenableBuilder<double>(
          valueListenable: _clock.listenable,
          child: faceChild,
          builder: (context, t, child) {
            final spinVal = (t / 1.5) % 1.0;
            final pulseVal = (t / 1.1) % 1.0;
            return ColorFiltered(
              colorFilter: _getBrightnessFilter(pulseVal),
              child: Container(
                padding: EdgeInsets.all(innerPadding),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    transform: GradientRotation(
                      -math.pi / 2 + spinVal * 2 * math.pi,
                    ),
                    colors: connectingColors,
                    stops: const [0.0, 0.55, 0.78, 0.90, 1.0],
                  ),
                  boxShadow: connectingShadows,
                ),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
    final size = widget.size;
    final ringSize = size * 0.78;
    final double innerPadding = ringSize * 0.06;
    final faceSize = ringSize - 2 * innerPadding;
    final state = _state;

    final faceChild = Container(
      decoration: isDark ? _faceDecorationDark : _faceDecorationLight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Glare reflection Painter
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: isDark ? _faceGlareDark : _faceGlareLight,
              ),
            ),
          ),
          // Inner Face Glow (Connecting pulse)
          if (state == 'connecting')
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _faceGlowPainter),
              ),
            ),
          // Center icon layer
          if (state == 'idle')
            Padding(
              padding: EdgeInsets.only(left: faceSize * 0.05),
              child: CustomPaint(
                size: Size(faceSize * 0.40, faceSize * 0.40),
                painter: isDark ? _triangleIconDark : _triangleIconLight,
              ),
            ),
          if (state == 'connecting')
            RepaintBoundary(
              child: CustomPaint(
                size: Size(faceSize * 0.45, faceSize * 0.45 * 0.4),
                painter: _bouncingDotsPainter,
              ),
            ),
          if (state == 'connected')
            CustomPaint(
              size: Size(faceSize * 0.38, faceSize * 0.38),
              painter: isDark ? _powerIconDark : _powerIconLight,
            ),
        ],
      ),
    );

    return RepaintBoundary(
      child: NanoScaleTap(
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onTap!();
              },
        scale: 0.96,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        focusShape: BoxShape.circle,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // 1. Halo Layers（静态预缓存光环 + GPU 合成层缩放/透明度变换）
              _buildHaloLayer(size, state),

              // 2. Dashed Orbit Ring（静态预缓存虚线环 + GPU 合成层旋转）
              _buildOrbitLayer(size, isDark: isDark),

              // 3. Glowing sweep ring (the button background)
              _buildRingLayer(
                state: state,
                ringSize: ringSize,
                innerPadding: innerPadding,
                faceChild: faceChild,
                isDark: isDark,
              ),

              // 4. Corner Sparks (合并四角星芒为单 RepaintBoundary + 单位圆 Shader)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: CornerSparksPainter(
                        clock: (_disableAnimations || !_tickersEnabled)
                            ? null
                            : _clock.listenable,
                        state: state,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
