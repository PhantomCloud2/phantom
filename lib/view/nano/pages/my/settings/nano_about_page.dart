import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_art.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';
import 'package:phantom/view/shared/presentation/links.dart';

/// 轨道光环 Logo 插画（静态高性能 CustomPaint 绘制，适配明暗双色）
class NanoOrbitalLogo extends StatelessWidget {
  final Widget? child;
  final String? imagePath;
  final bool isCircle;
  final double size;

  const NanoOrbitalLogo({
    super.key,
    this.child,
    this.imagePath,
    this.isCircle = false,
    this.size = 64,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scale = size / 60.0;
    final ringColor =
        isDark ? const Color(0x47B59AFA) : const Color(0xB3E5DFFF);
    final starColor =
        isDark ? const Color(0xFFB59AFA) : const Color(0xFFD3C5FF);
    final resolvedImagePath = imagePath ?? BrandUiConfig.nano.appLogo;

    return SizedBox(
      width: 168 * scale,
      height: 88 * scale,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              size: Size(168 * scale, 88 * scale),
              painter: _OrbitalBackgroundPainter(
                scale: scale,
                ringColor: ringColor,
                starColor: starColor,
              ),
            ),
          ),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isCircle ? null : BorderRadius.circular(20 * scale),
              boxShadow: [
                // HTML `.logo` 双层同心柔光晕 + 底部散射投影（无硬边）
                BoxShadow(
                  color: const Color(0xFF7C60F2)
                      .withValues(alpha: isDark ? 0.14 : 0.08),
                  blurRadius: 0,
                  spreadRadius: 8 * scale,
                ),
                BoxShadow(
                  color: const Color(0xFF7C60F2)
                      .withValues(alpha: isDark ? 0.07 : 0.04),
                  blurRadius: 0,
                  spreadRadius: 17 * scale,
                ),
                BoxShadow(
                  color: const Color(0xFF7C60F2)
                      .withValues(alpha: isDark ? 0.42 : 0.30),
                  blurRadius: 26 * scale,
                  offset: Offset(0, 10 * scale),
                ),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
                borderRadius:
                    isCircle ? null : BorderRadius.circular(20 * scale),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.28 : 0.55),
                  width: 1.2 * scale,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: child ??
                  Image.asset(
                    resolvedImagePath,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFB59AFA), Color(0xFF7A6CF4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.verified_user_rounded,
                          color: Colors.white,
                          size: size * 0.5,
                        ),
                      ),
                    ),
                  ),
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(
              size: Size(168 * scale, 88 * scale),
              painter: _OrbitalForegroundPainter(
                scale: scale,
                ringColor: ringColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitalBackgroundPainter extends CustomPainter {
  final double scale;
  final Color ringColor;
  final Color starColor;

  const _OrbitalBackgroundPainter({
    this.scale = 1.0,
    required this.ringColor,
    required this.starColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final starPaint = Paint()
      ..color = starColor
      ..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * scale;

    _drawSparkle(
      canvas,
      center + Offset(52 * scale, -24 * scale),
      6.5 * scale,
      starPaint,
    );
    _drawSparkle(
      canvas,
      center + Offset(-48 * scale, -18 * scale),
      4 * scale,
      starPaint,
    );
    _drawSparkle(
      canvas,
      center + Offset(-42 * scale, 22 * scale),
      5.5 * scale,
      starPaint,
    );
    _drawSparkle(
      canvas,
      center + Offset(48 * scale, 18 * scale),
      3 * scale,
      starPaint,
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-12 * math.pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 130 * scale, height: 30 * scale),
      ringPaint,
    );
    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _OrbitalBackgroundPainter oldDelegate) =>
      oldDelegate.scale != scale ||
      oldDelegate.ringColor != ringColor ||
      oldDelegate.starColor != starColor;
}

class _OrbitalForegroundPainter extends CustomPainter {
  final double scale;
  final Color ringColor;

  const _OrbitalForegroundPainter({
    this.scale = 1.0,
    required this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * scale;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-12 * math.pi / 180);
    canvas.drawArc(
      Rect.fromCenter(center: Offset.zero, width: 130 * scale, height: 30 * scale),
      0,
      math.pi,
      false,
      ringPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OrbitalForegroundPainter oldDelegate) =>
      oldDelegate.scale != scale || oldDelegate.ringColor != ringColor;
}

/// 关于页面外链跳转项（对齐 HTML `.card.glass` 行与 `k1~k7` 瓷贴）
class NanoAboutLinkItem extends StatelessWidget {
  final IconData icon;
  final NanoTilePalette palette;
  final String label;
  final String url;
  final VoidCallback? onTap;
  final bool showDivider;

  const NanoAboutLinkItem({
    super.key,
    required this.icon,
    this.palette = NanoTilePalette.k5,
    required this.label,
    required this.url,
    this.onTap,
    this.showDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subColor = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final valColor = isDark ? const Color(0xFFB3A8EE) : const Color(0xFF8076C4);
    final dividerColor =
        isDark ? const Color(0x14FFFFFF) : const Color(0x177C60F2);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap ?? () => openExternalLink(Uri.tryParse(url)),
            mouseCursor: SystemMouseCursors.click,
            hoverColor: const Color(0xFF7C5CF2).withValues(alpha: 0.05),
            splashColor: const Color(0xFF7C5CF2).withValues(alpha: 0.09),
            highlightColor: const Color(0xFF7C5CF2).withValues(alpha: 0.06),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    NanoSquircleTile.fromPalette(
                      palette: palette,
                      icon: icon,
                      isDark: isDark,
                      size: 32,
                      iconSize: 17,
                      borderRadius: 10,
                    ),
                    const SizedBox(width: 11),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        url,
                        textAlign: TextAlign.left,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: valColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: subColor.withValues(alpha: 0.65),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 55,
            endIndent: 12,
            color: dividerColor,
          ),
      ],
    );
  }
}

/// Nano 专属“关于”独立页面（对齐 应用设置.html `openPage('about')` 与桌面端/移动端自适应规范）
class NanoAboutPage extends StatelessWidget {
  static const String officialWebsiteUrl = 'https://nanocloudapk.github.io';

  final String version;

  const NanoAboutPage({
    super.key,
    this.version = '',
  });

  @override
  Widget build(BuildContext context) {
    final appName = BrandConfig.nano.appName;
    final hasChannel = BrandConfig.nano.telegramChannelUrl.isNotEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDesktopPlatform = PlatformUtils.isDesktop;

    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subColor = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final verBg =
        isDark ? const Color(0x29A07DFF) : const Color(0x147C60F2);
    final verFg =
        isDark ? const Color(0xFFB3A8EE) : const Color(0xFF7C5CF2);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NanoSettingsBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 640;
              final isDesktop = isDesktopPlatform || isWide;
              final maxContentWidth = isWide ? 680.0 : 520.0;
              final horizontalPadding = isWide ? 24.0 : 16.0;
              final topPadding = isDesktop ? 4.0 : 6.0;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              final bottomPadding = isDesktop ? 24.0 : (safeBottom + 28.0);
              final headerHeight = isDesktop ? 48.0 : 56.0;
              final logoSize = isDesktop ? 58.0 : 70.0;
              final taglineMaxWidth = isWide ? 480.0 : 300.0;
              final minViewportHeight = math.max(
                0.0,
                constraints.maxHeight - topPadding - bottomPadding,
              );
              final isTall = constraints.maxHeight >= 680;
              final topSpacing = isTall ? (isDesktop ? 46.0 : 50.0) : (isDesktop ? 12.0 : 20.0);
              final sectionSpacing = isDesktop ? 10.0 : 16.0;

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      topPadding,
                      horizontalPadding,
                      bottomPadding,
                    ),
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minViewportHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              NanoSubPageHeader(
                                title: t.settings.support.about.listTitle,
                                height: headerHeight,
                              ),
                              SizedBox(height: topSpacing),

                              // HTML .ab Hero 区域（无矩形裁切圆形柔光 + 轨道 Logo + 应用名 + 版本胶囊 + 介绍文案）
                              Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.topCenter,
                                children: [
                                  Positioned(
                                    top: -24,
                                    child: IgnorePointer(
                                      child: Container(
                                        width: 240,
                                        height: 240,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            center: Alignment.center,
                                            radius: 0.48,
                                            colors: isDark
                                                ? const [
                                                    Color(0x2E8B5CF6),
                                                    Color(0x128B5CF6),
                                                    Color(0x008B5CF6),
                                                  ]
                                                : const [
                                                    Color(0x218B5CF6),
                                                    Color(0x0B8B5CF6),
                                                    Color(0x008B5CF6),
                                                  ],
                                            stops: const [0.0, 0.52, 1.0],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.only(
                                      top: isDesktop ? 2 : 4,
                                      bottom: isDesktop ? 12 : 16,
                                    ),
                                    child: Column(
                                      children: [
                                        NanoOrbitalLogo(
                                          size: logoSize,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          appName,
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: titleColor,
                                          ),
                                        ),
                                        if (version.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: verBg,
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              'v$version',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: verFg,
                                              ),
                                            ),
                                          ),
                                        ],
                                        SizedBox(height: isDesktop ? 8 : 11),
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth: taglineMaxWidth,
                                          ),
                                          child: Text(
                                            t.settings.support.about.thanks,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: subColor,
                                              height: 1.65,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                              // HTML .minis 三列毛玻璃特性卡片
                              Row(
                                children: [
                                  Expanded(
                                    child: _AboutMiniCard(
                                      palette: NanoTilePalette.k6,
                                      icon: Icons.bolt_rounded,
                                      label: t.settings.support.about.featureFast,
                                      isDark: isDark,
                                      compact: isDesktop,
                                      textColor: titleColor,
                                    ),
                                  ),
                                  SizedBox(width: isWide ? 12 : 10),
                                  Expanded(
                                    child: _AboutMiniCard(
                                      palette: NanoTilePalette.k1,
                                      icon: Icons.alt_route_rounded,
                                      label: t.settings.support.about.featureSmartRoute,
                                      isDark: isDark,
                                      compact: isDesktop,
                                      textColor: titleColor,
                                    ),
                                  ),
                                  SizedBox(width: isWide ? 12 : 10),
                                  Expanded(
                                    child: _AboutMiniCard(
                                      palette: NanoTilePalette.k3,
                                      icon: Icons.shield_outlined,
                                      label: t.settings.support.about.featurePrivateDns,
                                      isDark: isDark,
                                      compact: isDesktop,
                                      textColor: titleColor,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: sectionSpacing),

                              // HTML .card.glass 外链卡片分组
                              NanoGlassCard(
                                borderRadius: 22,
                                clipContent: true,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    NanoAboutLinkItem(
                                      palette: NanoTilePalette.k5,
                                      icon: Icons.public_rounded,
                                      label: t.menu.more.features.officialWebsite,
                                      url: officialWebsiteUrl,
                                      showDivider: hasChannel,
                                    ),
                                    if (hasChannel)
                                      NanoAboutLinkItem(
                                        palette: NanoTilePalette.k2,
                                        icon: Icons.send_rounded,
                                        label: t.menu.more.support.channel,
                                        url: BrandConfig.nano.telegramChannelUrl,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // HTML .foot 版权页脚
                          Padding(
                            padding: EdgeInsets.only(
                              top: isDesktop ? 16 : 24,
                              bottom: 4,
                            ),
                            child: Text(
                              t.settings.support.about.copyright(appName: appName),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: subColor.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AboutMiniCard extends StatelessWidget {
  final NanoTilePalette palette;
  final IconData icon;
  final String label;
  final bool isDark;
  final bool compact;
  final Color textColor;

  const _AboutMiniCard({
    required this.palette,
    required this.icon,
    required this.label,
    required this.isDark,
    this.compact = false,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return NanoGlassCard(
      borderRadius: 20,
      lightShadowBlur: 18,
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: compact ? 10 : 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NanoSquircleTile.fromPalette(
            palette: palette,
            icon: icon,
            isDark: isDark,
            size: 34,
            iconSize: 18,
            borderRadius: 11,
          ),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
