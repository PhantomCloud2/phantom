import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// Nano 主题延迟信号条与徽章的共用配色方案（全 const 实例，零额外分配）
class NanoDelayPalette {
  final Color activeColor;
  final Color signalBgColor;
  final Color signalBorderColor;
  final int activeBars;
  final Color badgeTextColor;
  final List<Color> badgeGradientColors;
  final Color badgeBorderColor;

  const NanoDelayPalette._({
    required this.activeColor,
    required this.signalBgColor,
    required this.signalBorderColor,
    required this.activeBars,
    required this.badgeTextColor,
    required this.badgeGradientColors,
    required this.badgeBorderColor,
  });

  static const _good = NanoDelayPalette._(
    activeColor: Color(0xFF20AE70),
    signalBgColor: Color(0xFFEFFAF4),
    signalBorderColor: Color(0xFFD5F0E0),
    activeBars: 4,
    badgeTextColor: Color(0xFF159B60),
    badgeGradientColors: [Color(0xFFE8FBF1), Color(0xFFF3FFF8)],
    badgeBorderColor: Color(0xFFCCEFDC),
  );

  static const _goodDark = NanoDelayPalette._(
    activeColor: Color(0xFF34D399),
    signalBgColor: Color(0xFF143326),
    signalBorderColor: Color(0xFF1F5B42),
    activeBars: 4,
    badgeTextColor: Color(0xFF34D399),
    badgeGradientColors: [Color(0xFF143326), Color(0xFF193E2F)],
    badgeBorderColor: Color(0xFF1F5B42),
  );

  static const _medium = NanoDelayPalette._(
    activeColor: Color(0xFFE5A03B),
    signalBgColor: Color(0xFFFFF7EB),
    signalBorderColor: Color(0xFFF5E2C1),
    activeBars: 3,
    badgeTextColor: Color(0xFFBD8126),
    badgeGradientColors: [Color(0xFFFFF6E7), Color(0xFFFFFBF3)],
    badgeBorderColor: Color(0xFFF4E4C8),
  );

  static const _mediumDark = NanoDelayPalette._(
    activeColor: Color(0xFFFBBF24),
    signalBgColor: Color(0xFF362614),
    signalBorderColor: Color(0xFF66431A),
    activeBars: 3,
    badgeTextColor: Color(0xFFFBBF24),
    badgeGradientColors: [Color(0xFF362614), Color(0xFF422F18)],
    badgeBorderColor: Color(0xFF66431A),
  );

  static const _slow = NanoDelayPalette._(
    activeColor: Color(0xFFDE7180),
    signalBgColor: Color(0xFFFFF2F3),
    signalBorderColor: Color(0xFFF4DADD),
    activeBars: 2,
    badgeTextColor: Color(0xFFD05F70),
    badgeGradientColors: [Color(0xFFFFF0F2), Color(0xFFFFF8F8)],
    badgeBorderColor: Color(0xFFF3D9DE),
  );

  static const _slowDark = NanoDelayPalette._(
    activeColor: Color(0xFFFB7185),
    signalBgColor: Color(0xFF3A1922),
    signalBorderColor: Color(0xFF6E2939),
    activeBars: 2,
    badgeTextColor: Color(0xFFFB7185),
    badgeGradientColors: [Color(0xFF3A1922), Color(0xFF471F2A)],
    badgeBorderColor: Color(0xFF6E2939),
  );

  static NanoDelayPalette of(DelayLevel level, {bool isDark = false}) {
    if (isDark) {
      return switch (level) {
        DelayLevel.good => _goodDark,
        DelayLevel.medium => _mediumDark,
        DelayLevel.slow || DelayLevel.timeout => _slowDark,
      };
    }
    return switch (level) {
      DelayLevel.good => _good,
      DelayLevel.medium => _medium,
      DelayLevel.slow || DelayLevel.timeout => _slow,
    };
  }
}

/// Nano 主题四格信号强度条
class NanoSignalBars extends StatelessWidget {
  final DelayLevel level;
  final bool? isDark;

  const NanoSignalBars({super.key, required this.level, this.isDark});

  static const List<double> _barHeights = [5.0, 8.0, 12.0, 16.0];

  @override
  Widget build(BuildContext context) {
    final resolvedIsDark = isDark ?? NanoPalette.of(context).isDark;
    final palette = NanoDelayPalette.of(level, isDark: resolvedIsDark);

    return Container(
      height: 26,
      constraints: const BoxConstraints(minWidth: 34),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: palette.signalBgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.signalBorderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(4, (index) {
          final isActive = index < palette.activeBars;
          return Container(
            width: 3,
            height: _barHeights[index],
            margin: EdgeInsets.only(right: index < 3 ? 3 : 0),
            decoration: BoxDecoration(
              color: isActive
                  ? palette.activeColor
                  : (resolvedIsDark
                        ? const Color(0xFF3E3563)
                        : palette.activeColor.withValues(alpha: 0.18)),
              borderRadius: BorderRadius.circular(3),
            ),
          );
        }),
      ),
    );
  }
}

/// Nano 主题延迟数值胶囊徽章
class NanoLatencyBadge extends StatelessWidget {
  final DelayInfo info;
  final double height;
  final double minWidth;
  final bool splitUnit;
  final bool? isDark;

  const NanoLatencyBadge({
    super.key,
    required this.info,
    this.height = 28,
    this.minWidth = 57,
    this.splitUnit = true,
    this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedIsDark = isDark ?? NanoPalette.of(context).isDark;
    final palette = NanoDelayPalette.of(info.level, isDark: resolvedIsDark);
    final numberText =
        info.isTimeout ? t.nodes.timeout : '${info.displayDelay}';
    final textStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: palette.badgeTextColor,
      letterSpacing: -0.15,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: minWidth),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.badgeGradientColors,
        ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: palette.badgeBorderColor, width: 1),
      ),
      alignment: Alignment.center,
      child: splitUnit
          ? Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(numberText, style: textStyle),
                if (!info.isTimeout) ...[
                  const SizedBox(width: 2),
                  Text(
                    'ms',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: palette.badgeTextColor,
                    ),
                  ),
                ],
              ],
            )
          : Text(
              info.isTimeout ? t.nodes.timeout : '${info.displayDelay} ms',
              style: textStyle,
            ),
    );
  }
}
