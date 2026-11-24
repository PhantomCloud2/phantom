import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// 邀请好友页面专用设计规范与配色系统
/// 严格对齐 邀请好友.html 中的 CSS 变量与深浅色模式规范
class InviteThemeColors {
  final Color bg;
  final Color surface;
  final Color soft;
  final Color ink;
  final Color mute;
  final Color brand;
  final Color brandDark;
  final Color line;
  final Color heroTop;
  final LinearGradient btnGrad;

  const InviteThemeColors({
    required this.bg,
    required this.surface,
    required this.soft,
    required this.ink,
    required this.mute,
    required this.brand,
    required this.brandDark,
    required this.line,
    required this.heroTop,
    required this.btnGrad,
  });

  factory InviteThemeColors.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const InviteThemeColors(
        bg: Color(0xFF15112A),
        surface: Color(0xFF1F1936),
        soft: Color(0xFF2B2350),
        ink: Color(0xFFF1EDFF),
        mute: Color(0xFFA79FC4),
        brand: Color(0xFFA283FF),
        brandDark: Color(0xFFB79BFF),
        line: Color(0xFF342C58),
        heroTop: Color(0xFF33275F),
        btnGrad: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB593FF), Color(0xFF8A5BF5), Color(0xFFB79BFF)],
          stops: [0.0, 0.45, 1.0],
        ),
      );
    }
    return const InviteThemeColors(
      bg: Color(0xFFF6F3FF),
      surface: Color(0xFFFFFFFF),
      soft: Color(0xFFF1ECFF),
      ink: Color(0xFF241C3D),
      mute: Color(0xFF7B7395),
      brand: NanoColors.storePrimary,
      brandDark: Color(0xFF6D3FE0),
      line: Color(0xFFEBE5FA),
      heroTop: Color(0xFFE9E0FF),
      btnGrad: NanoColors.storeBtnGradient,
    );
  }
}
