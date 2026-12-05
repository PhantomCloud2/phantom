import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';

export 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// 工单模块自适应明暗调色板
@immutable
class NanoTicketColors {
  final bool isDark;
  final Color ink;
  final Color sub;
  final Color body;
  final Color primary;
  final Color primaryDark;
  final List<Color> glassColors;
  final Color glassBorder;
  final List<Color> quotaColors;
  final Color quotaBorder;
  final Color segmentTrack;
  final Color segmentActiveBg;
  final Color track;
  final Color hint;
  final Color quotaSub;
  final Color unreadBorder;
  final Color infoHeaderPrefix;
  final List<Color> bubbleMeGradient;
  final Color bubbleMeBorder;
  final Color bubbleMeText;
  final Color bubbleOtherBg;
  final Color bubbleOtherBorder;
  final List<Color> dockFadeColors;
  final Color dateChipBg;
  final Color dateChipText;
  final Color waitingBg;
  final Color waitingText;

  const NanoTicketColors({
    required this.isDark,
    required this.ink,
    required this.sub,
    required this.body,
    required this.primary,
    required this.primaryDark,
    required this.glassColors,
    required this.glassBorder,
    required this.quotaColors,
    required this.quotaBorder,
    required this.segmentTrack,
    required this.segmentActiveBg,
    required this.track,
    required this.hint,
    required this.quotaSub,
    required this.unreadBorder,
    required this.infoHeaderPrefix,
    required this.bubbleMeGradient,
    required this.bubbleMeBorder,
    required this.bubbleMeText,
    required this.bubbleOtherBg,
    required this.bubbleOtherBorder,
    required this.dockFadeColors,
    required this.dateChipBg,
    required this.dateChipText,
    required this.waitingBg,
    required this.waitingText,
  });

  static const light = NanoTicketColors(
    isDark: false,
    ink: Color(0xFF1D1A2B),
    sub: Color(0xFF6B6680),
    body: Color(0xFF4F4A68),
    primary: Color(0xFF6D3AE0),
    primaryDark: Color(0xFF4B22B5),
    glassColors: [Color(0xE0FFFFFF), Color(0x85FFFFFF)],
    glassBorder: Color(0xF2FFFFFF),
    quotaColors: [Color(0xEBFFFFFF), Color(0xB8E2D5FF)],
    quotaBorder: Color(0xF2FFFFFF),
    segmentTrack: Color(0x176D3AE0),
    segmentActiveBg: Colors.white,
    track: Color(0x246D3AE0),
    hint: Color(0xFF9E9AB0),
    quotaSub: Color(0xFF7A7594),
    unreadBorder: Colors.white,
    infoHeaderPrefix: Color(0xFF5B2BC9),
    bubbleMeGradient: [Color(0xFFEBE1FF), Color(0xFFC2A9FF)],
    bubbleMeBorder: Color(0x8CFFFFFF),
    bubbleMeText: Color(0xFF24194F),
    bubbleOtherBg: Colors.white,
    bubbleOtherBorder: Color(0x1A6D3AE0),
    dockFadeColors: [Color(0x00FBFAFF), Color(0xEEFBFAFF)],
    dateChipBg: Color(0x146D3AE0),
    dateChipText: Color(0xFF5B5672),
    waitingBg: Color(0x1A4F7BFF),
    waitingText: Color(0xFF1B4BC4),
  );

  static const dark = NanoTicketColors(
    isDark: true,
    ink: Color(0xFFF4F1FF),
    sub: Color(0xFF9E97BE),
    body: Color(0xFFC4BEE0),
    primary: Color(0xFFA78BFF),
    primaryDark: Color(0xFFD4C6FF),
    glassColors: [Color(0xEB221C3D), Color(0xD91A1432)],
    glassBorder: Color(0xFF3A3063),
    quotaColors: [Color(0xF0251E46), Color(0xE6191432)],
    quotaBorder: Color(0xFF3A3063),
    segmentTrack: Color(0xFF17132B),
    segmentActiveBg: Color(0xFF2B224B),
    track: Color(0x3DA78BFF),
    hint: Color(0xFF817A9E),
    quotaSub: Color(0xFF9E97BE),
    unreadBorder: Color(0xFF1C1732),
    infoHeaderPrefix: Color(0xFFC4B5FD),
    bubbleMeGradient: [Color(0xFF5A3CC2), Color(0xFF3E268A)],
    bubbleMeBorder: Color(0x4DA78BFF),
    bubbleMeText: Color(0xFFF4F1FF),
    bubbleOtherBg: Color(0xFF221C3A),
    bubbleOtherBorder: Color(0xFF332B54),
    dockFadeColors: [Color(0x000E0B1C), Color(0xF20E0B1C)],
    dateChipBg: Color(0x28A78BFF),
    dateChipText: Color(0xFFB9B2D9),
    waitingBg: Color(0x264F7BFF),
    waitingText: Color(0xFF93B4FF),
  );
}

/// 对齐 HTML 原型的紫白高阶设计规范色
class NanoTicketPalette {
  const NanoTicketPalette._();

  static NanoTicketColors of(BuildContext context) {
    return NanoPalette.of(context).isDark
        ? NanoTicketColors.dark
        : NanoTicketColors.light;
  }
}

/// 优先级视觉映射（旗帜渐变、阴影、胶囊配色）
extension NanoTicketLevelUI on TicketLevel {
  String get label {
    switch (this) {
      case TicketLevel.low:
        return t.ticket.level.low;
      case TicketLevel.medium:
        return t.ticket.level.medium;
      case TicketLevel.high:
        return t.ticket.level.high;
      case TicketLevel.unknown:
        return t.ticket.level.unknown;
    }
  }

  LinearGradient get tileGradient {
    switch (this) {
      case TicketLevel.high:
        return const LinearGradient(
          begin: Alignment(-0.8, -0.6),
          end: Alignment(0.8, 0.6),
          colors: [Color(0xFFFF9A9A), Color(0xFFE5484D)],
        );
      case TicketLevel.medium:
        return const LinearGradient(
          begin: Alignment(-0.8, -0.6),
          end: Alignment(0.8, 0.6),
          colors: [Color(0xFFFFC870), Color(0xFFF08C00)],
        );
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const LinearGradient(
          begin: Alignment(-0.8, -0.6),
          end: Alignment(0.8, 0.6),
          colors: [Color(0xFFB9A0FF), Color(0xFF6D3AE0)],
        );
    }
  }

  Color get tileShadow {
    switch (this) {
      case TicketLevel.high:
        return const Color(0x8CE5484D); // rgba(229,72,77,.55)
      case TicketLevel.medium:
        return const Color(0x8CF08C00); // rgba(240,140,0,.55)
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const Color(0x8C6D3AE0); // rgba(109,58,224,.55)
    }
  }

  Color pillBgFor(bool isDark) {
    if (!isDark) return pillBg;
    switch (this) {
      case TicketLevel.high:
        return const Color(0x33F87171);
      case TicketLevel.medium:
        return const Color(0x33F59E0B);
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const Color(0x33A78BFF);
    }
  }

  Color pillFgFor(bool isDark) {
    if (!isDark) return pillFg;
    switch (this) {
      case TicketLevel.high:
        return const Color(0xFFFCA5A5);
      case TicketLevel.medium:
        return const Color(0xFFFCD34D);
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const Color(0xFFD8B4FE);
    }
  }

  Color get pillBg {
    switch (this) {
      case TicketLevel.high:
        return const Color(0xFFFFE4E2);
      case TicketLevel.medium:
        return const Color(0xFFFFEDD2);
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const Color(0xFFEEE8FF);
    }
  }

  Color get pillFg {
    switch (this) {
      case TicketLevel.high:
        return const Color(0xFFB42318);
      case TicketLevel.medium:
        return const Color(0xFF8F4F00);
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const Color(0xFF5B2BC9);
    }
  }

  Color get dotColor {
    switch (this) {
      case TicketLevel.high:
        return const Color(0xFFE5484D);
      case TicketLevel.medium:
        return const Color(0xFFF08C00);
      case TicketLevel.low:
      case TicketLevel.unknown:
        return const Color(0xFF6D3AE0);
    }
  }
}

/// 工单状态配色与文本
class NanoTicketStatusStyle {
  final String label;
  final Color bg;
  final Color fg;
  final Color dot;

  const NanoTicketStatusStyle({
    required this.label,
    required this.bg,
    required this.fg,
    required this.dot,
  });

  factory NanoTicketStatusStyle.fromTicket(
    Ticket ticket, {
    bool isDark = false,
  }) {
    if (ticket.isClosed) {
      return NanoTicketStatusStyle(
        label: t.ticket.status.completed,
        bg: isDark ? const Color(0x2E34D399) : const Color(0xFFDDF3E6),
        fg: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF14653A),
        dot: isDark ? const Color(0xFF34D399) : const Color(0xFF14653A),
      );
    }
    if (ticket.isReplied) {
      return NanoTicketStatusStyle(
        label: t.ticket.status.replied,
        bg: isDark ? const Color(0x2E22D3EE) : const Color(0xFFD9F3F5),
        fg: isDark ? const Color(0xFF67E8F9) : const Color(0xFF0B6470),
        dot: isDark ? const Color(0xFF22D3EE) : const Color(0xFF0B6470),
      );
    }
    return NanoTicketStatusStyle(
      label: t.ticket.status.waitingReply,
      bg: isDark ? const Color(0x2E60A5FA) : const Color(0xFFE2EBFF),
      fg: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1B4BC4),
      dot: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1B4BC4),
    );
  }
}

/// 对齐 HTML `.glass` 类的毛玻璃高阶卡片修饰
BoxDecoration nanoGlassDecoration({
  bool isDark = false,
  double radius = 26,
  BorderRadius? customRadius,
  Color? borderColor,
  List<BoxShadow>? extraShadows,
}) {
  final tc = isDark ? NanoTicketColors.dark : NanoTicketColors.light;
  return BoxDecoration(
    borderRadius: customRadius ?? BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: const Alignment(-0.8, -0.6),
      end: const Alignment(0.8, 0.6),
      colors: tc.glassColors,
    ),
    border: Border.all(
      color: borderColor ?? tc.glassBorder,
      width: 1,
    ),
    boxShadow: extraShadows ??
        [
          BoxShadow(
            color: isDark
                ? const Color(0x4005030D)
                : const Color(0x0F6D3AE0),
            blurRadius: isDark ? 12 : 2,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: isDark
                ? const Color(0x2805030D)
                : const Color(0x386D3AE0),
            blurRadius: 32,
            offset: const Offset(0, 14),
            spreadRadius: -10,
          ),
        ],
  );
}

/// 对齐 HTML `.cbtn.glass` 的 44×44 圆形毛玻璃按钮
class NanoGlassCircleButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double opacity;
  final String? tooltip;

  const NanoGlassCircleButton({
    super.key,
    required this.child,
    this.onTap,
    this.opacity = 1.0,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final tc = NanoTicketPalette.of(context);
    final btn = Opacity(
      opacity: opacity,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: const Alignment(-0.8, -0.6),
            end: const Alignment(0.8, 0.6),
            colors: tc.glassColors,
          ),
          border: Border.all(color: tc.glassBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: tc.isDark
                  ? const Color(0x4005030D)
                  : const Color(0x0F6D3AE0),
              blurRadius: tc.isDark ? 10 : 2,
              offset: const Offset(0, 1),
            ),
            BoxShadow(
              color: tc.isDark
                  ? const Color(0x2405030D)
                  : const Color(0x386D3AE0),
              blurRadius: 32,
              offset: const Offset(0, 14),
              spreadRadius: -10,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );

    final wrapped = NanoScaleTap(
      onTap: onTap,
      scale: 0.94,
      focusShape: BoxShape.circle,
      child: btn,
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: wrapped);
    }
    return wrapped;
  }
}

/// 对齐 HTML 原型的环形渐变配额进度绘制器
class TicketQuotaRingPainter extends CustomPainter {
  final double progress; // 0.0 ~ 1.0 (已使用比例)
  final bool isUnlimited;
  final bool isDark;

  TicketQuotaRingPainter({
    required this.progress,
    required this.isUnlimited,
    this.isDark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 11) / 2;

    // 1. 底圈轨道
    final trackPaint = Paint()
      ..color = isDark ? const Color(0x3DA78BFF) : const Color(0x246D3AE0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11;
    canvas.drawCircle(center, radius, trackPaint);

    // 2. 进度弧 (顺时针，顶部-90度起画，对齐 HTML SVG linearGradient x1=0 y1=0 x2=1 y2=1)
    final sweep = isUnlimited ? (2 * math.pi) : (progress.clamp(0.0, 1.0) * 2 * math.pi);
    if (sweep > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      const gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFA78BFA), Color(0xFF6D3AE0)],
      );
      final progPaint = Paint()
        ..shader = gradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(rect, -math.pi / 2, sweep, false, progPaint);
    }
  }

  @override
  bool shouldRepaint(covariant TicketQuotaRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isUnlimited != isUnlimited ||
        oldDelegate.isDark != isDark;
  }
}

/// 对齐 HTML FLAG 图标
class NanoFlagIcon extends StatelessWidget {
  final double size;
  final Color color;

  const NanoFlagIcon({super.key, this.size = 22, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _NanoFlagPainter(color: color),
    );
  }
}

class _NanoFlagPainter extends CustomPainter {
  final Color color;
  _NanoFlagPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    final pole = Path()
      ..moveTo(6 * scale, 21 * scale)
      ..lineTo(6 * scale, 4 * scale);
    canvas.drawPath(pole, strokePaint);

    final flag = Path()
      ..moveTo(6 * scale, 5 * scale)
      ..lineTo(17 * scale, 5 * scale)
      ..lineTo(14.5 * scale, 9 * scale)
      ..lineTo(17 * scale, 13 * scale)
      ..lineTo(6 * scale, 13 * scale)
      ..close();
    canvas.drawPath(flag, fillPaint);
    canvas.drawPath(flag, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _NanoFlagPainter oldDelegate) => oldDelegate.color != color;
}

/// 对齐 HTML 向上箭头发送图标 (M12 19V5M5 12l7-7 7 7)
class NanoArrowUpIcon extends StatelessWidget {
  final double size;
  final Color color;

  const NanoArrowUpIcon({super.key, this.size = 22, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _NanoArrowUpPainter(color: color),
    );
  }
}

class _NanoArrowUpPainter extends CustomPainter {
  final Color color;
  _NanoArrowUpPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(12 * scale, 19 * scale)
      ..lineTo(12 * scale, 5 * scale)
      ..moveTo(5 * scale, 12 * scale)
      ..lineTo(12 * scale, 5 * scale)
      ..lineTo(19 * scale, 12 * scale);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _NanoArrowUpPainter oldDelegate) => oldDelegate.color != color;
}

/// 弹出 Nano 关闭工单确认对话框
Future<bool?> showNanoCloseTicketConfirmDialog(BuildContext context) {
  return NanoStatusAlertDialog.show(
    context: context,
    icon: Icons.warning_amber_rounded,
    title: t.general.warn,
    message: t.ticket.detail.closeConfirmContent,
    confirmText: t.general.confirm,
    cancelText: t.general.cancel,
    isDestructive: true,
  );
}

/// Nano 工单模块专属通用自适应背景（完美对齐 HTML 原型 body 的双重径向渐变与线性渐变）
/// 严格采用同色系透明度插值，绝不使用 Colors.transparent 导致生成黑灰脏色过渡
class NanoTicketScaffold extends StatelessWidget {
  final Widget child;

  const NanoTicketScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = NanoPalette.of(context).isDark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // 1. 底层垂直线性渐变
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: nanoPageGradient(
                  context,
                  LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? const [
                            Color(0xFF181230),
                            Color(0xFF120E24),
                            Color(0xFF0E0B1C),
                            Color(0xFF0E0B1C),
                          ]
                        : const [
                            Color(0xFFE9E0FF),
                            Color(0xFFF3EEFF),
                            Color(0xFFFBFAFF),
                            Colors.white,
                          ],
                    stops: const [0.0, 0.38, 0.70, 1.0],
                  ),
                ),
              ),
            ),
          ),
          // 2. 右上角大光晕
          Positioned(
            right: -60,
            top: -60,
            child: IgnorePointer(
              child: Container(
                width: 360,
                height: 360,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: isDark
                        ? const [Color(0x38A78BFA), Color(0x00A78BFA)]
                        : const [Color(0x8CA78BFA), Color(0x00A78BFA)],
                    stops: const [0.0, 0.7],
                  ),
                ),
              ),
            ),
          ),
          // 3. 左侧中段粉紫光晕
          Positioned(
            left: -80,
            top: 200,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: isDark
                        ? const [Color(0x24C084FC), Color(0x00C084FC)]
                        : const [Color(0x73F4B8FF), Color(0x00F4B8FF)],
                    stops: const [0.0, 0.7],
                  ),
                ),
              ),
            ),
          ),
          // 4. 前景页面内容
          child,
        ],
      ),
    );
  }
}
