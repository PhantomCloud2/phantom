import 'package:material_ui/material_ui.dart';

/// 局域网共享页面专用色彩规范，1:1 对齐 HTML 中定义的 Light/Dark CSS 变量
class LanShareColors {
  final bool isDark;

  const LanShareColors({this.isDark = false});

  static const LanShareColors _light = LanShareColors(isDark: false);
  static const LanShareColors _dark = LanShareColors(isDark: true);

  factory LanShareColors.of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? _dark : _light;
  }

  Color get bg => isDark ? const Color(0xFF14101F) : const Color(0xFFF6F3FF);
  Color get surface => isDark ? const Color(0xFF1D1830) : const Color(0xFFFFFFFF);
  Color get soft => isDark ? const Color(0xFF2A2345) : const Color(0xFFEFEAFF);
  Color get line => isDark ? const Color(0xFF372F55) : const Color(0xFFE4DCFB);
  Color get ink => isDark ? const Color(0xFFF2EEFF) : const Color(0xFF231A45);
  Color get sub => isDark ? const Color(0xFFA99FC9) : const Color(0xFF6B6390);
  Color get brand => isDark ? const Color(0xFFA78BFF) : const Color(0xFF6D4FF0);
  Color get brand2 => isDark ? const Color(0xFF7A5CF0) : const Color(0xFF9B83FF);
  Color get addressText =>
      isDark ? const Color(0xFFA78BFF) : const Color(0xFF6448D4);
  Color get indigo => isDark ? const Color(0xFF8AA0FF) : const Color(0xFF4F6DF5);
  Color get indigoT => isDark ? const Color(0xFF232A52) : const Color(0xFFE7ECFF);
  Color get violetT => isDark ? const Color(0xFF2F2350) : const Color(0xFFF1E9FF);
  Color get glow1 => isDark
      ? const Color(0x597A5CF0) // rgba(122,92,240,.35)
      : const Color(0x599B83FF); // rgba(155,131,255,.35)
  Color get glow2 => isDark
      ? const Color(0x334F6DF5) // rgba(79,109,245,.2)
      : const Color(0x2E4F6DF5); // rgba(79,109,245,.18)

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x1F6D4FF0), // 0 12px 30px rgba(109,79,240,.12)
            blurRadius: 30,
            offset: Offset(0, 12),
          ),
        ];

  List<BoxShadow> get badgeShadow => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x1F6D4FF0),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ];
}
