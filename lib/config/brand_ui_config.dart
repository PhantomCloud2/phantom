import 'dart:math' as math;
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

  /// 根据当前显示器的可用尺寸（逻辑像素）计算默认启动窗口大小。
  /// - 侧边栏固定 240px，签到/邀请/代理申请双栏阈值为 680px（即窗口 >= 920px）；
  ///   在屏幕宽度允许时默认至少保证 960px（内容区 720px），保持适度收窄又可默认进入左右结构；
  /// - 在主流桌面屏幕上按可用区约 70% 宽 × 80% 高计算，并约束在安全边距与上限 `1280×860` 内；
  /// - 若无法获取有效的显示器尺寸，则回退至 [windowLaunchSize]。
  Size resolveLaunchSizeForDisplay(Size? displaySize) {
    if (displaySize == null ||
        !displaySize.width.isFinite ||
        !displaySize.height.isFinite ||
        displaySize.width <= 0 ||
        displaySize.height <= 0) {
      return windowLaunchSize;
    }

    const widthRatio = 0.70;
    const heightRatio = 0.80;
    const twoColumnLaunchWidth = 960.0;
    const maxLaunchWidth = 1280.0;
    const maxLaunchHeight = 860.0;
    const maxScreenCoverage = 0.94;
    const minAspectRatio = 1.45;
    const maxAspectRatio = 1.75;

    final safeMaxWidth = (displaySize.width * maxScreenCoverage).floorToDouble();
    final safeMaxHeight = (displaySize.height * maxScreenCoverage).floorToDouble();
    final upperWidth = math.min(maxLaunchWidth, safeMaxWidth);
    final upperHeight = math.min(maxLaunchHeight, safeMaxHeight);
    if (upperWidth <= 0 || upperHeight <= 0) {
      return windowLaunchSize;
    }
    final lowerWidth = upperWidth >= twoColumnLaunchWidth
        ? twoColumnLaunchWidth
        : math.min(windowMinSize.width, upperWidth);
    final lowerHeight = math.min(windowMinSize.height, upperHeight);

    var width = (displaySize.width * widthRatio).clamp(lowerWidth, upperWidth);
    var height = (displaySize.height * heightRatio).clamp(
      lowerHeight,
      upperHeight,
    );

    final ratio = width / height;
    if (ratio > maxAspectRatio) {
      width = (height * maxAspectRatio).clamp(lowerWidth, upperWidth);
      if (width / height > maxAspectRatio) {
        height = (width / maxAspectRatio).clamp(lowerHeight, upperHeight);
      }
    } else if (ratio < minAspectRatio) {
      height = (width / minAspectRatio).clamp(lowerHeight, upperHeight);
    }

    return Size(
      width.roundToDouble().clamp(lowerWidth, upperWidth),
      height.roundToDouble().clamp(lowerHeight, upperHeight),
    );
  }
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
  Size get windowLaunchSize => const Size(980, 640);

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
  Size get windowLaunchSize => const Size(980, 640);

  @override
  String get trayIcon => 'assets/images/nano/app-logo.png';

  @override
  String get windowsTrayIcon => 'assets/images/nano/app-logo.ico';

  @override
  String get appLogo => 'assets/images/nano/app-logo.png';

  @override
  String get logoTitle => 'assets/images/nano/logo-t.png';
}
