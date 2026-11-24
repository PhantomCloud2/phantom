import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:phantom/view/nano/widgets/vpn_button_painters.dart';

/// Nano 专属紫色发光呼吸 VPN 电源按钮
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

class _VpnStateButtonState extends State<VpnStateButton>
    with TickerProviderStateMixin {
  late AnimationController _orbitRotationController;
  late AnimationController _idleBreathController;
  late AnimationController _connectingSpinController;
  late AnimationController _connectingPulseController;
  late AnimationController _connectingHaloController;
  late AnimationController _connectedPulseController;
  late AnimationController _connectedTwinkleController;

  bool _isPressed = false;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _orbitRotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 50),
    );
    _idleBreathController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    _connectingSpinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _connectingPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _connectingHaloController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _connectedPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _connectedTwinkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _updateAnimationStates();
  }

  @override
  void didUpdateWidget(covariant VpnStateButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isRunning != widget.isRunning ||
        oldWidget.isTransitioning != widget.isTransitioning) {
      _updateAnimationStates();
    }
  }

  void _updateAnimationStates() {
    _idleBreathController.stop();
    _connectingSpinController.stop();
    _connectingPulseController.stop();
    _connectingHaloController.stop();
    _connectedPulseController.stop();
    _connectedTwinkleController.stop();

    if (_disableAnimations) {
      _orbitRotationController.stop();
      return;
    }

    if (widget.isTransitioning) {
      _orbitRotationController.duration = const Duration(seconds: 6);
      _orbitRotationController.repeat();
      _connectingSpinController.repeat();
      _connectingPulseController.repeat();
      _connectingHaloController.repeat();
    } else if (widget.isRunning) {
      _orbitRotationController.duration = const Duration(seconds: 22);
      _orbitRotationController.repeat();
      _connectedPulseController.repeat();
      _connectedTwinkleController.repeat();
    } else {
      _orbitRotationController.duration = const Duration(seconds: 50);
      _orbitRotationController.repeat();
      _idleBreathController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _orbitRotationController.dispose();
    _idleBreathController.dispose();
    _connectingSpinController.dispose();
    _connectingPulseController.dispose();
    _connectingHaloController.dispose();
    _connectedPulseController.dispose();
    _connectedTwinkleController.dispose();
    super.dispose();
  }

  static const _identityFilter = ColorFilter.matrix([
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  ColorFilter _getBrightnessFilter(double val) {
    if (_disableAnimations) return _identityFilter;
    final double b = 1.0 + 0.08 * (1.0 - math.cos(val * 2 * math.pi));
    return ColorFilter.matrix(<double>[
      b, 0, 0, 0, 0,
      0, b, 0, 0, 0,
      0, 0, b, 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final ringSize = size * 0.78;
    final double innerPadding = ringSize * 0.06;
    final faceSize = ringSize - 2 * innerPadding;

    final state = widget.isTransitioning
        ? 'connecting'
        : (widget.isRunning ? 'connected' : 'idle');

    return RepaintBoundary(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.mediumImpact();
          widget.onTap?.call();
        },
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: _isPressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // 1. Halo Layers (.hi-idle in HTML has inset: -16% -> 1.32x size; .halo has inset: 6%)
                if (state == 'idle')
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _idleBreathController,
                      builder: (context, child) {
                        return CustomPaint(
                          size: Size(size, size),
                          painter: IdleHaloPainter(
                            scale: 1.32 *
                                (1.0 + 0.06 * _idleBreathController.value),
                            opacity: 0.75 + 0.25 * _idleBreathController.value,
                          ),
                        );
                      },
                    ),
                  ),
                if (state == 'connecting')
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _connectingHaloController,
                      builder: (context, child) {
                        final progress =
                            (1.0 - (2 * _connectingHaloController.value - 1).abs());
                        return CustomPaint(
                          size: Size(size, size),
                          painter: ActiveHaloPainter(
                            scale: 1.16 * (1.0 + 0.1 * progress),
                            opacity: 0.5 + 0.35 * progress,
                          ),
                        );
                      },
                    ),
                  ),
                if (state == 'connected')
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _connectedPulseController,
                      builder: (context, child) {
                        final progress =
                            (1.0 - (2 * _connectedPulseController.value - 1).abs());
                        return CustomPaint(
                          size: Size(size, size),
                          painter: ActiveHaloPainter(
                            scale: 1.16 * (1.0 + 0.1 * progress),
                            opacity: 0.75 + 0.1 * progress,
                          ),
                        );
                      },
                    ),
                  ),

                // 2. Dashed Orbit Ring
                Positioned(
                  width: size * 1.16,
                  height: size * 1.16,
                  child: RepaintBoundary(
                    child: RotationTransition(
                      turns: _orbitRotationController,
                      child: CustomPaint(
                        painter: OrbitPainter(
                          color: widget.isRunning
                              ? const Color(0x807864DC)
                              : const Color(0x737850EB),
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Glowing sweep ring (the button background)
                RepaintBoundary(
                  child: SizedBox(
                    width: ringSize,
                    height: ringSize,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _connectingSpinController,
                        _connectingPulseController,
                        _connectedPulseController,
                      ]),
                      builder: (context, child) {
                        Gradient gradient;
                        List<BoxShadow> shadows;
                        ColorFilter colorFilter = _identityFilter;

                    if (state == 'connecting') {
                      gradient = SweepGradient(
                        transform: GradientRotation(
                          -math.pi / 2 +
                              _connectingSpinController.value * 2 * math.pi,
                        ),
                        colors: const [
                          Color(0xFFE7DFFC),
                          Color(0xFFE7DFFC),
                          Color(0xFFB6A2F5),
                          Color(0xFF6B4CE8),
                          Color(0xFFE7DFFC),
                        ],
                        stops: const [0.0, 0.55, 0.78, 0.90, 1.0],
                      );
                      shadows = const [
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
                      colorFilter = _getBrightnessFilter(
                        _connectingPulseController.value,
                      );
                    } else if (state == 'connected') {
                      gradient = const SweepGradient(
                        transform: GradientRotation(-math.pi / 2),
                        colors: [
                          Color(0xFF4B2FE0),
                          Color(0xFF8A6BF5),
                          Color(0xFF4B2FE0),
                        ],
                        stops: [0.0, 0.5, 1.0],
                      );
                      shadows = const [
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
                      ];
                      colorFilter = _getBrightnessFilter(
                        _connectedPulseController.value,
                      );
                    } else {
                      // idle
                      gradient = const SweepGradient(
                        transform: GradientRotation(-math.pi / 2),
                        colors: [
                          Color(0xFFDED4FB),
                          Color(0xFFA58CF3),
                          Color(0xFF4B32D9),
                          Color(0xFFA58CF3),
                          Color(0xFFDED4FB),
                        ],
                        stops: [0.0, 0.25, 0.5, 0.75, 1.0],
                      );
                      shadows = const [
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
                      ];
                    }

                    return ColorFiltered(
                      colorFilter: colorFilter,
                      child: Container(
                        padding: EdgeInsets.all(innerPadding),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: gradient,
                          boxShadow: shadows,
                        ),
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment(-0.77, -0.64),
                        end: Alignment(0.77, 0.64),
                        colors: [Color(0xFFFFFFFF), Color(0xFFFBF9FF)],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.0,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Glare reflection Painter
                        const Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(painter: FaceGlarePainter()),
                          ),
                        ),
                        // Inner Face Glow (Connecting pulse)
                        if (state == 'connecting')
                          Positioned.fill(
                            child: AnimatedBuilder(
                              animation: _connectingPulseController,
                              builder: (context, child) {
                                final progress =
                                    (1.0 -
                                    (2 * _connectingPulseController.value - 1)
                                        .abs());
                                return CustomPaint(
                                  painter: FaceGlowPainter(
                                    0.15 + 0.25 * progress,
                                  ),
                                );
                              },
                            ),
                          ),
                        // Center icon layer
                        if (state == 'idle')
                          Padding(
                            padding: EdgeInsets.only(left: faceSize * 0.05),
                            child: CustomPaint(
                              size: Size(faceSize * 0.40, faceSize * 0.40),
                              painter: const TriangleIconPainter(
                                color: Color(0xFF4B32D9),
                              ),
                            ),
                          ),
                        if (state == 'connecting')
                          RepaintBoundary(
                            child: CustomPaint(
                              size: Size(faceSize * 0.45, faceSize * 0.45 * 0.4),
                              painter: BouncingDotsPainter(
                                animation: _connectingPulseController,
                              ),
                            ),
                          ),
                        if (state == 'connected')
                          CustomPaint(
                            size: Size(faceSize * 0.38, faceSize * 0.38),
                            painter: const PowerIconPainter(
                              color: Color(0xFF5B3DF0),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

              // 4. Corner Sparks (合并四角星芒为单 RepaintBoundary + CustomPaint)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: CornerSparksPainter(
                        animation: state == 'connecting'
                            ? _connectingPulseController
                            : _connectedTwinkleController,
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
    ),
  );
}
}
