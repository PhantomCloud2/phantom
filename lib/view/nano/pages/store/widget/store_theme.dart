import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_dashed_rrect_painter.dart';

/// Nano 订购中心深浅色自适应调色板
class NanoStorePalette {
  final bool isDark;
  final Color primary;
  final Color primaryDeep;
  final Color primarySoft;
  final Color primaryLine;
  final Color background;
  final Color card;
  final Color text;
  final Color textSub;
  final Color textMute;
  final Color red;
  final Color redBg;
  final Color green;
  final Color greenBg;
  final Color neutralChipBg;
  final Color soldOutBg;
  final Color soldOutBorder;
  final Color soldOutText;
  final Color soldOutTagBg;
  final Color soldOutTagText;
  final Color soldOutNoticeBg;
  final LinearGradient btnGradient;
  final Color btnShadow;
  final LinearGradient selectedPlanGradient;
  final LinearGradient pageBackground;
  final LinearGradient titleGradient;

  const NanoStorePalette({
    required this.isDark,
    required this.primary,
    required this.primaryDeep,
    required this.primarySoft,
    required this.primaryLine,
    required this.background,
    required this.card,
    required this.text,
    required this.textSub,
    required this.textMute,
    required this.red,
    required this.redBg,
    required this.green,
    required this.greenBg,
    required this.neutralChipBg,
    required this.soldOutBg,
    required this.soldOutBorder,
    required this.soldOutText,
    required this.soldOutTagBg,
    required this.soldOutTagText,
    required this.soldOutNoticeBg,
    required this.btnGradient,
    required this.btnShadow,
    required this.selectedPlanGradient,
    required this.pageBackground,
    required this.titleGradient,
  });

  static const NanoStorePalette light = NanoStorePalette(
    isDark: false,
    primary: NanoStoreTheme.primary,
    primaryDeep: NanoStoreTheme.primaryDeep,
    primarySoft: NanoStoreTheme.primarySoft,
    primaryLine: NanoStoreTheme.primaryLine,
    background: NanoStoreTheme.background,
    card: NanoStoreTheme.card,
    text: NanoStoreTheme.text,
    textSub: NanoStoreTheme.textSub,
    textMute: NanoStoreTheme.textMute,
    red: NanoStoreTheme.red,
    redBg: NanoStoreTheme.redBg,
    green: NanoStoreTheme.green,
    greenBg: Color(0xFFE8F7F0),
    neutralChipBg: Color(0x0D000000),
    soldOutBg: NanoStoreTheme.soldOutBg,
    soldOutBorder: NanoStoreTheme.soldOutBorder,
    soldOutText: NanoStoreTheme.soldOutText,
    soldOutTagBg: NanoStoreTheme.soldOutTagBg,
    soldOutTagText: NanoStoreTheme.soldOutTagText,
    soldOutNoticeBg: NanoStoreTheme.soldOutNoticeBg,
    btnGradient: NanoStoreTheme.btnGradient,
    btnShadow: NanoColors.storeBtnShadow,
    selectedPlanGradient: NanoStoreTheme.selectedPlanGradient,
    pageBackground: NanoStoreTheme.pageBackground,
    titleGradient: NanoStoreTheme.titleGradient,
  );

  static const NanoStorePalette dark = NanoStorePalette(
    isDark: true,
    primary: Color(0xFF9C7EFF),
    primaryDeep: Color(0xFFB59FFF),
    primarySoft: Color(0xFF282048),
    primaryLine: Color(0xFF352C5A),
    background: Color(0xFF0E0B1C),
    card: Color(0xFF1C1732),
    text: Color(0xFFF4F1FF),
    textSub: Color(0xFFB0A8D0),
    textMute: Color(0xFF837BA3),
    red: Color(0xFFFB7185),
    redBg: Color(0xFF3A1922),
    green: Color(0xFF34D399),
    greenBg: Color(0xFF143326),
    neutralChipBg: Color(0xFF292246),
    soldOutBg: Color(0xFF272142),
    soldOutBorder: Color(0xFF3E3566),
    soldOutText: Color(0xFF9E95C2),
    soldOutTagBg: Color(0xFF2F274F),
    soldOutTagText: Color(0xFFB7AED9),
    soldOutNoticeBg: Color(0xFF241D40),
    btnGradient: NanoColors.storeBtnGradientDark,
    btnShadow: NanoColors.storeBtnShadowDark,
    selectedPlanGradient: LinearGradient(
      colors: [Color(0xFF2B2152), Color(0xFF1E1838)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    pageBackground: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF201642),
        Color(0xFF130F24),
        Color(0xFF0E0B1C),
      ],
      stops: [0.0, 0.35, 1.0],
    ),
    titleGradient: LinearGradient(
      colors: [Color(0xFFDCD2FF), Color(0xFFA78BFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );
}

/// Nano 订购中心专属设计规范与调色板（100% 对齐 Nano 订购中心.html）
class NanoStoreTheme {
  const NanoStoreTheme._();

  static NanoStorePalette of(BuildContext context) {
    return NanoPalette.of(context).isDark
        ? NanoStorePalette.dark
        : NanoStorePalette.light;
  }

  static const Color primary = NanoColors.storePrimary;
  static const Color primaryDeep = NanoColors.primaryPurple;
  static const Color primarySoft = NanoColors.lightPurple;
  static const Color primaryLine = Color(0xFFE2DCFA);
  static const Color background = Color(0xFFFAF8FF);
  static const Color card = Colors.white;
  static const Color text = Color(0xFF26233A);
  static const Color textSub = Color(0xFF6F6A8A);
  static const Color textMute = Color(0xFFA09BB8);
  static const Color red = Color(0xFFE5484D);
  static const Color redBg = Color(0xFFFEEBEC);
  static const Color green = Color(0xFF1F9D6B);
  static const Color btn1 = NanoColors.storeBtn1;
  static const Color btn2 = NanoColors.storeBtn2;

  /// 售罄态浅紫灰色调（增强对比度与轮廓感）
  static const Color soldOutBg = Color(0xFFD6CEE8); // 纯正清晰的浅紫灰按钮底色
  static const Color soldOutBorder = Color(0xFFC0B4DE); // 浅紫灰精致边框
  static const Color soldOutText = Color(0xFF574C78); // 高对比度深紫灰文字
  static const Color soldOutTagBg = Color(0xFFD4CCEA); // 浅紫灰角标底色
  static const Color soldOutTagText = Color(0xFF534873); // 浅紫灰角标文字
  static const Color soldOutNoticeBg = Color(0xFFF4F0FA); // 套餐卡内售罄通知浅底色

  static const LinearGradient btnGradient = NanoColors.storeBtnGradient;

  static const LinearGradient selectedPlanGradient = LinearGradient(
    colors: [Color(0xFFF1EEFF), Colors.white],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// 页面背景渐变（100% 对齐 HTML --fx 的顶部浅紫自然光晕）
  static const LinearGradient pageBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFEFE8FD), // 顶部淡紫自然光晕
      Color(0xFFF7F4FE), // 中上过渡浅紫
      Color(0xFFFAF8FF), // 底部
    ],
    stops: [0.0, 0.35, 1.0],
  );

  /// 标题文字渐变（100% 对齐 HTML h1 的 linear-gradient(135deg, var(--p-deep), var(--p))）
  static const LinearGradient titleGradient = LinearGradient(
    colors: [primaryDeep, primary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Nano 专属紫色渐变文字组件（还原 HTML h1 的渐变紫文字效果）
class NanoGradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Gradient? gradient;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const NanoGradientText(
    this.text, {
    super.key,
    required this.style,
    this.gradient,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveGradient =
        gradient ?? NanoStoreTheme.of(context).titleGradient;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => effectiveGradient.createShader(
        Rect.fromLTWH(0, 0, bounds.width, bounds.height),
      ),
      child: Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}

/// Nano 订购中心品牌徽标（100% 对齐 HTML .brand .logo 规范：38x38 渐变圆角 + ✦ + 柔和投影）
class NanoBrandLogo extends StatelessWidget {
  final double size;
  final double borderRadius;

  const NanoBrandLogo({
    super.key,
    this.size = 38,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final st = NanoStoreTheme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: st.btnGradient,
        boxShadow: [
          BoxShadow(
            color: st.isDark
                ? NanoColors.storeBtnShadowDark
                : NanoStoreTheme.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '✦',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.48,
          height: 1,
        ),
      ),
    );
  }
}

/// 商城空态 / 错误态通用的渐变胶囊重试按钮
class NanoStoreRetryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const NanoStoreRetryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final st = NanoStoreTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: st.btnGradient,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: st.btnShadow,
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          minimumSize: const Size(0, 44),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// 虚线边框绘制器（还原 HTML .swap 的 1.5px dashed var(--p) 边框）
class DashedBorderPainter extends NanoDashedRRectPainter {
  const DashedBorderPainter({
    required super.color,
    super.strokeWidth = 1.5,
    super.dashWidth = 5.0,
    super.dashSpace = 3.5,
    super.borderRadius = 12.0,
  });
}

/// 纯矢量星座与星象图标绘制器（100% 对齐 HTML 原型设计，彻底杜绝系统 Emoji 与色块）
class ConstellationVectorPainter extends CustomPainter {
  final String type;
  final Color color;

  const ConstellationVectorPainter({
    required this.type,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sX = size.width / 18.0;
    final sY = size.height / 18.0;

    final strokePaint = Paint()
      ..color = color
      ..strokeWidth = 1.8 * sX
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (type) {
      case 'traffic_pack':
      case 'traffic':
      case 'lightning':
      case 'bolt':
        // 流量包（⚡ 闪电矢量图形，100% 对齐 HTML 中的 SVG path: M13 2L4 14h7l-1 8 9-12h-7z）
        final bX = size.width / 24.0;
        final bY = size.height / 24.0;
        final bolt = Path()
          ..moveTo(13.0 * bX, 2.0 * bY)
          ..lineTo(4.0 * bX, 14.0 * bY)
          ..lineTo(11.0 * bX, 14.0 * bY)
          ..lineTo(10.0 * bX, 22.0 * bY)
          ..lineTo(19.0 * bX, 10.0 * bY)
          ..lineTo(12.0 * bX, 10.0 * bY)
          ..close();
        canvas.drawPath(bolt, fillPaint);
        break;

      case 'orion':
      case 'orion_belt':
        // 100% 还原 HTML 中的猎户座三连星腰带 SVG
        canvas.drawCircle(Offset(3.5 * sX, 13.5 * sY), 1.9 * sX, fillPaint);
        canvas.drawCircle(Offset(9.0 * sX, 9.0 * sY), 1.9 * sX, fillPaint);
        canvas.drawCircle(Offset(14.5 * sX, 4.5 * sY), 1.9 * sX, fillPaint);
        break;

      case 'aries':
        // 白羊座（♈ 羊角矢量曲线）
        final leftHorn = Path()
          ..moveTo(9.0 * sX, 15.5 * sY)
          ..cubicTo(8.5 * sX, 9.5 * sY, 4.0 * sX, 4.0 * sY, 3.5 * sX, 7.0 * sY)
          ..cubicTo(3.2 * sX, 9.0 * sY, 5.2 * sX, 10.0 * sY, 6.2 * sX, 8.5 * sY);
        final rightHorn = Path()
          ..moveTo(9.0 * sX, 15.5 * sY)
          ..cubicTo(9.5 * sX, 9.5 * sY, 14.0 * sX, 4.0 * sY, 14.5 * sX, 7.0 * sY)
          ..cubicTo(14.8 * sX, 9.0 * sY, 12.8 * sX, 10.0 * sY, 11.8 * sX, 8.5 * sY);
        canvas.drawPath(leftHorn, strokePaint);
        canvas.drawPath(rightHorn, strokePaint);
        break;

      case 'pisces':
        // 双鱼座（♓ 左右双弧连接横梁）
        final leftArc = Path()
          ..moveTo(5.0 * sX, 3.5 * sY)
          ..cubicTo(7.2 * sX, 7.0 * sY, 7.2 * sX, 11.0 * sY, 5.0 * sX, 14.5 * sY);
        final rightArc = Path()
          ..moveTo(13.0 * sX, 3.5 * sY)
          ..cubicTo(10.8 * sX, 7.0 * sY, 10.8 * sX, 11.0 * sY, 13.0 * sX, 14.5 * sY);
        canvas.drawPath(leftArc, strokePaint);
        canvas.drawPath(rightArc, strokePaint);
        canvas.drawLine(
          Offset(3.2 * sX, 9.0 * sY),
          Offset(14.8 * sX, 9.0 * sY),
          strokePaint,
        );
        break;

      case 'sagittarius':
        // 射手座（♐ 斜向长箭与交叉梁）
        canvas.drawLine(
          Offset(3.5 * sX, 14.5 * sY),
          Offset(14.5 * sX, 3.5 * sY),
          strokePaint,
        );
        final arrowHead = Path()
          ..moveTo(8.5 * sX, 3.5 * sY)
          ..lineTo(14.5 * sX, 3.5 * sY)
          ..lineTo(14.5 * sX, 9.5 * sY);
        canvas.drawPath(arrowHead, strokePaint);
        canvas.drawLine(
          Offset(6.0 * sX, 7.5 * sY),
          Offset(10.5 * sX, 12.0 * sY),
          strokePaint,
        );
        break;

      case 'taurus':
        // 金牛座（♉ 底部圆环 + 顶部牛角）
        canvas.drawCircle(Offset(9.0 * sX, 11.5 * sY), 3.8 * sX, strokePaint);
        final horns = Path()
          ..moveTo(4.0 * sX, 4.0 * sY)
          ..cubicTo(6.0 * sX, 7.5 * sY, 12.0 * sX, 7.5 * sY, 14.0 * sX, 4.0 * sY);
        canvas.drawPath(horns, strokePaint);
        break;

      case 'gemini':
        // 双子座（♊ 罗马数字 II）
        canvas.drawLine(Offset(4.5 * sX, 3.5 * sY), Offset(13.5 * sX, 3.5 * sY), strokePaint);
        canvas.drawLine(Offset(4.5 * sX, 14.5 * sY), Offset(13.5 * sX, 14.5 * sY), strokePaint);
        canvas.drawLine(Offset(6.8 * sX, 3.5 * sY), Offset(6.8 * sX, 14.5 * sY), strokePaint);
        canvas.drawLine(Offset(11.2 * sX, 3.5 * sY), Offset(11.2 * sX, 14.5 * sY), strokePaint);
        break;

      case 'cancer':
        // 巨蟹座（♋）
        canvas.drawCircle(Offset(6.0 * sX, 6.0 * sY), 2.5 * sX, strokePaint);
        final topArm = Path()
          ..moveTo(6.0 * sX, 3.5 * sY)
          ..cubicTo(11.0 * sX, 3.5 * sY, 14.5 * sX, 6.0 * sY, 14.5 * sX, 8.5 * sY);
        canvas.drawPath(topArm, strokePaint);
        canvas.drawCircle(Offset(12.0 * sX, 12.0 * sY), 2.5 * sX, strokePaint);
        final botArm = Path()
          ..moveTo(12.0 * sX, 14.5 * sY)
          ..cubicTo(7.0 * sX, 14.5 * sY, 3.5 * sX, 12.0 * sY, 3.5 * sX, 9.5 * sY);
        canvas.drawPath(botArm, strokePaint);
        break;

      case 'leo':
        // 狮子座（♌）
        canvas.drawCircle(Offset(6.0 * sX, 11.5 * sY), 2.6 * sX, strokePaint);
        final mane = Path()
          ..moveTo(8.5 * sX, 10.5 * sY)
          ..cubicTo(10.5 * sX, 4.0 * sY, 14.5 * sX, 4.0 * sY, 14.5 * sX, 9.0 * sY)
          ..cubicTo(14.5 * sX, 13.5 * sY, 12.0 * sX, 15.0 * sY, 14.5 * sX, 15.0 * sY);
        canvas.drawPath(mane, strokePaint);
        break;

      case 'virgo':
        // 处女座（♍）
        final virgo = Path()
          ..moveTo(4.0 * sX, 14.5 * sY)
          ..lineTo(4.0 * sX, 6.0 * sY)
          ..cubicTo(4.0 * sX, 4.0 * sY, 7.5 * sX, 4.0 * sY, 7.5 * sX, 6.0 * sY)
          ..lineTo(7.5 * sX, 14.5 * sY)
          ..moveTo(7.5 * sX, 6.0 * sY)
          ..cubicTo(7.5 * sX, 4.0 * sY, 11.0 * sX, 4.0 * sY, 11.0 * sX, 6.0 * sY)
          ..lineTo(11.0 * sX, 14.5 * sY)
          ..moveTo(11.0 * sX, 9.0 * sY)
          ..cubicTo(14.5 * sX, 8.5 * sY, 15.0 * sX, 14.5 * sY, 12.0 * sX, 15.5 * sY);
        canvas.drawPath(virgo, strokePaint);
        break;

      case 'libra':
        // 天秤座（♎）
        canvas.drawLine(Offset(3.5 * sX, 14.5 * sY), Offset(14.5 * sX, 14.5 * sY), strokePaint);
        final scale = Path()
          ..moveTo(3.5 * sX, 11.0 * sY)
          ..lineTo(6.5 * sX, 11.0 * sY)
          ..arcToPoint(
            Offset(11.5 * sX, 11.0 * sY),
            radius: Radius.circular(3.0 * sX),
            clockwise: false,
          )
          ..lineTo(14.5 * sX, 11.0 * sY);
        canvas.drawPath(scale, strokePaint);
        break;

      case 'scorpio':
        // 天蝎座（♏）
        final scorpio = Path()
          ..moveTo(4.0 * sX, 14.5 * sY)
          ..lineTo(4.0 * sX, 6.0 * sY)
          ..cubicTo(4.0 * sX, 4.0 * sY, 7.5 * sX, 4.0 * sY, 7.5 * sX, 6.0 * sY)
          ..lineTo(7.5 * sX, 14.5 * sY)
          ..moveTo(7.5 * sX, 6.0 * sY)
          ..cubicTo(7.5 * sX, 4.0 * sY, 11.0 * sX, 4.0 * sY, 11.0 * sX, 6.0 * sY)
          ..lineTo(11.0 * sX, 12.0 * sY)
          ..cubicTo(11.0 * sX, 14.5 * sY, 13.5 * sX, 14.5 * sY, 14.5 * sX, 12.5 * sY);
        canvas.drawPath(scorpio, strokePaint);
        // 尾钩箭头
        final stinger = Path()
          ..moveTo(12.5 * sX, 12.5 * sY)
          ..lineTo(14.5 * sX, 12.5 * sY)
          ..lineTo(14.5 * sX, 14.5 * sY);
        canvas.drawPath(stinger, strokePaint);
        break;

      case 'capricorn':
        // 摩羯座（♑）
        final capricorn = Path()
          ..moveTo(4.0 * sX, 4.0 * sY)
          ..lineTo(6.5 * sX, 14.5 * sY)
          ..lineTo(9.5 * sX, 5.0 * sY)
          ..cubicTo(12.5 * sX, 5.0 * sY, 14.5 * sX, 8.0 * sY, 14.5 * sX, 10.5 * sY)
          ..cubicTo(14.5 * sX, 13.5 * sY, 11.5 * sX, 14.5 * sY, 11.5 * sX, 12.5 * sY)
          ..cubicTo(11.5 * sX, 10.5 * sY, 14.5 * sX, 11.5 * sY, 14.5 * sX, 14.5 * sY);
        canvas.drawPath(capricorn, strokePaint);
        break;

      case 'aquarius':
        // 水瓶座（♒ 双波浪纹）
        final wave1 = Path()
          ..moveTo(3.5 * sX, 7.0 * sY)
          ..lineTo(5.5 * sX, 5.0 * sY)
          ..lineTo(9.0 * sX, 8.0 * sY)
          ..lineTo(12.5 * sX, 5.0 * sY)
          ..lineTo(14.5 * sX, 7.0 * sY);
        final wave2 = Path()
          ..moveTo(3.5 * sX, 12.5 * sY)
          ..lineTo(5.5 * sX, 10.5 * sY)
          ..lineTo(9.0 * sX, 13.5 * sY)
          ..lineTo(12.5 * sX, 10.5 * sY)
          ..lineTo(14.5 * sX, 12.5 * sY);
        canvas.drawPath(wave1, strokePaint);
        canvas.drawPath(wave2, strokePaint);
        break;

      case 'star':
      default:
        // 四角菱星璀璨标（适用于通用或自定义套餐）
        final star = Path()
          ..moveTo(9.0 * sX, 2.0 * sY)
          ..cubicTo(9.0 * sX, 6.5 * sY, 11.5 * sX, 9.0 * sY, 16.0 * sX, 9.0 * sY)
          ..cubicTo(11.5 * sX, 9.0 * sY, 9.0 * sX, 11.5 * sY, 9.0 * sX, 16.0 * sY)
          ..cubicTo(9.0 * sX, 11.5 * sY, 6.5 * sX, 9.0 * sY, 2.0 * sX, 9.0 * sY)
          ..cubicTo(6.5 * sX, 9.0 * sY, 9.0 * sX, 6.5 * sY, 9.0 * sX, 2.0 * sY)
          ..close();
        canvas.drawPath(star, fillPaint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant ConstellationVectorPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}

/// 兼容保留旧命名以防外部引用
typedef OrionBeltPainter = ConstellationVectorPainter;

/// 套餐纯矢量图标组件（完全对齐 HTML 设计规范，支持 white / primary 任意自适应填色）
class NanoPlanIconWidget extends StatelessWidget {
  final String iconChar;
  final Color color;
  final double size;

  const NanoPlanIconWidget({
    super.key,
    required this.iconChar,
    required this.color,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: ConstellationVectorPainter(
          type: iconChar,
          color: color,
        ),
      ),
    );
  }
}

/// Nano 套餐图标徽标卡片（统一商城选中态、连接界面、用户中心视觉规范）
class NanoPlanIconCard extends StatelessWidget {
  final String iconChar;
  final double size;
  final double iconSize;
  final double borderRadius;
  final bool isSelected;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;

  const NanoPlanIconCard({
    super.key,
    required this.iconChar,
    this.size = 34,
    this.iconSize = 18,
    this.borderRadius = 11,
    this.isSelected = true,
    this.gradient,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final st = NanoStoreTheme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: gradient ?? (isSelected ? st.btnGradient : null),
        color: gradient == null && !isSelected ? st.primarySoft : null,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: boxShadow ??
            (isSelected
                ? const [
                    BoxShadow(
                      color: Color(0x33805DF6),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ]
                : null),
      ),
      alignment: Alignment.center,
      child: NanoPlanIconWidget(
        iconChar: iconChar,
        color: isSelected ? Colors.white : st.primaryDeep,
        size: iconSize,
      ),
    );
  }
}

/// 套餐标签微药丸徽标（与 用户中心.html .pn b em 视觉完全对齐：浅紫背景 + 主紫色字 + 99px 圆角）
class NanoPlanTagPill extends StatelessWidget {
  final String label;

  const NanoPlanTagPill({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF2B224C) : const Color(0xFFF0EAFF),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: p.isDark ? const Color(0xFFC4B2FF) : const Color(0xFF7C5CF5),
          height: 1.2,
        ),
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

/// 套餐视觉元数据解析封装（带高性能内存缓存与动态折扣计算）
class NanoPlanMeta {
  final Plan plan;
  final String iconChar;
  final String tagline;
  final String? hotTag;
  final int devices;
  final String speedText;
  final String? tip;

  const NanoPlanMeta({
    required this.plan,
    required this.iconChar,
    required this.tagline,
    this.hotTag,
    required this.devices,
    required this.speedText,
    this.tip,
  });

  int get id => plan.id;
  String get name => plan.name;
  int get trafficGB => plan.transferEnable;
  double get monthPrice => (plan.monthPrice ?? 0) / 100.0;

  bool get hasMonthPrice => plan.monthPrice != null && plan.monthPrice! > 0;
  bool get hasYearPrice => plan.yearPrice != null && plan.yearPrice! > 0;
  bool get hasResetPrice => plan.resetPrice != null && plan.resetPrice! > 0;

  double get yearPrice {
    if (hasYearPrice) {
      return plan.yearPrice! / 100.0;
    }
    // 若后端未配置年付优惠价，且有月付，则按12个月原价计算，绝不生成虚假折扣
    if (hasMonthPrice) {
      return (monthPrice * 12 * 100).round() / 100.0;
    }
    return plan.firstAvailablePrice?.priceInYuan ?? 0.0;
  }

  double get resetPrice => hasResetPrice ? plan.resetPrice! / 100.0 : 0.0;

  /// 是否有年付折扣（年付实际金额低于12个月月付原价）
  bool get hasDiscount {
    final orig = monthPrice * 12;
    return orig > 0 && yearPrice > 0 && yearPrice < orig;
  }

  /// 年付节省金额
  double get yearlySavings {
    final orig = monthPrice * 12;
    return (orig - yearPrice).clamp(0.0, double.infinity);
  }

  /// 真实计算年付折扣率（例如 8.0折、8.5折）
  double get discountRate {
    final orig = monthPrice * 12;
    if (orig <= 0 || yearPrice <= 0 || yearPrice >= orig) return 10.0;
    return (yearPrice / orig) * 10.0;
  }

  /// 年付折扣标签文案（若无折扣则返回 null）
  String? get discountChipLabel {
    if (!hasDiscount) return null;
    final rate = discountRate;
    if (rate <= 0 || rate >= 10.0) return null;

    if (LocaleSettings.currentLocale == AppLocale.en) {
      final offPercent = ((10.0 - rate) * 10).round();
      return t.store.taglines.discount(n: '$offPercent');
    }

    final rounded = (rate * 10).round() / 10.0;
    final numStr = (rounded - rounded.toInt()).abs() < 0.05
        ? '${rounded.toInt()}'
        : rounded.toStringAsFixed(1);
    return t.store.taglines.discount(n: numStr);
  }

  // 内存轻量解析缓存，根据语言环境与套餐 ID 隔离，确保语言切换时文案实时更新
  static final Map<String, NanoPlanMeta> _cache = {};

  /// 工厂构造器：自动根据后端数据推断视觉元素（内置缓存）
  factory NanoPlanMeta.fromPlan(Plan plan) {
    final cacheKey = '${LocaleSettings.currentLocale.name}_${plan.id}';
    if (_cache.containsKey(cacheKey)) {
      final cached = _cache[cacheKey]!;
      if (identical(cached.plan, plan)) {
        return cached;
      }
    }

    final name = plan.name;
    final content = plan.content ?? '';

    // 轻量正则表达式清洗 HTML 标签（比构建完整 HTML5 DOM 树快 100 倍）
    final plainContent = content
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .trim();

    // 默认速度文本（真实读取后端速度限制）
    final speed = (plan.speedLimit != null && plan.speedLimit! > 0)
        ? '${plan.speedLimit}M'
        : t.store.card.unlimitedSpeed;

    // 设备数解析：优先读取后端套餐原生 device_limit，若未配置则兜底从 content 描述中正则解析，缺省为 3
    int dev = (plan.deviceLimit != null && plan.deviceLimit! >= 0)
        ? plan.deviceLimit!
        : 3;
    if (plan.deviceLimit == null) {
      final devMatch = RegExp(r'(\d+)\s*(?:台|个)?(?:设备|客户端|同时在线)').firstMatch(plainContent);
      if (devMatch != null) {
        dev = int.tryParse(devMatch.group(1)!) ?? 3;
      }
    }

    // 套餐卡片介绍写死为极简固定一句话（100% 对齐 HTML 原型设计规范，避免后端长文本撑高方卡）
    NanoPlanMeta meta;
    final lowerName = name.toLowerCase();
    if (name.contains('流量') || name.contains('重置包') || lowerName.contains('traffic')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'traffic_pack',
        tagline: t.store.taglines.trafficPack,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('猎户') || lowerName.contains('orion')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'orion',
        tagline: t.store.taglines.orion,
        devices: dev,
        speedText: speed,
        tip: t.store.taglines.orionTip,
      );
    } else if (name.contains('白羊') || name.contains('牡羊') || lowerName.contains('aries')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'aries',
        tagline: t.store.taglines.aries,
        hotTag: t.store.taglines.bestValue,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('双鱼') || lowerName.contains('pisces')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'pisces',
        tagline: t.store.taglines.pisces,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('射手') || name.contains('人马') || lowerName.contains('sagittarius')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'sagittarius',
        tagline: t.store.taglines.sagittarius,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('金牛') || lowerName.contains('taurus')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'taurus',
        tagline: t.store.taglines.taurus,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('双子') || lowerName.contains('gemini')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'gemini',
        tagline: t.store.taglines.gemini,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('巨蟹') || lowerName.contains('cancer')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'cancer',
        tagline: t.store.taglines.cancer,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('狮子') || lowerName.contains('leo')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'leo',
        tagline: t.store.taglines.leo,
        hotTag: t.store.taglines.hot,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('处女') || lowerName.contains('virgo')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'virgo',
        tagline: t.store.taglines.virgo,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('天秤') || lowerName.contains('libra')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'libra',
        tagline: t.store.taglines.libra,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('天蝎') || lowerName.contains('scorpio')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'scorpio',
        tagline: t.store.taglines.scorpio,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('摩羯') || name.contains('山羊') || lowerName.contains('capricorn')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'capricorn',
        tagline: t.store.taglines.capricorn,
        devices: dev,
        speedText: speed,
      );
    } else if (name.contains('水瓶') || name.contains('宝瓶') || lowerName.contains('aquarius')) {
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: 'aquarius',
        tagline: t.store.taglines.aquarius,
        devices: dev,
        speedText: speed,
      );
    } else {
      const fallbackIcons = [
        'aries', 'taurus', 'gemini', 'cancer', 'leo', 'virgo',
        'libra', 'scorpio', 'sagittarius', 'capricorn', 'aquarius', 'pisces', 'star'
      ];
      final chosenIcon = fallbackIcons[plan.id.abs() % fallbackIcons.length];
      meta = NanoPlanMeta(
        plan: plan,
        iconChar: chosenIcon,
        tagline: t.store.taglines.defaultTagline,
        devices: dev,
        speedText: speed,
      );
    }

    _cache[cacheKey] = meta;
    return meta;
  }

  /// 统一解析套餐对应的星座标识（支持 Plan 对象或名称解析，兜底 aries / star）
  static String resolveIconChar(Plan? plan, [String? planName]) {
    if (plan != null) {
      try {
        return NanoPlanMeta.fromPlan(plan).iconChar;
      } catch (_) {}
    }
    final name = plan?.name ?? planName ?? '';
    if (name.contains('流量') || name.contains('重置包')) return 'traffic_pack';
    if (name.contains('猎户')) return 'orion';
    if (name.contains('白羊') || name.contains('牡羊')) return 'aries';
    if (name.contains('双鱼')) return 'pisces';
    if (name.contains('射手') || name.contains('人马')) return 'sagittarius';
    if (name.contains('金牛')) return 'taurus';
    if (name.contains('双子')) return 'gemini';
    if (name.contains('巨蟹')) return 'cancer';
    if (name.contains('狮子')) return 'leo';
    if (name.contains('处女')) return 'virgo';
    if (name.contains('天秤')) return 'libra';
    if (name.contains('天蝎')) return 'scorpio';
    if (name.contains('摩羯') || name.contains('山羊')) return 'capricorn';
    if (name.contains('水瓶') || name.contains('宝瓶')) return 'aquarius';
    return name.isNotEmpty ? 'star' : 'aries';
  }

  /// 统一解析套餐支持的同时在线设备数（与商城 NanoPlanMeta.fromPlan 完全同源）
  /// 当订阅中的 plan 缺少 content 描述且已加载商城目录时，回退从 catalogPlans 按 id 匹配。
  /// 未登录、离线模式或未持有有效名称的套餐时返回 null。
  static int? resolveDevices(
    Plan? plan, {
    bool isLogin = true,
    bool isOffline = false,
    int? planId,
    Iterable<Plan>? catalogPlans,
  }) {
    if (isOffline || !isLogin) return null;
    if (plan != null && plan.name.isNotEmpty) {
      if (plan.deviceLimit == null &&
          (plan.content == null || plan.content!.trim().isEmpty) &&
          catalogPlans != null) {
        for (final candidate in catalogPlans) {
          if (candidate.id == plan.id &&
              candidate.content != null &&
              candidate.content!.trim().isNotEmpty) {
            return NanoPlanMeta.fromPlan(candidate).devices;
          }
        }
      }
      return NanoPlanMeta.fromPlan(plan).devices;
    }
    if (plan != null) return null;
    if (planId != null && catalogPlans != null) {
      for (final candidate in catalogPlans) {
        if (candidate.id == planId && candidate.name.isNotEmpty) {
          return NanoPlanMeta.fromPlan(candidate).devices;
        }
      }
    }
    return null;
  }
}

/// Nano 订购中心周期转换工具（全面支持 V2board / Xboard 8大订阅周期）
class NanoPeriodHelper {
  const NanoPeriodHelper._();

  /// 获取指定月份（默认为当前月）的单月实际天数（平年28天、闰年29天、小月30天、大月31天）
  static int getDaysInCurrentMonth([DateTime? now]) {
    final target = now ?? DateTime.now();
    return DateTime(target.year, target.month + 1, 0).day;
  }

  static String getTitle(String periodKey, [DateTime? now]) {
    switch (periodKey) {
      case 'month_price':
      case 'month':
        return t.store.billingPeriods.monthDays(days: getDaysInCurrentMonth(now));
      case 'quarter_price':
      case 'quarter':
        return t.store.billingPeriods.quarter90;
      case 'half_year_price':
      case 'half_year':
        return t.store.billingPeriods.halfYear180;
      case 'year_price':
      case 'year':
        return t.store.billingPeriods.year365;
      case 'two_year_price':
      case 'two_year':
        return t.store.billingPeriods.twoYear730;
      case 'three_year_price':
      case 'three_year':
        return t.store.billingPeriods.threeYear1095;
      case 'onetime_price':
      case 'onetime':
        return t.store.billingPeriods.onetime;
      case 'reset_price':
      case 'reset':
        return t.store.billingPeriods.reset;
      default:
        return periodKey;
    }
  }

  static String getLabel(String periodKey) {
    switch (periodKey) {
      case 'month_price':
      case 'month':
        return t.store.billingPeriods.month;
      case 'quarter_price':
      case 'quarter':
        return t.store.billingPeriods.quarter;
      case 'half_year_price':
      case 'half_year':
        return t.store.billingPeriods.halfYear;
      case 'year_price':
      case 'year':
        return t.store.billingPeriods.year;
      case 'two_year_price':
      case 'two_year':
        return t.store.billingPeriods.twoYear;
      case 'three_year_price':
      case 'three_year':
        return t.store.billingPeriods.threeYear;
      case 'onetime_price':
      case 'onetime':
        return t.store.billingPeriods.onetimeShort;
      case 'reset_price':
      case 'reset':
        return t.store.billingPeriods.resetShort;
      default:
        return periodKey;
    }
  }

  static String getOrderDescription(String periodKey, [DateTime? now]) {
    switch (periodKey) {
      case 'month_price':
      case 'month':
      case '月付':
        return t.store.billingPeriods.validMonth(days: getDaysInCurrentMonth(now));
      case 'quarter_price':
      case 'quarter':
      case '季付':
        return t.store.billingPeriods.validQuarter;
      case 'half_year_price':
      case 'half_year':
      case '半年付':
        return t.store.billingPeriods.validHalfYear;
      case 'year_price':
      case 'year':
      case '年付':
        return t.store.billingPeriods.validYear;
      case 'two_year_price':
      case 'two_year':
      case '两年付':
        return t.store.billingPeriods.validTwoYear;
      case 'three_year_price':
      case 'three_year':
      case '三年付':
        return t.store.billingPeriods.validThreeYear;
      case 'onetime_price':
      case 'onetime':
      case '一次性':
        return t.store.billingPeriods.validOnetime;
      case 'reset_price':
      case 'reset':
      case '重置流量包':
        return t.store.billingPeriods.validReset;
      default:
        return t.store.billingPeriods.keepExpiry;
    }
  }
}

