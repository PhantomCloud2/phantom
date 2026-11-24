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

  static const LinearGradient storeBtnGradient = LinearGradient(
    colors: [storeBtn1, storeBtn2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// 套餐卡片「流量重置」等元信息文本渐变紫（统一主紫）
  static const LinearGradient resetGradient = LinearGradient(
    colors: [Color(0xFF5A3FE0), Color(0xFF8A63F5)],
  );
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

  static ThemeData light() {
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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        },
      ),
      dividerColor: NanoColors.borderPurple,
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (BuildContext context) => const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 19,
        ),
      ),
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
      ],
    );
  }
}
