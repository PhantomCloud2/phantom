import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';

/// Nano HTML 视觉规范的多彩瓷贴调色盘 (k1 ~ k7)
enum NanoTilePalette {
  /// k1: 紫色 - 路由模式、关于
  k1(
    Color(0xFF6D4AF0),
    Color(0x216D4AF0),
    Color(0xFFA48FF6),
    Color(0x426D4AF0),
  ),

  /// k2: 蓝色 - 语言切换、修改密码
  k2(
    Color(0xFF3B82F6),
    Color(0x213B82F6),
    Color(0xFF85B2F9),
    Color(0x423B82F6),
  ),

  /// k3: 翡翠绿 - 安全模式 (私密 DNS)
  k3(
    Color(0xFF12A083),
    Color(0x2112A083),
    Color(0xFF6CC4B2),
    Color(0x4212A083),
  ),

  /// k4: 玫瑰粉 - 隐私政策
  k4(
    Color(0xFFE0457B),
    Color(0x21E0457B),
    Color(0xFFEC8CAD),
    Color(0x42E0457B),
  ),

  /// k5: 天蓝色 - 服务条款、局域网共享
  k5(
    Color(0xFF1296CF),
    Color(0x211296CF),
    Color(0xFF6CBEE1),
    Color(0x421296CF),
  ),

  /// k6: 暖橙色 - 检查更新
  k6(
    Color(0xFFE8920C),
    Color(0x21E8920C),
    Color(0xFFF1BB68),
    Color(0x42E8920C),
  ),

  /// k7: 赤红色 - 退出登录
  k7(
    Color(0xFFEF4455),
    Color(0x21EF4455),
    Color(0xFFF58B96),
    Color(0x42EF4455),
  );

  final Color foreground;
  final Color background;
  final Color darkForeground;
  final Color darkBackground;

  const NanoTilePalette(
    this.foreground,
    this.background,
    this.darkForeground,
    this.darkBackground,
  );
}

/// Nano 分类小标题（与 HTML .sec 严格对齐）
class NanoSectionLabel extends StatelessWidget {
  final String title;
  final EdgeInsetsGeometry? padding;

  const NanoSectionLabel(
    this.title, {
    super.key,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);

    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(10, 20, 10, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: color,
        ),
      ),
    );
  }
}

/// Nano 设置分组毛玻璃圆角卡片（与 HTML .card.glass 严格对齐）
class NanoSettingsGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  const NanoSettingsGroup({
    super.key,
    required this.children,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark
        ? const Color(0x8C322A5A)
        : const Color(0xCCFFFFFF);
    final border = isDark
        ? const Color(0x1FFFFFFF)
        : const Color(0xF2FFFFFF);

    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: border,
          width: 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                const BoxShadow(
                  color: Color(0x147C5CF2),
                  blurRadius: 26,
                  offset: Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.7),
                  blurRadius: 0,
                  spreadRadius: 1,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}

/// 通用毛玻璃容器卡片（复用于法律条款、关于页、密码表单等 .card.glass / .sc.glass / .pf.glass）
class NanoGlassCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool clipContent;
  final Color? lightBackground;
  final Color? darkBackground;
  final double lightShadowBlur;

  const NanoGlassCard({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding,
    this.clipContent = false,
    this.lightBackground,
    this.darkBackground,
    this.lightShadowBlur = 24,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? (darkBackground ?? const Color(0x8C322A5A))
        : (lightBackground ?? const Color(0xB8FFFFFF));
    final border =
        isDark ? const Color(0x1FFFFFFF) : const Color(0xF2FFFFFF);

    final body = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: 1.0),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0x147C60F2),
                  blurRadius: lightShadowBlur,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: clipContent
          ? ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: body,
            )
          : body,
    );
  }
}

/// Nano 列表项组件（支持 k1~k7 瓷贴、标题排版、数值与桌面端 Hover）
class NanoSettingsTile extends StatelessWidget {
  final Color iconBg;
  final Color iconColor;
  final Color? darkIconBg;
  final Color? darkIconColor;
  final IconData icon;
  final String title;
  final Color? titleColor;
  final String? value;
  final Widget? valueWidget;
  final Widget? valuePrefix;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool disabled;
  final bool divider;

  const NanoSettingsTile({
    super.key,
    required this.iconBg,
    required this.iconColor,
    this.darkIconBg,
    this.darkIconColor,
    required this.icon,
    required this.title,
    this.titleColor,
    this.value,
    this.valueWidget,
    this.valuePrefix,
    this.trailing,
    this.onTap,
    this.disabled = false,
    this.divider = true,
  });

  factory NanoSettingsTile.palette({
    Key? key,
    required NanoTilePalette palette,
    required IconData icon,
    required String title,
    Color? titleColor,
    String? value,
    Widget? valueWidget,
    Widget? valuePrefix,
    Widget? trailing,
    VoidCallback? onTap,
    bool disabled = false,
    bool divider = true,
  }) {
    return NanoSettingsTile(
      key: key,
      iconBg: palette.background,
      iconColor: palette.foreground,
      darkIconBg: palette.darkBackground,
      darkIconColor: palette.darkForeground,
      icon: icon,
      title: title,
      titleColor: titleColor,
      value: value,
      valueWidget: valueWidget,
      valuePrefix: valuePrefix,
      trailing: trailing,
      onTap: onTap,
      disabled: disabled,
      divider: divider,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultTitleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final valColor =
        isDark ? const Color(0xFFB3A8EE) : const Color(0xFF8076C4);
    final dividerColor = isDark
        ? const Color(0x14FFFFFF)
        : const Color(0x177C60F2);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: disabled ? 0.45 : 1.0,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: disabled ? null : onTap,
              mouseCursor: disabled
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click,
              hoverColor: const Color(0xFF7C5CF2).withValues(alpha: 0.05),
              splashColor: const Color(0xFF7C5CF2).withValues(alpha: 0.09),
              highlightColor: const Color(0xFF7C5CF2).withValues(alpha: 0.06),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    // Squircle 瓷贴图标
                    NanoSquircleTile(
                      iconBg: isDark ? (darkIconBg ?? iconBg) : iconBg,
                      iconColor: isDark ? (darkIconColor ?? iconColor) : iconColor,
                      icon: icon,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: titleColor ?? defaultTitleColor,
                        ),
                      ),
                    ),
                    if (valuePrefix != null) ...[
                      valuePrefix!,
                      const SizedBox(width: 8),
                    ],
                    if (valueWidget != null) ...[
                      valueWidget!,
                      const SizedBox(width: 6),
                    ] else if (value != null) ...[
                      Text(
                        value!,
                        style: TextStyle(
                          fontSize: 14,
                          color: valColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    trailing ??
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 19,
                          color: Color(0xFF8F8AB0),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (divider) _NanoTileDivider(color: dividerColor),
      ],
    );
  }
}

/// Nano iOS/HTML 风格开关列表项（整行可点切换，兼顾 Material Switch 测试与高颜值外观）
class NanoSettingsTileSwitch extends StatelessWidget {
  final Color iconBg;
  final Color iconColor;
  final Color? darkIconBg;
  final Color? darkIconColor;
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool disabled;
  final bool divider;

  const NanoSettingsTileSwitch({
    super.key,
    required this.iconBg,
    required this.iconColor,
    this.darkIconBg,
    this.darkIconColor,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    this.onChanged,
    this.disabled = false,
    this.divider = false,
  });

  factory NanoSettingsTileSwitch.palette({
    Key? key,
    required NanoTilePalette palette,
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    ValueChanged<bool>? onChanged,
    bool disabled = false,
    bool divider = false,
  }) {
    return NanoSettingsTileSwitch(
      key: key,
      iconBg: palette.background,
      iconColor: palette.foreground,
      darkIconBg: palette.darkBackground,
      darkIconColor: palette.darkForeground,
      icon: icon,
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: onChanged,
      disabled: disabled,
      divider: divider,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultTitleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subtitleColor =
        isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final dividerColor = isDark
        ? const Color(0x14FFFFFF)
        : const Color(0x177C60F2);
    final canToggle = !disabled && onChanged != null;
    final switchActiveTrack = disabled
        ? (isDark ? const Color(0xFF555562) : const Color(0xFFBDBDC8))
        : const Color(0xFF8B5CF6);
    final switchInactiveTrack = disabled
        ? (isDark ? const Color(0xFF42424E) : const Color(0xFFD4D4DC))
        : const Color(0x3B8C82B4);
    final switchThumb = disabled
        ? (isDark ? const Color(0xFFA0A0AC) : const Color(0xFFF2F2F7))
        : Colors.white;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: disabled ? 0.45 : 1.0,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: canToggle ? () => onChanged!(!value) : null,
              mouseCursor: canToggle
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              hoverColor: const Color(0xFF7C5CF2).withValues(alpha: 0.05),
              splashColor: const Color(0xFF7C5CF2).withValues(alpha: 0.09),
              highlightColor: const Color(0xFF7C5CF2).withValues(alpha: 0.06),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    // Squircle 瓷贴图标
                    NanoSquircleTile(
                      iconBg: isDark ? (darkIconBg ?? iconBg) : iconBg,
                      iconColor: isDark ? (darkIconColor ?? iconColor) : iconColor,
                      icon: icon,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: defaultTitleColor,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: TextStyle(
                                fontSize: 12,
                                color: subtitleColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Switch(
                      value: value,
                      onChanged: disabled ? null : onChanged,
                      activeThumbColor: switchThumb,
                      activeTrackColor: switchActiveTrack,
                      inactiveThumbColor: switchThumb,
                      inactiveTrackColor: switchInactiveTrack,
                      trackOutlineColor:
                          const WidgetStatePropertyAll(Colors.transparent),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (divider) _NanoTileDivider(color: dividerColor),
      ],
    );
  }
}

class NanoSquircleTile extends StatelessWidget {
  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final double size;
  final double iconSize;
  final double borderRadius;

  const NanoSquircleTile({
    super.key,
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    this.size = 36,
    this.iconSize = 19,
    this.borderRadius = 11,
  });

  factory NanoSquircleTile.fromPalette({
    Key? key,
    required NanoTilePalette palette,
    required IconData icon,
    required bool isDark,
    double size = 36,
    double iconSize = 19,
    double borderRadius = 11,
  }) {
    return NanoSquircleTile(
      key: key,
      iconBg: isDark ? palette.darkBackground : palette.background,
      iconColor: isDark ? palette.darkForeground : palette.foreground,
      icon: icon,
      size: size,
      iconSize: iconSize,
      borderRadius: borderRadius,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: iconBg,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: Icon(icon, size: iconSize, color: iconColor),
      ),
    );
  }
}

class _NanoTileDivider extends StatelessWidget {
  final Color color;

  const _NanoTileDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 62,
      endIndent: 14,
      color: color,
    );
  }
}

/// 版本号标签（对齐 HTML .ver 胶囊）
class NanoVersionBadge extends StatelessWidget {
  final String version;

  const NanoVersionBadge({
    super.key,
    required this.version,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF7C5CF2).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        version,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF7C5CF2),
        ),
      ),
    );
  }
}

/// 带有 RepaintBoundary 渲染隔离的脉冲圆点（20fps 共享时钟 CustomPaint，响应减少动态效果）
class NanoPulsingDot extends StatefulWidget {
  final Color color;
  const NanoPulsingDot({
    super.key,
    this.color = const Color(0xFFFF4D5E),
  });

  @override
  State<NanoPulsingDot> createState() => _NanoPulsingDotState();
}

class _NanoPulsingDotState extends State<NanoPulsingDot> {
  late final NanoThrottledClock _clock;
  bool _disableAnimations = false;
  bool _tickersEnabled = true;
  bool _isDark = false;

  @override
  void initState() {
    super.initState();
    _clock = NanoThrottledClock(targetFps: 20);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isDark = Theme.of(context).brightness == Brightness.dark;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _clock.setEnabled(!_isDark && !_disableAnimations && _tickersEnabled);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(12, 12),
        painter: _NanoPulsingDotPainter(
          clock: (_isDark || _disableAnimations || !_tickersEnabled)
              ? null
              : _clock.listenable,
          color: widget.color,
          showStaticHalo: !_isDark,
        ),
      ),
    );
  }
}

class _NanoPulsingDotPainter extends CustomPainter {
  final ValueListenable<double>? clock;
  final Color color;
  final bool showStaticHalo;

  _NanoPulsingDotPainter({
    required this.clock,
    required this.color,
    this.showStaticHalo = true,
  }) : super(repaint: clock);

  final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    if (clock != null) {
      final t = (clock!.value / 1.5) % 1.0;
      final rippleRadius = 6.0 * (0.6 + 0.8 * t);
      final alpha = 0.45 * (1.0 - t);
      if (alpha > 0.01) {
        _paint.color = color.withValues(alpha: alpha);
        canvas.drawCircle(center, rippleRadius, _paint);
      }
    }
    if (showStaticHalo) {
      _paint.color = color.withValues(alpha: 0.28);
      canvas.drawCircle(center, 4.5, _paint);
    }
    _paint.color = color;
    canvas.drawCircle(center, 3.0, _paint);
  }

  @override
  bool shouldRepaint(covariant _NanoPulsingDotPainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.color != color ||
      oldDelegate.showStaticHalo != showStaticHalo;
}
