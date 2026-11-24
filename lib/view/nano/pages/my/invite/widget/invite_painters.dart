import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/widgets/nano_dashed_rrect_painter.dart';

/// 绘制金猪存钱罐矢量图（完全基于 邀请好友.html 中的 SVG 矢量路径）
class PiggyBankPainter extends CustomPainter {
  final int rebateRate;
  final String rebateText;

  const PiggyBankPainter({required this.rebateRate, required this.rebateText});

  @override
  void paint(Canvas canvas, Size size) {
    // 原始 SVG viewBox 为 0 0 170 135
    canvas.save();
    final scale = size.width / 170.0;
    canvas.scale(scale);

    // 0. CSS drop-shadow: 0 8px 14px rgba(132,88,240,.25)
    final dropShadowPaint = Paint()
      ..color = const Color(0xFF8458F0).withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(84, 72 + 8), width: 116, height: 88),
      dropShadowPaint,
    );

    // 1. 地面投影: ellipse cx="85" cy="127" rx="50" ry="6" fill="#6d3fe0" opacity=".15"
    final shadowPaint = Paint()
      ..color = const Color(0xFF6D3FE0).withValues(alpha: 0.15);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(85, 127), width: 100, height: 12),
      shadowPaint,
    );

    // 2. 猪腿
    // rect x="52" y="94" width="18" height="26" rx="7" fill="#e9a21f"
    // rect x="100" y="94" width="18" height="26" rx="7" fill="#e9a21f"
    final legPaint = Paint()..color = const Color(0xFFE9A21F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(52, 94, 18, 26),
        const Radius.circular(7),
      ),
      legPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(100, 94, 18, 26),
        const Radius.circular(7),
      ),
      legPaint,
    );

    // 3. 猪尾巴: path d="M30 70q-16-4-12-18q5-9 11-2" fill="none" stroke="#e9a21f" stroke-width="5" stroke-linecap="round"
    final tailPaint = Paint()
      ..color = const Color(0xFFE9A21F)
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final tailPath = Path()
      ..moveTo(30, 70)
      ..quadraticBezierTo(14, 66, 18, 52)
      ..quadraticBezierTo(23, 43, 29, 50);
    canvas.drawPath(tailPath, tailPaint);

    // 4. 猪身体: ellipse cx="84" cy="72" rx="58" ry="44" fill="url(#gb)"
    // gb: linearGradient x1="0" y1="0" x2="0" y2="1" stops #ffe08a -> #f5b335
    final bodyRect = Rect.fromCenter(
      center: const Offset(84, 72),
      width: 116,
      height: 88,
    );
    final bodyGradient = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFE08A), Color(0xFFF5B335)],
    ).createShader(bodyRect);
    canvas.drawOval(bodyRect, Paint()..shader = bodyGradient);

    // 5. 猪耳朵: path d="M96 36l12-22 14 28z" fill="#f2a91f"
    final earPath = Path()
      ..moveTo(96, 36)
      ..lineTo(108, 14)
      ..lineTo(122, 42)
      ..close();
    canvas.drawPath(earPath, Paint()..color = const Color(0xFFF2A91F));

    // 6. 背部高光: ellipse cx="60" cy="54" rx="16" ry="7" fill="#fff" opacity=".35" transform="rotate(-20 60 54)"
    canvas.save();
    canvas.translate(60, 54);
    canvas.rotate(-20 * math.pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 32, height: 14),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.restore();

    // 7. 投币口: rect x="68" y="35" width="30" height="7" rx="3.5" fill="#c98512"
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(68, 35, 30, 7),
        const Radius.circular(3.5),
      ),
      Paint()..color = const Color(0xFFC98512),
    );

    // 8. 正在投入的金币:
    // circle cx="83" cy="20" r="13" fill="url(#gc)" stroke="#f0b232" stroke-width="2.5"
    // gc: linearGradient x1="0" y1="0" x2="1" y2="1" stops #fff0b8 -> #f7c04a
    final coinRect = Rect.fromCircle(center: const Offset(83, 20), radius: 13);
    final gcGradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFF0B8), Color(0xFFF7C04A)],
    ).createShader(coinRect);
    canvas.drawCircle(const Offset(83, 20), 13, Paint()..shader = gcGradient);
    canvas.drawCircle(
      const Offset(83, 20),
      13,
      Paint()
        ..color = const Color(0xFFF0B232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    // 金币内凹槽: rect x="79.5" y="13" width="7" height="14" rx="3.5" fill="#f0b232" opacity=".55"
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(79.5, 13, 7, 14),
        const Radius.circular(3.5),
      ),
      Paint()..color = const Color(0xFFF0B232).withValues(alpha: 0.55),
    );

    // 9. 猪鼻子: ellipse cx="141" cy="78" rx="15" ry="12" fill="#f7c04a"
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(141, 78), width: 30, height: 24),
      Paint()..color = const Color(0xFFF7C04A),
    );
    // 两个鼻孔: circle cx="136" cy="78" r="2.6" & cx="146" cy="78" r="2.6" fill="#b87610"
    final nostrilPaint = Paint()..color = const Color(0xFFB87610);
    canvas.drawCircle(const Offset(136, 78), 2.6, nostrilPaint);
    canvas.drawCircle(const Offset(146, 78), 2.6, nostrilPaint);

    // 10. 眼睛: circle cx="116" cy="62" r="4.2" fill="#3b2a0e" & 高光 cx="117.4" cy="60.6" r="1.2" fill="#fff"
    canvas.drawCircle(
      const Offset(116, 62),
      4.2,
      Paint()..color = const Color(0xFF3B2A0E),
    );
    canvas.drawCircle(
      const Offset(117.4, 60.6),
      1.2,
      Paint()..color = Colors.white,
    );

    // 11. 腮红: circle cx="112" cy="78" r="7" fill="#ff9aa2" opacity=".5"
    canvas.drawCircle(
      const Offset(112, 78),
      7,
      Paint()..color = const Color(0xFFFF9AA2).withValues(alpha: 0.5),
    );

    // 12. 漂浮小金币:
    // circle cx="26" cy="26" r="7" fill="url(#gc)" stroke="#f0b232" stroke-width="2"
    final fc1Rect = Rect.fromCircle(center: const Offset(26, 26), radius: 7);
    canvas.drawCircle(
      const Offset(26, 26),
      7,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF0B8), Color(0xFFF7C04A)],
        ).createShader(fc1Rect),
    );
    canvas.drawCircle(
      const Offset(26, 26),
      7,
      Paint()
        ..color = const Color(0xFFF0B232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // circle cx="150" cy="24" r="5" fill="url(#gc)" stroke="#f0b232" stroke-width="1.8"
    final fc2Rect = Rect.fromCircle(center: const Offset(150, 24), radius: 5);
    canvas.drawCircle(
      const Offset(150, 24),
      5,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF0B8), Color(0xFFF7C04A)],
        ).createShader(fc2Rect),
    );
    canvas.drawCircle(
      const Offset(150, 24),
      5,
      Paint()
        ..color = const Color(0xFFF0B232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // 13. 星光高光: path d="M144 48l2.5 5.5L152 56l-5.5 2.5L144 64l-2.5-5.5L136 56l5.5-2.5z" fill="#fff" opacity=".9"
    final sparklePath = Path()
      ..moveTo(144, 48)
      ..lineTo(146.5, 53.5)
      ..lineTo(152, 56)
      ..lineTo(146.5, 58.5)
      ..lineTo(144, 64)
      ..lineTo(141.5, 58.5)
      ..lineTo(136, 56)
      ..lineTo(141.5, 53.5)
      ..close();
    canvas.drawPath(
      sparklePath,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );

    // 14. 猪身文案: 40% (描边+填充)
    final rateStr = '$rebateRate%';
    final textStyleStroke = TextStyle(
      fontSize: 27,
      fontWeight: FontWeight.w800,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFD98E14),
    );
    final textPainterStroke = TextPainter(
      text: TextSpan(text: rateStr, style: textStyleStroke),
      textDirection: TextDirection.ltr,
    )..layout();
    final textStyleFill = const TextStyle(
      fontSize: 27,
      fontWeight: FontWeight.w800,
      color: Colors.white,
    );
    final textPainterFill = TextPainter(
      text: TextSpan(text: rateStr, style: textStyleFill),
      textDirection: TextDirection.ltr,
    )..layout();

    final baseline = textPainterFill.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final rateOffset = Offset(76 - textPainterFill.width / 2, 88 - baseline);
    textPainterStroke.paint(canvas, rateOffset);
    textPainterFill.paint(canvas, rateOffset);

    // 猪身文案: 返利
    final labelStyle = const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: Color(0xFF8A5300),
    );
    final labelPainter = TextPainter(
      text: TextSpan(text: rebateText, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelBaseline = labelPainter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final labelOffset = Offset(
      76 - labelPainter.width / 2,
      104 - labelBaseline,
    );
    labelPainter.paint(canvas, labelOffset);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PiggyBankPainter oldDelegate) =>
      rebateRate != oldDelegate.rebateRate ||
      rebateText != oldDelegate.rebateText;
}

/// 绘制钱包金币堆矢量图（完全基于 邀请好友.html 中的 SVG 矢量路径）
class CoinsPainter extends CustomPainter {
  const CoinsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 原始 SVG viewBox: 0 0 66 46
    canvas.save();
    final scale = size.width / 66.0;
    canvas.scale(scale);

    final strokePaint = Paint()
      ..color = const Color(0xFFF0B232)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // 底层金币
    canvas.drawRect(
      const Rect.fromLTWH(4, 34, 36, 8),
      Paint()..color = const Color(0xFFF5B335),
    );
    canvas.drawRect(const Rect.fromLTWH(4, 34, 36, 8), strokePaint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 42), width: 36, height: 10),
      Paint()..color = const Color(0xFFF5B335),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 42), width: 36, height: 10),
      strokePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 34), width: 36, height: 10),
      Paint()..color = const Color(0xFFFFD978),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 34), width: 36, height: 10),
      strokePaint,
    );

    // 中间金币
    canvas.drawRect(
      const Rect.fromLTWH(4, 26, 36, 8),
      Paint()..color = const Color(0xFFF5B335),
    );
    canvas.drawRect(const Rect.fromLTWH(4, 26, 36, 8), strokePaint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 26), width: 36, height: 10),
      Paint()..color = const Color(0xFFFFD978),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 26), width: 36, height: 10),
      strokePaint,
    );

    // 顶层金币
    canvas.drawRect(
      const Rect.fromLTWH(4, 18, 36, 8),
      Paint()..color = const Color(0xFFF5B335),
    );
    canvas.drawRect(const Rect.fromLTWH(4, 18, 36, 8), strokePaint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 18), width: 36, height: 10),
      Paint()..color = const Color(0xFFFFE9A0),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(22, 18), width: 36, height: 10),
      strokePaint,
    );

    // 右前倾斜金币:
    // circle cx="52" cy="32" r="10" fill="url(#gc)" stroke="#f0b232" stroke-width="2"
    final frontCoinRect = Rect.fromCircle(
      center: const Offset(52, 32),
      radius: 10,
    );
    final gcGradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFF0B8), Color(0xFFF7C04A)],
    ).createShader(frontCoinRect);
    canvas.drawCircle(const Offset(52, 32), 10, Paint()..shader = gcGradient);
    canvas.drawCircle(
      const Offset(52, 32),
      10,
      Paint()
        ..color = const Color(0xFFF0B232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // 金币内纹理
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(49, 26, 6, 12),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFF0B232).withValues(alpha: 0.5),
    );

    // 紫色星光闪烁: path d="M54 8l2 4.5 4.5 2-4.5 2-2 4.5-2-4.5-4.5-2 4.5-2z" fill="#b79bff"
    final sparklePath = Path()
      ..moveTo(54, 8)
      ..lineTo(56, 12.5)
      ..lineTo(60.5, 14.5)
      ..lineTo(56, 16.5)
      ..lineTo(54, 21)
      ..lineTo(52, 16.5)
      ..lineTo(47.5, 14.5)
      ..lineTo(52, 12.5)
      ..close();
    canvas.drawPath(sparklePath, Paint()..color = const Color(0xFFB79BFF));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CoinsPainter oldDelegate) => false;
}

/// 绘制虚线圆角边框，完美对齐 .field 样式 (border: 1.5px dashed var(--brand))
class DashedRRectPainter extends NanoDashedRRectPainter {
  final double radius;

  const DashedRRectPainter({
    required super.color,
    super.strokeWidth = 1.5,
    this.radius = 20,
    super.dashWidth = 6,
    super.dashSpace = 4,
  }) : super(borderRadius: radius);
}

// ─────────────────────────────────────────────────────────────────────────────
// 原生 SVG 线条图标系列（100% 像素级对齐 邀请好友.html 中的 svg.i 矢量路径）
// ─────────────────────────────────────────────────────────────────────────────

/// 软件下载线框图标: `d="M12 4v11m-5-5l5 5 5-5M5 20h14"`
class DownloadOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const DownloadOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DownloadIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _DownloadIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _DownloadIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 严密复刻 SVG path: `d="M12 4v11m-5-5l5 5 5-5M5 20h14"`
    // 竖直主轴 (12,4)->(12,15)、箭头两翼 (7,10)->(12,15)->(17,10)、底托横线 (5,20)->(19,20)
    final path = Path()
      ..moveTo(12, 4)
      ..lineTo(12, 15)
      ..moveTo(7, 10)
      ..lineTo(12, 15)
      ..lineTo(17, 10)
      ..moveTo(5, 20)
      ..lineTo(19, 20);

    canvas.drawPath(path, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DownloadIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 链条链接线框图标: `d="M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1M14 10a4 4 0 00-5.7 0l-3 3A4 4 0 0011 18.7l1-1"`
class LinkOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const LinkOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LinkIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _LinkIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _LinkIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 严密复刻 SVG path: `d="M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1M14 10a4 4 0 00-5.7 0l-3 3A4 4 0 0011 18.7l1-1"`
    // 环扣 1 (右上环扣)
    final p1 = Path()
      ..moveTo(10, 14)
      ..cubicTo(10.75, 14.76, 11.78, 15.19, 12.85, 15.19)
      ..cubicTo(13.92, 15.19, 14.95, 14.76, 15.70, 14.00)
      ..lineTo(18.70, 11.00)
      ..cubicTo(20.27, 9.43, 20.27, 6.87, 18.70, 5.30)
      ..cubicTo(17.13, 3.73, 14.57, 3.73, 13.00, 5.30)
      ..lineTo(12.00, 6.30);
    canvas.drawPath(p1, paint);

    // 环扣 2 (左下环扣)
    final p2 = Path()
      ..moveTo(14, 10)
      ..cubicTo(13.25, 9.24, 12.22, 8.81, 11.15, 8.81)
      ..cubicTo(10.08, 8.81, 9.05, 9.24, 8.30, 10.00)
      ..lineTo(5.30, 13.00)
      ..cubicTo(3.73, 14.57, 3.73, 17.13, 5.30, 18.70)
      ..cubicTo(6.87, 20.27, 9.43, 20.27, 11.00, 18.70)
      ..lineTo(12.00, 17.70);
    canvas.drawPath(p2, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LinkIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 地球网页线框图标: `<circle cx="12" cy="12" r="9"/>`
class GlobeOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const GlobeOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlobeIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _GlobeIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _GlobeIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 外圈圆
    canvas.drawCircle(const Offset(12, 12), 9, paint);
    // 赤道横线
    canvas.drawLine(const Offset(3, 12), const Offset(21, 12), paint);
    // 右半经线弧
    final arc1 = Path()
      ..moveTo(12, 3)
      ..cubicTo(15, 6, 15, 18, 12, 21);
    canvas.drawPath(arc1, paint);
    // 左半经线弧
    final arc2 = Path()
      ..moveTo(12, 3)
      ..cubicTo(9, 6, 9, 18, 12, 21);
    canvas.drawPath(arc2, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlobeIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 手机设备线框图标
class SmartphoneOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const SmartphoneOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PhoneIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _PhoneIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _PhoneIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 手机外轮廓
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 3, 10, 18),
        const Radius.circular(2.5),
      ),
      paint,
    );
    // 底部 Home 横线
    canvas.drawLine(const Offset(11, 18), const Offset(13, 18), paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PhoneIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 划转双向箭头线框图标
class TransferOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const TransferOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TransferIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _TransferIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _TransferIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 上行向右箭头
    final p1 = Path()
      ..moveTo(4, 8)
      ..lineTo(18, 8)
      ..lineTo(14, 4);
    canvas.drawPath(p1, paint);

    // 下行向左箭头
    final p2 = Path()
      ..moveTo(20, 16)
      ..lineTo(6, 16)
      ..lineTo(10, 20);
    canvas.drawPath(p2, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TransferIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 提现银行卡线框图标
class WithdrawOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const WithdrawOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WithdrawIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _WithdrawIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _WithdrawIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 卡片轮廓
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 6, 18, 12),
        const Radius.circular(2),
      ),
      paint,
    );
    // 卡芯圆点
    canvas.drawCircle(const Offset(12, 12), 2.5, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WithdrawIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 钱包标题线框图标
class WalletHeaderOutlineIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const WalletHeaderOutlineIcon({
    super.key,
    this.size = 19,
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WalletIconPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _WalletIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _WalletIconPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 上盖
    final p1 = Path()
      ..moveTo(4, 7)
      ..arcToPoint(const Offset(6, 5), radius: const Radius.circular(2))
      ..lineTo(18, 5)
      ..lineTo(18, 9);
    canvas.drawPath(p1, paint);

    // 钱包主体
    final p2 = Path()
      ..moveTo(4, 7)
      ..lineTo(4, 17)
      ..arcToPoint(const Offset(6, 19), radius: const Radius.circular(2))
      ..lineTo(20, 19)
      ..lineTo(20, 9)
      ..lineTo(6, 9)
      ..arcToPoint(const Offset(4, 7), radius: const Radius.circular(2));
    canvas.drawPath(p2, paint);

    // 锁扣圆点
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(16, 14), 1.2, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WalletIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}
