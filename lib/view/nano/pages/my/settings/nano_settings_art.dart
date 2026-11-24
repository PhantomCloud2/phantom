import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Nano 设置页面梦幻渐变与氛围光球背景
class NanoSettingsBackground extends StatelessWidget {
  final Widget child;

  const NanoSettingsBackground({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgA = isDark ? const Color(0xFF130F24) : const Color(0xFFFAF8FF);
    final bgB = isDark ? const Color(0xFF0E0B1C) : const Color(0xFFF2EEFF);

    final orb1 = isDark ? const Color(0x617C4DFF) : const Color(0x47A796FA);
    final orb2 = isDark ? const Color(0x383B82F6) : const Color(0x4D93C5FD);
    final orb3 = isDark ? const Color(0x33B45AF0) : const Color(0x4DDDBEFF);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bgA, bgB],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _SettingsAmbientOrbsPainter(
                orb1: orb1,
                orb2: orb2,
                orb3: orb3,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _SettingsAmbientOrbsPainter extends CustomPainter {
  final Color orb1;
  final Color orb2;
  final Color orb3;

  const _SettingsAmbientOrbsPainter({
    required this.orb1,
    required this.orb2,
    required this.orb3,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Orb 1: 左上角淡紫光晕
    const r1 = 150.0;
    const c1 = Offset(60, 80);
    paint.shader = RadialGradient(
      colors: [
        orb1,
        orb1.withValues(alpha: orb1.a * 0.45),
        orb1.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.5, 1.0],
    ).createShader(Rect.fromCircle(center: c1, radius: r1));
    canvas.drawCircle(c1, r1, paint);

    // Orb 2: 右侧天蓝微光
    final r2 = 130.0;
    final c2 = Offset(size.width + 20, size.height * 0.42);
    paint.shader = RadialGradient(
      colors: [
        orb2,
        orb2.withValues(alpha: orb2.a * 0.45),
        orb2.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.5, 1.0],
    ).createShader(Rect.fromCircle(center: c2, radius: r2));
    canvas.drawCircle(c2, r2, paint);

    // Orb 3: 左下角柔粉光球
    final r3 = 140.0;
    final c3 = Offset(60, size.height + 10);
    paint.shader = RadialGradient(
      colors: [
        orb3,
        orb3.withValues(alpha: orb3.a * 0.45),
        orb3.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.5, 1.0],
    ).createShader(Rect.fromCircle(center: c3, radius: r3));
    canvas.drawCircle(c3, r3, paint);
  }

  @override
  bool shouldRepaint(covariant _SettingsAmbientOrbsPainter oldDelegate) =>
      oldDelegate.orb1 != orb1 ||
      oldDelegate.orb2 != orb2 ||
      oldDelegate.orb3 != orb3;
}

/// Nano 设置页面顶部行星与天体环插画（高精度矢量 CustomPainter 实现）
class NanoSettingsPlanetaryArt extends StatelessWidget {
  final double width;
  final double height;

  const NanoSettingsPlanetaryArt({
    super.key,
    this.width = 200,
    this.height = 160,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: width,
        height: height,
        child: const RepaintBoundary(
          child: CustomPaint(
            size: Size(215, 190),
            painter: _PlanetaryArtPainter(),
          ),
        ),
      ),
    );
  }
}

class _PlanetaryArtPainter extends CustomPainter {
  const _PlanetaryArtPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 原始设计坐标系基于 215 x 190
    final scaleX = size.width / 215.0;
    final scaleY = size.height / 190.0;
    final scale = math.min(scaleX, scaleY);

    canvas.save();
    canvas.scale(scale, scale);

    const planetCenter = Offset(140, 84);
    const planetRadius = 46.0;
    const ringRx = 74.0;
    const ringRy = 22.0;
    const ringAngle = -20 * math.pi / 180;

    // 1. 绘制行星背面土星环 (Back Ring)
    canvas.save();
    canvas.translate(planetCenter.dx, planetCenter.dy);
    canvas.rotate(ringAngle);

    final backRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xF2FFFFFF), Color(0xD9B59AFA)],
      ).createShader(
        Rect.fromCenter(
          center: Offset.zero,
          width: ringRx * 2,
          height: ringRy * 2,
        ),
      );

    // 后半环：从 pi 到 2*pi (上方半圈)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset.zero,
        width: ringRx * 2,
        height: ringRy * 2,
      ),
      math.pi,
      math.pi,
      false,
      backRingPaint,
    );
    canvas.restore();

    // 2. 绘制主星体（带高光偏心渐变球体）
    final planetPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.4),
        radius: 0.9,
        colors: const [
          Color(0xFFFFFFFF),
          Color(0xFFC4ADFF),
          Color(0xFF7A6CF4),
        ],
        stops: const [0.0, 0.38, 1.0],
      ).createShader(
        Rect.fromCircle(center: planetCenter, radius: planetRadius),
      );

    canvas.drawCircle(planetCenter, planetRadius, planetPaint);

    // 3. 绘制行星正面土星环 (Front Ring - 穿过星球前方构建 3D 深度)
    canvas.save();
    canvas.translate(planetCenter.dx, planetCenter.dy);
    canvas.rotate(ringAngle);

    final frontRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFFFF), Color(0xF2B59AFA)],
      ).createShader(
        Rect.fromCenter(
          center: Offset.zero,
          width: ringRx * 2,
          height: ringRy * 2,
        ),
      );

    // 前半环：从 0 到 pi (下方半圈)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset.zero,
        width: ringRx * 2,
        height: ringRy * 2,
      ),
      0,
      math.pi,
      false,
      frontRingPaint,
    );
    canvas.restore();

    // 4. 左下方小卫星 (Moon 1)
    const moon1Center = Offset(48, 140);
    const moon1Radius = 17.0;
    final moon1Paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xE6FFFFFF), Color(0x8CD9CCFF)],
      ).createShader(
        Rect.fromCircle(center: moon1Center, radius: moon1Radius),
      );
    canvas.drawCircle(moon1Center, moon1Radius, moon1Paint);

    final moon1Border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: 0.95);
    canvas.drawCircle(moon1Center, moon1Radius, moon1Border);

    // 5. 右下方小卫星 (Moon 2)
    const moon2Center = Offset(184, 152);
    const moon2Radius = 15.0;
    final moon2Paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.4),
        radius: 0.8,
        colors: const [Color(0xFFFFFFFF), Color(0xFF8FB4FF)],
      ).createShader(
        Rect.fromCircle(center: moon2Center, radius: moon2Radius),
      );
    canvas.drawCircle(moon2Center, moon2Radius, moon2Paint);

    // 6. 钻石星芒 (Sparkles)
    final sparklePaintWhite = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    final sparklePaintLavender = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFC4ADFF);
    final sparklePaintPurple = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFB59AFA);

    _drawSparkle(canvas, const Offset(72, 46), 10.0, sparklePaintWhite);
    _drawSparkle(canvas, const Offset(196, 25.6), 7.0, sparklePaintLavender);
    _drawSparkle(canvas, const Offset(104, 163), 6.0, sparklePaintPurple);

    // 7. 散落圆点星 (Star Dots)
    canvas.drawCircle(const Offset(96, 14), 3.5, sparklePaintWhite);
    canvas.drawCircle(const Offset(206, 108), 3.0, sparklePaintPurple);
    canvas.drawCircle(const Offset(20, 86), 2.5, sparklePaintLavender);

    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path();
    path.moveTo(center.dx, center.dy - r);
    path.quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy);
    path.quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r);
    path.quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy);
    path.quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PlanetaryArtPainter oldDelegate) => false;
}

/// 圆形毛玻璃返回按钮组件（对齐 HTML .back.glass）
class NanoGlassBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final double size;

  const NanoGlassBackButton({
    super.key,
    this.onPressed,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canPop = Navigator.canPop(context);

    if (!canPop && onPressed == null) {
      return const SizedBox.shrink();
    }

    final bg = isDark
        ? const Color(0x66322A5A)
        : const Color(0xB8FFFFFF);
    final border = isDark
        ? const Color(0x2EFFFFFF)
        : const Color(0xF2FFFFFF);
    final iconColor = isDark
        ? const Color(0xFFF4F1FF)
        : const Color(0xFF241C4A);

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C5CF2).withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          if (!isDark)
            const BoxShadow(
              color: Colors.white,
              blurRadius: 0,
              spreadRadius: 1,
              offset: Offset(0, 1),
            ),
        ],
      ),
      child: Material(
        color: bg,
        shape: CircleBorder(
          side: BorderSide(color: border, width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          customBorder: const CircleBorder(),
          mouseCursor: SystemMouseCursors.click,
          hoverColor: const Color(0xFF7C5CF2).withValues(alpha: 0.08),
          splashColor: const Color(0xFF7C5CF2).withValues(alpha: 0.12),
          highlightColor: const Color(0xFF7C5CF2).withValues(alpha: 0.08),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: size * 0.44,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nano 设置页面顶部主标题区（单行居中标题 + 可选毛玻璃返回键 + 右侧行星插画）
class NanoSettingsTopHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final bool showBackButton;

  const NanoSettingsTopHeader({
    super.key,
    required this.title,
    this.onBack,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final canPop = Navigator.canPop(context);
    final shouldShowBack = showBackButton && (canPop || onBack != null);

    return SizedBox(
      height: 56,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 右侧行星天体插画
          const Positioned(
            right: -4,
            top: -4,
            child: NanoSettingsPlanetaryArt(
              width: 108,
              height: 95,
            ),
          ),
          // 左侧返回按钮（移动端二级进入时展示）
          if (shouldShowBack)
            Positioned(
              left: 0,
              child: NanoGlassBackButton(
                onPressed: onBack,
                size: 38,
              ),
            ),
          // 居中单行标题
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nano 二级子页面标准顶部栏（左侧毛玻璃返回键 + 居中标题，对齐 HTML header + .back.glass）
class NanoSubPageHeader extends StatelessWidget {
  final String title;
  final double height;
  final VoidCallback? onBack;

  const NanoSubPageHeader({
    super.key,
    required this.title,
    this.height = 56,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final canPop = Navigator.canPop(context) || onBack != null;

    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (canPop)
            Positioned(
              left: 0,
              child: NanoGlassBackButton(size: 40, onPressed: onBack),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 52),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
