import 'dart:math' as math;
import 'dart:ui' as ui;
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

    double n = dt * 48.0 * heat;
    while (n > 0 && sparks.length < 28) {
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
        _removeAtUnordered(i);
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
        _removeAtUnordered(i);
      }
    }
  }

  /// O(1) 无序移除，避免 `removeAt` 逐帧搬移数组元素。
  void _removeAtUnordered(int index) {
    final last = sparks.length - 1;
    if (index != last) {
      sparks[index] = sparks[last];
    }
    sparks.removeLast();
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
        canFork: _rng.nextDouble() < 0.34,
        forked: false,
        isChild: false,
      ),
    );
  }

  void _fork(NanoSpark parent) {
    final count = 2 + (_rng.nextDouble() < 0.5 ? 1 : 0);
    for (int i = 0; i < count; i++) {
      if (sparks.length >= 34) break;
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
/// 使用分桶 [Float32List] + `drawRawPoints(PointMode.lines)` 批量提交线段，
/// 将每帧数十次 `drawLine` FFI 与 Skia DrawOp 压缩为最多 5 次批量调用。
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

  static const int _maxSparkCap = 34;
  static const int _bufLen = _maxSparkCap * 4;
  static const List<double> _haloStops = [0.0, 0.25, 0.6, 1.0];

  static final Shader _normalGlowShader = const RadialGradient(
    colors: [
      Color(0xF2FFFFFF),
      Color(0xB3CDBEFF),
      Color(0x388C6CFA),
      Color(0x008C6CFA),
    ],
    stops: _haloStops,
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Shader _lowGlowShader = const RadialGradient(
    colors: [
      Color(0xF2FFFFFF),
      Color(0xB3FDC464),
      Color(0x38F59E0B),
      Color(0x00F59E0B),
    ],
    stops: _haloStops,
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

  static final Paint _whiteCorePaint = Paint()..color = Colors.white;

  // 预分配复用缓冲区，零帧内列表/Offset 对象分配
  final Float32List _haloBright = Float32List(_bufLen);
  final Float32List _haloMid = Float32List(_bufLen);
  final Float32List _haloFaint = Float32List(_bufLen);
  final Float32List _coreBright = Float32List(_bufLen);
  final Float32List _coreMid = Float32List(_bufLen);

  final Paint _batchPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.butt;
  final Paint _flarePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _glowPaint = Paint()..style = PaintingStyle.fill;

  static int _appendSegment(
    Float32List buf,
    int count,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    if (count + 4 > buf.length) return count;
    buf[count] = x1;
    buf[count + 1] = y1;
    buf[count + 2] = x2;
    buf[count + 3] = y2;
    return count + 4;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ox = fallbackX.clamp(0.0, size.width);
    final oy = size.height * 0.5;

    final haloColor =
        isLow ? const Color(0xFFF59E0B) : const Color(0xFF8C6CFA);
    final coreColor =
        isLow ? const Color(0xFFE5902A) : const Color(0xFFAA92FF);

    if (!calm && sim.sparks.isNotEmpty) {
      int nHaloBright = 0;
      int nHaloMid = 0;
      int nHaloFaint = 0;
      int nCoreBright = 0;
      int nCoreMid = 0;

      for (final s in sim.sparks) {
        final u = (s.age / s.life).clamp(0.0, 1.0);
        final band = math
            .min((oy + 14.0 - s.y) / 6.0, (s.y - (oy - 15.0)) / 6.0)
            .clamp(0.0, 1.0);
        if (band <= 0.0) continue;

        final fade = 1.0 - u;
        final a = fade * (1.0 - 0.1 * u) * band;
        final len = s.isChild ? 0.045 : 0.04;
        final tailX = s.x - s.vx * len;
        final tailY = s.y - s.vy * len;
        final coreTailX = s.x - s.vx * len * 0.6;
        final coreTailY = s.y - s.vy * len * 0.6;

        if (a >= 0.65) {
          nHaloBright = _appendSegment(
            _haloBright,
            nHaloBright,
            tailX,
            tailY,
            s.x,
            s.y,
          );
          nCoreBright = _appendSegment(
            _coreBright,
            nCoreBright,
            coreTailX,
            coreTailY,
            s.x,
            s.y,
          );
        } else if (a >= 0.30) {
          nHaloMid = _appendSegment(
            _haloMid,
            nHaloMid,
            tailX,
            tailY,
            s.x,
            s.y,
          );
          nCoreMid = _appendSegment(
            _coreMid,
            nCoreMid,
            coreTailX,
            coreTailY,
            s.x,
            s.y,
          );
        } else {
          nHaloFaint = _appendSegment(
            _haloFaint,
            nHaloFaint,
            tailX,
            tailY,
            s.x,
            s.y,
          );
        }
      }

      if (nHaloFaint > 0) {
        _batchPaint
          ..color = coreColor.withValues(alpha: 0.14)
          ..strokeWidth = 1.4;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(_haloFaint, 0, nHaloFaint),
          _batchPaint,
        );
      }
      if (nHaloMid > 0) {
        _batchPaint
          ..color = coreColor.withValues(alpha: 0.34)
          ..strokeWidth = 1.7;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(_haloMid, 0, nHaloMid),
          _batchPaint,
        );
      }
      if (nHaloBright > 0) {
        _batchPaint
          ..color = coreColor.withValues(alpha: 0.56)
          ..strokeWidth = 1.9;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(_haloBright, 0, nHaloBright),
          _batchPaint,
        );
      }
      if (nCoreMid > 0) {
        _batchPaint
          ..color = Colors.white.withValues(alpha: 0.50)
          ..strokeWidth = 0.7;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(_coreMid, 0, nCoreMid),
          _batchPaint,
        );
      }
      if (nCoreBright > 0) {
        _batchPaint
          ..color = Colors.white.withValues(alpha: 0.88)
          ..strokeWidth = 0.85;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(_coreBright, 0, nCoreBright),
          _batchPaint,
        );
      }
    }

    // 燃点：复用静态单位圆 Shader + 画布缩放，零帧内分配
    final f = calm ? 1.0 : sim.glowFlicker;
    final r = 9.0 * f;
    final origin = Offset(ox, oy);
    _glowPaint.shader = isLow ? _lowGlowShader : _normalGlowShader;
    canvas.save();
    canvas.translate(ox, oy);
    canvas.scale(r);
    canvas.drawCircle(Offset.zero, 1.0, _glowPaint);
    canvas.restore();

    if (!calm && sim.showFlare) {
      final ra = sim.flareAngle;
      final len = sim.flareLen;
      for (int k = 0; k < 2; k++) {
        final aa = ra + k * 1.2;
        final dx = math.cos(aa) * len;
        final dy = math.sin(aa) * len;
        final p1 = Offset(ox - dx, oy - dy);
        final p2 = Offset(ox + dx, oy + dy);
        _flarePaint
          ..color = haloColor.withValues(alpha: 0.3)
          ..strokeWidth = 1.4;
        canvas.drawLine(p1, p2, _flarePaint);
        _flarePaint
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = 0.7;
        canvas.drawLine(p1, p2, _flarePaint);
      }
    }

    canvas.drawCircle(origin, 1.7, _whiteCorePaint);
  }

  @override
  bool shouldRepaint(covariant NanoSparklerPainter oldDelegate) =>
      oldDelegate.sim != sim ||
      oldDelegate.isLow != isLow ||
      oldDelegate.calm != calm ||
      oldDelegate.fallbackX != fallbackX;
}
