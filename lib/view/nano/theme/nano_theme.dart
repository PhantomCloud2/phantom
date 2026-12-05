import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:phantom/core/theme/tokens.dart';

/// Nano 品牌的专属紫白色彩规范
class NanoColors {
  const NanoColors._();

  static const Color primaryPurple = Color(0xFF6F32E8);
  static const Color accentPurple = Color(0xFF6E59F2);
  static const Color deepPurple = Color(0xFF422CE0);
  static const Color lightPurple = Color(0xFFF1EEFF);
  static const Color softPurple = Color(0xFFECEBFF);
  static const Color borderPurple = Color(0xFFEBE9F6);
  static const Color borderSubtle = Color(0xFFE2E2F0);
  static const Color bgGradientStart = Color(0xFFF5F3FF);
  static const Color bgGradientEnd = Color(0xFFF6F5FB);
  static const Color textPrimary = Color(0xFF1D1D1F);
  static const Color textSecondary = Color(0xFF706599);
  static const Color textMuted = Color(0xFF8E8EA9);
  static const Color cardBg = Colors.white;
  static const Color uploadGreen = Color(0xFF34C759);
  static const Color downloadPurple = Color(0xFF6F32E8);

  // 商城同款柔和淡紫与按钮渐变规范
  static const Color storePrimary = Color(0xFF8A5AF6);
  static const Color storeBtn1 = Color(0xFF8E65F7);
  static const Color storeBtn2 = Color(0xFF7B70F6);
  static const Color storeBtnShadow = Color(0x478A5AF6);

  static const Color storeBtn1Dark = Color(0xFF5635C2);
  static const Color storeBtn2Dark = Color(0xFF4731B0);
  static const Color storeBtnShadowDark = Color(0x52050210);

  static const LinearGradient storeBtnGradient = LinearGradient(
    colors: [storeBtn1, storeBtn2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient storeBtnGradientDark = LinearGradient(
    colors: [storeBtn1Dark, storeBtn2Dark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient storeBtnGradientOf(BuildContext context) =>
      NanoPalette.of(context).isDark ? storeBtnGradientDark : storeBtnGradient;

  static Color storeBtnShadowOf(BuildContext context) =>
      NanoPalette.of(context).isDark ? storeBtnShadowDark : storeBtnShadow;

  /// 套餐卡片「流量重置」等元信息文本渐变紫（统一主紫）
  static const LinearGradient resetGradient = LinearGradient(
    colors: [Color(0xFF5A3FE0), Color(0xFF8A63F5)],
  );

  static const LinearGradient resetGradientDark = LinearGradient(
    colors: [Color(0xFFB39DFF), Color(0xFFDDD2FF)],
  );
}

/// Nano 深浅色自适应语义色彩令牌（支持深邃星夜紫夜间模式与裸 MaterialApp 单测兜底）
@immutable
class NanoPalette extends ThemeExtension<NanoPalette> {
  final bool isDark;
  final Color bgCanvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceSoft;
  final Color border;
  final Color borderSubtle;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color brandPrimary;
  final Color successBg;
  final Color successBorder;
  final Color successFg;
  final Color warningBg;
  final Color warningBorder;
  final Color warningFg;
  final Color dangerBg;
  final Color dangerBorder;
  final Color dangerFg;
  final Color shadowColor;

  const NanoPalette({
    required this.isDark,
    required this.bgCanvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceSoft,
    required this.border,
    required this.borderSubtle,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.brandPrimary,
    required this.successBg,
    required this.successBorder,
    required this.successFg,
    required this.warningBg,
    required this.warningBorder,
    required this.warningFg,
    required this.dangerBg,
    required this.dangerBorder,
    required this.dangerFg,
    required this.shadowColor,
  });

  static const NanoPalette light = NanoPalette(
    isDark: false,
    bgCanvas: Color(0xFFF6F5FB),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF8F5FF),
    surfaceSoft: Color(0xFFF1EEFF),
    border: Color(0xFFE4DCF7),
    borderSubtle: Color(0xFFEBE9F6),
    divider: Color(0x177C60F2),
    textPrimary: Color(0xFF271C66),
    textSecondary: Color(0xFF706599),
    textMuted: Color(0xFF918BAB),
    brandPrimary: Color(0xFF6F32E8),
    successBg: Color(0xFFECFDF3),
    successBorder: Color(0xFFB7EBCD),
    successFg: Color(0xFF067647),
    warningBg: Color(0xFFFFFAEB),
    warningBorder: Color(0xFFFEDF89),
    warningFg: Color(0xFFB54708),
    dangerBg: Color(0xFFFEF3F2),
    dangerBorder: Color(0xFFFECDCA),
    dangerFg: Color(0xFFB42318),
    shadowColor: Color(0x13412D6E),
  );

  static const NanoPalette dark = NanoPalette(
    isDark: true,
    bgCanvas: Color(0xFF0E0B1C),
    surface: Color(0xFF1C1732),
    surfaceElevated: Color(0xFF241D42),
    surfaceSoft: Color(0xFF2A2345),
    border: Color(0xFF332B54),
    borderSubtle: Color(0x1FFFFFFF),
    divider: Color(0x14FFFFFF),
    textPrimary: Color(0xFFF4F1FF),
    textSecondary: Color(0xFFB8B1D6),
    textMuted: Color(0xFF8D86AD),
    brandPrimary: Color(0xFFA78BFF),
    successBg: Color(0xFF143326),
    successBorder: Color(0xFF1F5B42),
    successFg: Color(0xFF34D399),
    warningBg: Color(0xFF362614),
    warningBorder: Color(0xFF66431A),
    warningFg: Color(0xFFFBBF24),
    dangerBg: Color(0xFF3A1922),
    dangerBorder: Color(0xFF6E2939),
    dangerFg: Color(0xFFFB7185),
    shadowColor: Color(0x59000000),
  );

  /// 自动读取扩展；单测中使用裸 MaterialApp 时按 Brightness 优雅回退
  static NanoPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<NanoPalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  NanoPalette copyWith({
    bool? isDark,
    Color? bgCanvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceSoft,
    Color? border,
    Color? borderSubtle,
    Color? divider,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? brandPrimary,
    Color? successBg,
    Color? successBorder,
    Color? successFg,
    Color? warningBg,
    Color? warningBorder,
    Color? warningFg,
    Color? dangerBg,
    Color? dangerBorder,
    Color? dangerFg,
    Color? shadowColor,
  }) {
    return NanoPalette(
      isDark: isDark ?? this.isDark,
      bgCanvas: bgCanvas ?? this.bgCanvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      divider: divider ?? this.divider,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      brandPrimary: brandPrimary ?? this.brandPrimary,
      successBg: successBg ?? this.successBg,
      successBorder: successBorder ?? this.successBorder,
      successFg: successFg ?? this.successFg,
      warningBg: warningBg ?? this.warningBg,
      warningBorder: warningBorder ?? this.warningBorder,
      warningFg: warningFg ?? this.warningFg,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      dangerFg: dangerFg ?? this.dangerFg,
      shadowColor: shadowColor ?? this.shadowColor,
    );
  }

  @override
  NanoPalette lerp(NanoPalette? other, double t) {
    if (other == null) return this;
    return NanoPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceSoft: Color.lerp(surfaceSoft, other.surfaceSoft, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      brandPrimary: Color.lerp(brandPrimary, other.brandPrimary, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
      successFg: Color.lerp(successFg, other.successFg, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      warningFg: Color.lerp(warningFg, other.warningFg, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      dangerFg: Color.lerp(dangerFg, other.dangerFg, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
    );
  }
}

/// Nano 品牌专属 ThemeData 构建器
class NanoTheme {
  const NanoTheme._();

  static const List<String> _fontFamilyFallback = [
    'PingFangSC-Regular',
    'Robot',
    'Noto Sans SC',
    'Droid Sans Fallback',
    'Microsoft YaHei',
  ];

  static const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.windows: ZoomPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
    },
  );

  static final ActionIconThemeData _actionIcons = ActionIconThemeData(
    backButtonIconBuilder: (BuildContext context) => const Icon(
      Icons.arrow_back_ios_new_rounded,
      size: 19,
    ),
  );

  static final ThemeData _lightTheme = _buildLight();
  static final ThemeData _darkTheme = _buildDark();

  static ThemeData light() => _lightTheme;

  static ThemeData dark() => _darkTheme;

  static ThemeData _buildLight() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: NanoColors.primaryPurple,
      brightness: Brightness.light,
    ).copyWith(
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'MiSans',
      fontFamilyFallback: _fontFamilyFallback,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: NanoColors.bgGradientEnd,
      focusColor: const Color(0x1F6F32E8),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        prefixIconColor: const Color(0xFF8E8EA9),
        suffixIconColor: const Color(0xFF8E8EA9),
        iconColor: const Color(0xFF8E8EA9),
        hintStyle: const TextStyle(
          color: Color(0xFF9E9E9E),
          fontSize: 14,
          fontWeight: FontWeight.normal,
        ),
        labelStyle: const TextStyle(
          color: Color(0xFF616161),
          fontSize: 14,
          fontWeight: FontWeight.normal,
        ),
        floatingLabelStyle: const TextStyle(
          color: Color(0xFF48484A),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E2E8), width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E2E8), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF8E8EA9), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: NanoColors.cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: NanoColors.borderPurple, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        iconTheme: IconThemeData(color: NanoColors.textPrimary),
        titleTextStyle: TextStyle(
          color: NanoColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      pageTransitionsTheme: _pageTransitions,
      dividerColor: NanoColors.borderPurple,
      actionIconTheme: _actionIcons,
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
        titleTextStyle: const TextStyle(
          color: NanoColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        backgroundColor: const Color(0xFF1E1E2E),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      extensions: const [
        PhantomTokens(
          cardRadius: 18.0,
          smallCardRadius: 12.0,
          cardElevation: 2.0,
          cardBorderWidth: 1.0,
          pageHorizontalPadding: 16.0,
          isNano: true,
        ),
        NanoPalette.light,
      ],
    );
  }

  static ThemeData _buildDark() {
    const darkPalette = NanoPalette.dark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: NanoColors.primaryPurple,
      brightness: Brightness.dark,
    ).copyWith(
      primary: darkPalette.brandPrimary,
      surface: const Color(0xFF141024),
      onSurface: darkPalette.textPrimary,
      surfaceContainerHighest: darkPalette.surfaceElevated,
      outline: darkPalette.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'MiSans',
      fontFamilyFallback: _fontFamilyFallback,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkPalette.bgCanvas,
      focusColor: const Color(0x33A78BFF),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1E1935),
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        prefixIconColor: const Color(0xFF9E96C0),
        suffixIconColor: const Color(0xFF9E96C0),
        iconColor: const Color(0xFF9E96C0),
        hintStyle: const TextStyle(
          color: Color(0xFF7D769C),
          fontSize: 14,
          fontWeight: FontWeight.normal,
        ),
        labelStyle: const TextStyle(
          color: Color(0xFFB8B1D6),
          fontSize: 14,
          fontWeight: FontWeight.normal,
        ),
        floatingLabelStyle: const TextStyle(
          color: Color(0xFFD6CEFF),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF352D58), width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF352D58), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFA78BFF), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFB7185), width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFB7185), width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: darkPalette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: darkPalette.border, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        iconTheme: IconThemeData(color: Color(0xFFF4F1FF)),
        titleTextStyle: TextStyle(
          color: Color(0xFFF4F1FF),
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      pageTransitionsTheme: _pageTransitions,
      dividerColor: const Color(0xFF2E274B),
      actionIconTheme: _actionIcons,
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF1C1730),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
        titleTextStyle: const TextStyle(
          color: Color(0xFFF4F1FF),
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        backgroundColor: const Color(0xFF251E42),
        contentTextStyle: const TextStyle(
          color: Color(0xFFF4F1FF),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      extensions: const [
        PhantomTokens(
          cardRadius: 18.0,
          smallCardRadius: 12.0,
          cardElevation: 2.0,
          cardBorderWidth: 1.0,
          pageHorizontalPadding: 16.0,
          isNano: true,
        ),
        NanoPalette.dark,
      ],
    );
  }
}
