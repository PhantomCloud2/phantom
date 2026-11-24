import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 仙女棒火花仿真中的单个火花微粒状态。
class NanoSpark {
  double x;
  double y;
  double vx;
  double vy;
  double age = 0.0;
  final double life;
  final double width;
  final bool canFork;
  bool forked;
  final bool isChild;

  NanoSpark({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.width,
    required this.canFork,
    required this.forked,
    required this.isChild,
  });
}

/// 进度条末端仙女棒火花物理粒子仿真器（供首页与个人中心套餐卡进度条共用）。
class NanoSparkSimulation {
  final math.Random _rng = math.Random();
  final List<NanoSpark> sparks = [];
  double heat = 1.0;
  double heatTarget = 1.0;
  double heatAtMs = 0.0;
  double glowFlicker = 1.0;
  bool showFlare = false;
  double flareAngle = 0.0;
  double flareLen = 3.0;

  double _rnd(double a, double b) => a + (b - a) * _rng.nextDouble();

  /// 推进一步粒子与燃点闪烁状态，[originX] 与 [originY] 为进度条右端中心坐标。
  void step(double dt, double tMs, double originX, double originY) {
    if (tMs > heatAtMs) {
      heatTarget = _rnd(0.65, 1.3);
      heatAtMs = tMs + _rnd(500, 1100);
    }
    heat += (heatTarget - heat) * math.min(1.0, dt * 3.0);
    glowFlicker = 0.82 + 0.3 * heat * _rng.nextDouble();
    showFlare = _rng.nextDouble() < 0.35;
    if (showFlare) {
      flareAngle = _rng.nextDouble() * math.pi;
      flareLen = 2.2 + _rng.nextDouble() * 2.4;
    }

    double n = dt * 118.0 * heat;
    while (n > 0 && sparks.length < 96) {
      if (_rng.nextDouble() < math.min(1.0, n)) {
        _spawn(originX, originY);
      }
      n -= 1.0;
    }

    final drag = (1.0 - 3.4 * dt).clamp(0.0, 1.0);
    for (int i = sparks.length - 1; i >= 0; i--) {
      final s = sparks[i];
      s.age += dt;
      final u = s.age / s.life;
      if (u >= 1.0) {
        sparks.removeAt(i);
        continue;
      }
      if (s.canFork && !s.forked && u > 0.42) {
        s.forked = true;
        _fork(s);
      }
      s.vy += 90.0 * dt;
      s.vx *= drag;
      s.vy *= drag;
      s.x += s.vx * dt;
      s.y += s.vy * dt;

      final band = math.min(
        (originY + 14.0 - s.y) / 6.0,
        (s.y - (originY - 15.0)) / 6.0,
      );
      if (band <= 0.0) {
        sparks.removeAt(i);
      }
    }
  }

  void _spawn(double ox, double oy) {
    final ang = _rnd(0.0, math.pi * 2.0);
    final sp = _rng.nextDouble() < 0.14 ? _rnd(85.0, 120.0) : _rnd(32.0, 92.0);
    sparks.add(
      NanoSpark(
        x: ox,
        y: oy,
        vx: math.cos(ang) * sp,
        vy: math.sin(ang) * sp,
        life: _rnd(0.28, 0.66),
        width: _rnd(0.7, 1.1),
        canFork: _rng.nextDouble() < 0.36,
        forked: false,
        isChild: false,
      ),
    );
  }

  void _fork(NanoSpark parent) {
    final count = 2 + (_rng.nextDouble() < 0.5 ? 1 : 0);
    for (int i = 0; i < count; i++) {
      if (sparks.length >= 110) break;
      final ang = _rnd(0.0, math.pi * 2.0);
      final sp = _rnd(18.0, 48.0);
      sparks.add(
        NanoSpark(
          x: parent.x,
          y: parent.y,
          vx: math.cos(ang) * sp + parent.vx * 0.3,
          vy: math.sin(ang) * sp + parent.vy * 0.3,
          life: _rnd(0.12, 0.26),
          width: 0.5,
          canFork: false,
          forked: true,
          isChild: true,
        ),
      );
    }
  }
}

/// 进度条末端仙女棒火花绘制器（白芯燃点 + 柔紫/琥珀光晕 + 细小星芒 + 飞散拖尾粒子）。
class NanoSparklerPainter extends CustomPainter {
  final ValueListenable<int> frame;
  final NanoSparkSimulation sim;
  final bool isLow;
  final bool calm;
  final double fallbackX;

  NanoSparklerPainter({
    required this.frame,
    required this.sim,
    required this.isLow,
    required this.calm,
    required this.fallbackX,
  }) : super(repaint: calm ? null : frame);

  static const List<double> _haloStops = [0.0, 0.25, 0.6, 1.0];

  final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final ox = fallbackX.clamp(0.0, size.width);
    final oy = size.height * 0.5;

    final haloColor =
        isLow ? const Color(0xFFF59E0B) : const Color(0xFF8C6CFA);
    final coreColor =
        isLow ? const Color(0xFFE5902A) : const Color(0xFFAA92FF);
    final midColor =
        isLow ? const Color(0xFFFDC464) : const Color(0xFFCDBEFF);

    if (!calm) {
      for (final s in sim.sparks) {
        final u = (s.age / s.life).clamp(0.0, 1.0);
        final band = math
            .min((oy + 14.0 - s.y) / 6.0, (s.y - (oy - 15.0)) / 6.0)
            .clamp(0.0, 1.0);
        if (band <= 0.0) continue;
        final fade = 1.0 - u;
        final a = fade * (1.0 - 0.1 * u) * band;
        final len = s.isChild ? 0.045 : 0.04;
        final tail = Offset(s.x - s.vx * len, s.y - s.vy * len);
        final head = Offset(s.x, s.y);

        _strokePaint
          ..color = haloColor.withValues(alpha: 0.22 * a)
          ..strokeWidth = s.width * 2.6;
        canvas.drawLine(tail, head, _strokePaint);

        _strokePaint
          ..color = coreColor.withValues(alpha: 0.95 * a)
          ..strokeWidth = s.width;
        canvas.drawLine(tail, head, _strokePaint);

        _strokePaint
          ..color = Colors.white.withValues(alpha: a)
          ..strokeWidth = s.width * 0.75;
        canvas.drawLine(
          Offset(s.x - s.vx * len * 0.55, s.y - s.vy * len * 0.55),
          head,
          _strokePaint,
        );
      }
    }

    // 燃点：白芯 + 紫色/琥珀色柔光 + 细小星芒
    final f = calm ? 1.0 : sim.glowFlicker;
    final r = 9.0 * f;
    final origin = Offset(ox, oy);
    _fillPaint.shader = RadialGradient(
      colors: [
        Colors.white.withValues(alpha: 0.95),
        midColor.withValues(alpha: 0.7),
        haloColor.withValues(alpha: 0.22),
        haloColor.withValues(alpha: 0.0),
      ],
      stops: _haloStops,
    ).createShader(Rect.fromCircle(center: origin, radius: r));
    canvas.drawCircle(origin, r, _fillPaint);
    _fillPaint.shader = null;

    if (!calm && sim.showFlare) {
      final ra = sim.flareAngle;
      final len = sim.flareLen;
      for (int k = 0; k < 2; k++) {
        final aa = ra + k * 1.2;
        final dx = math.cos(aa) * len;
        final dy = math.sin(aa) * len;
        final p1 = Offset(ox - dx, oy - dy);
        final p2 = Offset(ox + dx, oy + dy);
        _strokePaint
          ..color = haloColor.withValues(alpha: 0.3)
          ..strokeWidth = 1.4;
        canvas.drawLine(p1, p2, _strokePaint);
        _strokePaint
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = 0.7;
        canvas.drawLine(p1, p2, _strokePaint);
      }
    }

    _fillPaint.color = Colors.white;
    canvas.drawCircle(origin, 1.7, _fillPaint);
  }

  @override
  bool shouldRepaint(covariant NanoSparklerPainter oldDelegate) =>
      oldDelegate.sim != sim ||
      oldDelegate.isLow != isLow ||
      oldDelegate.calm != calm ||
      oldDelegate.fallbackX != fallbackX;
}
