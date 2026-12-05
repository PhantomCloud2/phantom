import 'dart:async';
import 'package:country_flags/country_flags.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

export 'package:phantom/view/nano/widgets/nano_status_dialog.dart';

typedef _SheetPalette = NanoDialogPalette;

/// 代理模式枚举
enum NanoProxyMode {
  mixed('mixed'),
  tun('tun');

  const NanoProxyMode(this.value);
  final String value;

  String get title {
    switch (this) {
      case NanoProxyMode.mixed:
        return t.settings.connection.proxyMode.mode.mixed.name;
      case NanoProxyMode.tun:
        return t.settings.connection.proxyMode.mode.tun.name;
    }
  }

  String get description {
    switch (this) {
      case NanoProxyMode.mixed:
        return t.settings.connection.proxyMode.mode.mixed.desc;
      case NanoProxyMode.tun:
        return t.settings.connection.proxyMode.mode.tun.desc;
    }
  }

  static NanoProxyMode fromString(String value) {
    return NanoProxyMode.values.firstWhere(
      (mode) => mode.value == value,
      orElse: () => NanoProxyMode.mixed,
    );
  }
}

/// 路由模式枚举（顺序对齐 HTML：自动模式在前并带推荐标签，全局模式在后）
enum NanoRouteMode {
  rule(false),
  global(true);

  const NanoRouteMode(this.isGlobal);
  final bool isGlobal;

  String get title {
    switch (this) {
      case NanoRouteMode.rule:
        return t.settings.connection.routeMode.mode.auto.name;
      case NanoRouteMode.global:
        return t.settings.connection.routeMode.mode.global.name;
    }
  }

  String get description {
    switch (this) {
      case NanoRouteMode.rule:
        return t.settings.connection.routeMode.mode.auto.desc;
      case NanoRouteMode.global:
        return t.settings.connection.routeMode.mode.global.desc;
    }
  }

  static NanoRouteMode fromBool(bool isGlobal) {
    return isGlobal ? NanoRouteMode.global : NanoRouteMode.rule;
  }
}

/// 统一弹出对齐 应用设置.html `.sheet` 规范的居中模态弹窗
Future<T?> _showNanoSettingsSheetDialog<T>({
  required BuildContext context,
  required Widget child,
}) {
  return showDialog<T>(
    context: context,
    useRootNavigator: false,
    barrierColor: const Color(0x52141028),
    builder: (dialogContext) => _NanoSettingsDialogShell(child: child),
  );
}

class _NanoSettingsDialogShell extends StatelessWidget {
  final Widget child;

  const _NanoSettingsDialogShell({required this.child});

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.sheetBg,
            borderRadius: BorderRadius.circular(32),
            border: palette.isDark
                ? Border.all(color: const Color(0x1FFFFFFF), width: 1.0)
                : null,
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D322378),
                blurRadius: 48,
                offset: Offset(0, 20),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              children: [
                // 顶部紫色径向柔光（对齐 HTML .sheet:before）
                const Positioned(
                  top: -40,
                  left: 0,
                  right: 0,
                  height: 190,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.topCenter,
                          radius: 0.95,
                          colors: [
                            Color(0x388B5CF6),
                            Color(0x008B5CF6),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 右上角三角形裁剪器
class TriangleClipper extends CustomClipper<Path> {
  const TriangleClipper();

  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width, 0);
    path.lineTo(0, 0);
    path.lineTo(size.width, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant TriangleClipper oldClipper) => false;
}

/// 高质感单选项卡片（对齐 HTML .opt：自适应高度、Radio 圆圈、渐变徽章与右上角三角角标）
class SettingsOptionCard extends StatelessWidget {
  final bool isSelected;
  final Color modeColor;
  final Widget leading;
  final String title;
  final String subtitle;
  final String? badgeText;
  final VoidCallback onTap;
  final bool enabled;

  const SettingsOptionCard({
    super.key,
    required this.isSelected,
    required this.modeColor,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.badgeText,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);
    final isDefaultAccent = modeColor == NanoColors.storePrimary ||
        modeColor == NanoColors.primaryPurple;
    final accentColor = enabled
        ? (isDefaultAccent ? const Color(0xFF8B5CF6) : modeColor)
        : const Color(0xFFC7C7CC);
    final selectedBorderColor =
        isDefaultAccent ? palette.selectedBorder : accentColor;

    return Semantics(
      selected: isSelected,
      enabled: enabled,
      button: true,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDefaultAccent
                          ? palette.selectedBg
                          : accentColor.withValues(alpha: 0.08))
                      : palette.optionBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? selectedBorderColor
                        : palette.optionBorder,
                    width: isSelected ? 2.0 : 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isSelected ? 12.5 : 13.0,
                          vertical: isSelected ? 10.5 : 11.0,
                        ),
                        child: Row(
                          children: [
                            // Radio 圆圈（对齐 HTML .rd）
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? accentColor
                                      : palette.radioUnselected,
                                  width: 2.0,
                                ),
                              ),
                              child: isSelected
                                  ? Center(
                                      child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: accentColor,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 11),
                            leading,
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          title,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            color: palette.titleText,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (badgeText != null &&
                                          badgeText!.isNotEmpty) ...[
                                        const SizedBox(width: 7),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFFA47FF8),
                                                Color(0xFF7A6CF4),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            badgeText!,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.35,
                                      color: palette.subText,
                                    ),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: ClipPath(
                            clipper: const TriangleClipper(),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: isDefaultAccent
                                    ? const LinearGradient(
                                        colors: [
                                          Color(0xFFA47FF8),
                                          Color(0xFF8B6CF6),
                                        ],
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                      )
                                    : LinearGradient(
                                        colors: [
                                          accentColor,
                                          accentColor.withValues(alpha: 0.78),
                                        ],
                                      ),
                              ),
                              child: const Align(
                                alignment: Alignment.topRight,
                                child: Padding(
                                  padding: EdgeInsets.only(top: 4, right: 5),
                                  child: Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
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
          ),
        ),
      ),
    );
  }
}

/// 弹窗顶部插画（对齐 HTML .hero2 + .orb + .ico：单次 CustomPaint 轨道与四角星）
class SettingsDialogHeader extends StatelessWidget {
  final IconData icon;
  final Color primaryColor;

  const SettingsDialogHeader({
    super.key,
    required this.icon,
    this.primaryColor = NanoColors.storePrimary,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);
    final isDefaultAccent = primaryColor == NanoColors.storePrimary ||
        primaryColor == NanoColors.primaryPurple;

    return SizedBox(
      height: 108,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DialogOrbPainter(
                  accentColor: isDefaultAccent
                      ? const Color(0xFF8B5CF6)
                      : primaryColor,
                ),
              ),
            ),
          ),
          // 外圈 1px 淡紫微光环 + 8px 弹窗底色隔离环 + 58px 渐变图标圆
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.sheetBg,
              border: Border.all(
                color: const Color(0x248B5CF6),
                width: 1.0,
              ),
            ),
            child: Center(
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isDefaultAccent
                      ? const LinearGradient(
                          colors: [Color(0xFFA47FF8), Color(0xFF7A6CF4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            primaryColor.withValues(alpha: 0.8),
                            primaryColor,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x667C60F2),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Icon(icon, size: 28, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogOrbPainter extends CustomPainter {
  final Color accentColor;

  const _DialogOrbPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    // 原始 SVG viewBox 360 x 150
    final sx = size.width / 360.0;
    final sy = size.height / 150.0;
    final cx = size.width / 2;
    final cy = size.height / 2;

    final outerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = accentColor.withValues(alpha: 0.13);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: 300 * sx, height: 80 * sy),
      outerRing,
    );

    final innerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = accentColor.withValues(alpha: 0.18);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: 216 * sx, height: 60 * sy),
      innerRing,
    );

    final star1Paint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFB59AFA);
    _drawDiamondStar(
      canvas,
      Offset(cx - 43 * sx, cy - 41.2 * sy),
      6.8,
      star1Paint,
    );

    final star2Paint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFA47FF8);
    _drawDiamondStar(
      canvas,
      Offset(cx + 48 * sx, cy - 38.7 * sy),
      5.3,
      star2Paint,
    );
  }

  void _drawDiamondStar(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _DialogOrbPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

/// 选项列表左侧渐变圆形图标（对齐 HTML .fb.ib）
class _NanoGradientIconBadge extends StatelessWidget {
  final IconData icon;
  final List<Color> gradientColors;

  const _NanoGradientIconBadge({
    required this.icon,
    required this.gradientColors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(icon, color: Colors.white, size: 21),
      ),
    );
  }
}

/// 设置弹窗底部确认/取消按钮组（对齐 HTML .cta 与 .cx）
class SettingsDialogFooter extends StatelessWidget {
  final String confirmText;
  final String cancelText;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final Color primaryColor;
  final Gradient? gradient;
  final bool busy;

  const SettingsDialogFooter({
    super.key,
    required this.confirmText,
    required this.cancelText,
    required this.onConfirm,
    required this.onCancel,
    this.primaryColor = NanoColors.storePrimary,
    this.gradient,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);
    final isDefaultAccent = primaryColor == NanoColors.storePrimary ||
        primaryColor == NanoColors.primaryPurple;
    final effectiveGradient = gradient ??
        (isDefaultAccent
            ? (palette.isDark
                  ? NanoColors.storeBtnGradientDark
                  : NanoColors.storeBtnGradient)
            : null);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          height: 46,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: effectiveGradient,
              color: effectiveGradient == null ? primaryColor : null,
              borderRadius: BorderRadius.circular(999),
              boxShadow: palette.isDark
                  ? const [
                      BoxShadow(
                        color: Color(0x4D000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: (effectiveGradient != null
                                ? NanoColors.storePrimary
                                : primaryColor)
                            .withValues(alpha: 0.28),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: ElevatedButton(
              onPressed: busy ? null : onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: const StadiumBorder(),
              ),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      confirmText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.0,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          width: double.infinity,
          height: 42,
          child: TextButton(
            onPressed: busy ? null : onCancel,
            style: TextButton.styleFrom(
              shape: const StadiumBorder(),
            ),
            child: Text(
              cancelText,
              style: TextStyle(
                color: palette.subText,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 通用单选弹窗内容组件（消除代理模式与路由模式弹窗的重复状态模板）
class _NanoOptionPickerContent<T> extends StatefulWidget {
  final IconData headerIcon;
  final String title;
  final T initialValue;
  final List<T> items;
  final Widget Function(T item) leadingBuilder;
  final String Function(T item) titleBuilder;
  final String Function(T item) subtitleBuilder;
  final String? Function(T item)? badgeBuilder;
  final bool Function(T item)? enabledBuilder;

  const _NanoOptionPickerContent({
    required this.headerIcon,
    required this.title,
    required this.initialValue,
    required this.items,
    required this.leadingBuilder,
    required this.titleBuilder,
    required this.subtitleBuilder,
    this.badgeBuilder,
    this.enabledBuilder,
  });

  @override
  State<_NanoOptionPickerContent<T>> createState() =>
      _NanoOptionPickerContentState<T>();
}

class _NanoOptionPickerContentState<T>
    extends State<_NanoOptionPickerContent<T>> {
  late T _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialValue;
  }

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SettingsDialogHeader(
          icon: widget.headerIcon,
          primaryColor: NanoColors.storePrimary,
        ),
        Text(
          widget.title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: palette.titleText,
            fontSize: 19.5,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),
        for (final item in widget.items)
          SettingsOptionCard(
            isSelected: _selected == item,
            modeColor: NanoColors.storePrimary,
            leading: widget.leadingBuilder(item),
            title: widget.titleBuilder(item),
            subtitle: widget.subtitleBuilder(item),
            badgeText: widget.badgeBuilder?.call(item),
            enabled: widget.enabledBuilder?.call(item) ?? true,
            onTap: () => setState(() => _selected = item),
          ),
        const SizedBox(height: 6),
        SettingsDialogFooter(
          confirmText: t.general.confirm,
          cancelText: t.general.cancel,
          primaryColor: NanoColors.storePrimary,
          onConfirm: () => Navigator.of(context).pop(_selected),
          onCancel: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Nano 专属语言切换对话框
class NanoSelectLangDialog {
  static Future<void> show(BuildContext context) {
    return _showNanoSettingsSheetDialog<void>(
      context: context,
      child: const _SelectLangDialogContent(),
    );
  }
}

class _SelectLangDialogContent extends ConsumerStatefulWidget {
  const _SelectLangDialogContent();

  @override
  ConsumerState<_SelectLangDialogContent> createState() =>
      _SelectLangDialogContentState();
}

class _SelectLangDialogContentState
    extends ConsumerState<_SelectLangDialogContent> {
  late AppLocale _tempLocale;

  @override
  void initState() {
    super.initState();
    _tempLocale = ref.read(i18nManagerProvider).currentLocale;
  }

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);
    final i18n = ref.watch(i18nManagerProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SettingsDialogHeader(
          icon: Icons.language_rounded,
          primaryColor: NanoColors.storePrimary,
        ),
        Text(
          t.settings.general.lang.dialogTitle,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: palette.titleText,
            fontSize: 19.5,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),
        for (final locale in i18n.supportedLocales)
          _buildLocaleCard(locale, i18n),
        const SizedBox(height: 6),
        SettingsDialogFooter(
          confirmText: t.general.confirm,
          cancelText: t.general.cancel,
          primaryColor: NanoColors.storePrimary,
          onConfirm: () {
            Navigator.of(context).pop();
            unawaited(i18n.changeLanguage(_tempLocale));
          },
          onCancel: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildLocaleCard(AppLocale locale, I18nManager i18n) {
    final isSelected = _tempLocale == locale;
    final String mainName = i18n.languageName(locale.languageCode);
    final String subName = switch (locale.languageCode) {
      'zh' || 'zhCn' => '简体中文 (Chinese)',
      'en' => 'English (United States)',
      _ => locale.languageCode,
    };
    final String countryCode = switch (locale.languageCode) {
      'zh' || 'zhCn' => 'CN',
      'en' => 'US',
      _ => 'US',
    };

    return SettingsOptionCard(
      isSelected: isSelected,
      modeColor: NanoColors.storePrimary,
      leading: SizedBox(
        width: 42,
        height: 42,
        child: CountryFlag.fromCountryCode(
          countryCode,
          theme: const ImageTheme(
            height: 42,
            width: 42,
            shape: Circle(),
          ),
        ),
      ),
      title: mainName,
      subtitle: subName,
      onTap: () => setState(() => _tempLocale = locale),
    );
  }
}

/// Nano 专属代理模式切换对话框
class NanoProxyModeDialog {
  static Future<NanoProxyMode?> show(
    BuildContext context, {
    required NanoProxyMode current,
    required bool tunSupported,
  }) {
    return _showNanoSettingsSheetDialog<NanoProxyMode>(
      context: context,
      child: _NanoOptionPickerContent<NanoProxyMode>(
        headerIcon: Icons.cable_rounded,
        title: t.settings.connection.proxyMode.dialogTitle,
        initialValue: current,
        items: NanoProxyMode.values,
        leadingBuilder: (mode) => _NanoGradientIconBadge(
          icon: mode == NanoProxyMode.mixed
              ? Icons.tune_rounded
              : Icons.memory_rounded,
          gradientColors: mode == NanoProxyMode.mixed
              ? const [Color(0xFF7AB6FF), Color(0xFF4F86F0)]
              : const [Color(0xFF34D399), Color(0xFF12A083)],
        ),
        titleBuilder: (mode) => mode.title,
        subtitleBuilder: (mode) => mode.description,
        badgeBuilder: (mode) => mode == NanoProxyMode.mixed
            ? t.settings.connection.recommended
            : null,
        enabledBuilder: (mode) =>
            mode != NanoProxyMode.tun || tunSupported,
      ),
    );
  }
}

/// Nano 专属路由模式切换对话框
class NanoRouteModeDialog {
  static Future<NanoRouteMode?> show(
    BuildContext context, {
    required NanoRouteMode current,
  }) {
    return _showNanoSettingsSheetDialog<NanoRouteMode>(
      context: context,
      child: _NanoOptionPickerContent<NanoRouteMode>(
        headerIcon: Icons.alt_route_rounded,
        title: t.settings.connection.routeMode.dialogTitle,
        initialValue: current,
        items: NanoRouteMode.values,
        leadingBuilder: (mode) => _NanoGradientIconBadge(
          icon: mode == NanoRouteMode.rule
              ? Icons.bolt_rounded
              : Icons.public_rounded,
          gradientColors: mode == NanoRouteMode.rule
              ? const [Color(0xFFA47FF8), Color(0xFF7A6CF4)]
              : const [Color(0xFF7AB6FF), Color(0xFF4F86F0)],
        ),
        titleBuilder: (mode) => mode.title,
        subtitleBuilder: (mode) => mode.description,
        badgeBuilder: (mode) => mode == NanoRouteMode.rule
            ? t.settings.connection.recommended
            : null,
      ),
    );
  }
}

/// Nano 专属外观模式切换对话框
class NanoThemeModeDialog {
  static String labelOf(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return t.settings.general.theme.mode.system.name;
      case ThemeMode.light:
        return t.settings.general.theme.mode.light.name;
      case ThemeMode.dark:
        return t.settings.general.theme.mode.dark.name;
    }
  }

  static String descriptionOf(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return t.settings.general.theme.mode.system.desc;
      case ThemeMode.light:
        return t.settings.general.theme.mode.light.desc;
      case ThemeMode.dark:
        return t.settings.general.theme.mode.dark.desc;
    }
  }

  static Future<ThemeMode?> show(
    BuildContext context, {
    required ThemeMode current,
  }) {
    return _showNanoSettingsSheetDialog<ThemeMode>(
      context: context,
      child: _NanoOptionPickerContent<ThemeMode>(
        headerIcon: Icons.dark_mode_rounded,
        title: t.settings.general.theme.dialogTitle,
        initialValue: current,
        items: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark],
        leadingBuilder: (mode) => _NanoGradientIconBadge(
          icon: switch (mode) {
            ThemeMode.system => Icons.brightness_auto_rounded,
            ThemeMode.light => Icons.light_mode_rounded,
            ThemeMode.dark => Icons.dark_mode_rounded,
          },
          gradientColors: switch (mode) {
            ThemeMode.system => const [Color(0xFF7AB6FF), Color(0xFF4F86F0)],
            ThemeMode.light => const [Color(0xFFFBBF4D), Color(0xFFE5902A)],
            ThemeMode.dark => const [Color(0xFFA47FF8), Color(0xFF6B2EE8)],
          },
        ),
        titleBuilder: labelOf,
        subtitleBuilder: descriptionOf,
      ),
    );
  }
}

/// Nano 专属本地端口编辑对话框
class NanoPortEditDialog {
  static Future<String?> show({
    required BuildContext context,
    required String initialValue,
    required FutureOr<void> Function(String) onConfirm,
    required FutureOr<String> Function() onReset,
  }) {
    return _showNanoSettingsSheetDialog<String>(
      context: context,
      child: _PortEditDialogContent(
        initialValue: initialValue,
        onConfirm: onConfirm,
        onReset: onReset,
      ),
    );
  }
}

class _PortEditDialogContent extends StatefulWidget {
  final String initialValue;
  final FutureOr<void> Function(String) onConfirm;
  final FutureOr<String> Function() onReset;

  const _PortEditDialogContent({
    required this.initialValue,
    required this.onConfirm,
    required this.onReset,
  });

  @override
  State<_PortEditDialogContent> createState() => _PortEditDialogContentState();
}

class _PortEditDialogContentState extends State<_PortEditDialogContent> {
  late final TextEditingController _controller;
  bool _busy = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final value = await widget.onReset();
      if (!mounted) return;
      setState(() => _controller.text = value);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = describeError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleConfirm() async {
    if (_busy) return;
    final trimmed = _controller.text.trim();
    final port = int.tryParse(trimmed);
    if (port == null || port < 1 || port > 65535) {
      setState(() => _errorText = t.settings.connection.invalidPort);
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.onConfirm(trimmed);
      if (mounted) Navigator.of(context).pop(trimmed);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = describeError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _SheetPalette.of(context);

    return PopScope(
      canPop: !_busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
        const SettingsDialogHeader(
          icon: Icons.nat_rounded,
          primaryColor: NanoColors.storePrimary,
        ),
        Text(
          t.settings.connection.localPort,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: palette.titleText,
            fontSize: 19.5,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          t.settings.connection.localPortDesc,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: palette.subText,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) {
            if (_errorText != null) {
              setState(() => _errorText = null);
            }
          },
          onSubmitted: (_) => _handleConfirm(),
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: palette.titleText,
          ),
          decoration: InputDecoration(
            hintText: t.settings.connection.enterPort,
            hintStyle: TextStyle(
              color: palette.subText.withValues(alpha: 0.7),
              fontSize: 14,
            ),
            filled: true,
            fillColor: palette.inputFill,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            prefixIcon: Icon(
              Icons.numbers_rounded,
              size: 18,
              color: palette.subText,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _errorText != null ? palette.error : Colors.transparent,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _errorText != null
                    ? palette.error
                    : const Color(0xFF8B6CF6),
                width: 1.5,
              ),
            ),
            suffixIcon: TextButton(
              onPressed: _busy ? null : _handleReset,
              style: TextButton.styleFrom(
                foregroundColor: palette.primary,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(
                t.general.reset,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            height: 18,
            child: _errorText != null
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      _errorText!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.error,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 6),
        SettingsDialogFooter(
          confirmText: t.general.confirm,
          cancelText: t.general.cancel,
          primaryColor: NanoColors.storePrimary,
          busy: _busy,
          onConfirm: _handleConfirm,
          onCancel: () => Navigator.of(context).pop(),
        ),
      ],
    ),
    );
  }
}
