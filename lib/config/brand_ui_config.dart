import 'package:flutter/widgets.dart';

/// 品牌视觉与窗口配置接口
abstract class AppBrandUiConfig {
  const AppBrandUiConfig();

  Size get windowMinSize;
  Size get windowLaunchSize;
  String get trayIcon;
  String get windowsTrayIcon;
  String get appLogo;
  String get logoTitle;
}

/// 品牌 UI 全局静态访问器与默认实例
class BrandUiConfig {
  const BrandUiConfig._();

  /// 当前运行时的全局品牌 UI 配置引用
  static AppBrandUiConfig current = const PhantomUiConfig();

  static Size get windowMinSize => current.windowMinSize;
  static Size get windowLaunchSize => current.windowLaunchSize;
  static String get trayIcon => current.trayIcon;
  static String get windowsTrayIcon => current.windowsTrayIcon;
  static String get appLogo => current.appLogo;
  static String get logoTitle => current.logoTitle;

  static const AppBrandUiConfig phantom = PhantomUiConfig();
  static const AppBrandUiConfig nano = NanoUiConfig();
}

/// Phantom 视觉配置
class PhantomUiConfig extends AppBrandUiConfig {
  const PhantomUiConfig();

  @override
  Size get windowMinSize => const Size(800, 500);

  @override
  Size get windowLaunchSize => const Size(900, 630);

  @override
  String get trayIcon => 'assets/images/phantom/app-logo.png';

  @override
  String get windowsTrayIcon => 'assets/images/phantom/app-logo.ico';

  @override
  String get appLogo => 'assets/images/phantom/app-logo.png';

  @override
  String get logoTitle => 'assets/images/phantom/logo-t.png';
}

/// Nano 视觉配置
class NanoUiConfig extends AppBrandUiConfig {
  const NanoUiConfig();

  @override
  Size get windowMinSize => const Size(800, 500);

  @override
  Size get windowLaunchSize => const Size(900, 630);

  @override
  String get trayIcon => 'assets/images/nano/app-logo.png';

  @override
  String get windowsTrayIcon => 'assets/images/nano/app-logo.ico';

  @override
  String get appLogo => 'assets/images/nano/app-logo.png';

  @override
  String get logoTitle => 'assets/images/nano/logo-t.png';
}
