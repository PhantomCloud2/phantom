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
  /// - 侧边栏固定 240px，商城 / 邀请 / 签到 / 申请代理双栏阈值为 640px（即窗口 >= 880px）；
  ///   在屏幕宽度允许时，优先保证 >= 960px（内容区 720px），极端紧凑横屏至少争取 >= 900px（内容区 660px），
  ///   使四大核心页面默认即进入双列布局；
  /// - 在中小屏（<= 1360×780）按比例舒适缩放；在 1080p / 2K / 4K 等高分屏上采用平方根缓坡渐进放大并封顶 `1100×700`，
  ///   避免高分屏默认窗口过大导致首页、设置等页面四周留白太空；
  /// - 始终约束在屏幕可用区 94% 与宽高比 `[1.45, 1.72]` 内，防止在极端或竖屏分辨率下越界；
  /// - 若无法获取有效的显示器尺寸，则回退至 [windowLaunchSize]。
  Size resolveLaunchSizeForDisplay(Size? displaySize) {
    if (displaySize == null ||
        !displaySize.width.isFinite ||
        !displaySize.height.isFinite ||
        displaySize.width <= 0 ||
        displaySize.height <= 0) {
      return windowLaunchSize;
    }

    const pivotDisplayWidth = 1360.0;
    const pivotDisplayHeight = 780.0;
    const baseWidthRatio = 0.72;
    const baseHeightRatio = 0.79;
    const pivotWidth = 980.0;
    const pivotHeight = 616.0;
    const comfortableTwoColumnWidth = 960.0;
    const minTwoColumnWidth = 900.0;
    const maxLaunchWidth = 1100.0;
    const maxLaunchHeight = 700.0;
    const highResSpanWidth = 2200.0;
    const highResSpanHeight = 1332.0;
    const maxScreenCoverage = 0.94;
    const minAspectRatio = 1.45;
    const maxAspectRatio = 1.72;

    final safeMaxWidth = (displaySize.width * maxScreenCoverage).floorToDouble();
    final safeMaxHeight = (displaySize.height * maxScreenCoverage).floorToDouble();
    final upperWidth = math.min(maxLaunchWidth, safeMaxWidth);
    final upperHeight = math.min(maxLaunchHeight, safeMaxHeight);
    if (upperWidth <= 0 || upperHeight <= 0) {
      return windowLaunchSize;
    }

    final double lowerWidth;
    if (upperWidth >= comfortableTwoColumnWidth) {
      lowerWidth = comfortableTwoColumnWidth;
    } else if (upperWidth >= minTwoColumnWidth) {
      lowerWidth = minTwoColumnWidth;
    } else {
      lowerWidth = math.min(windowMinSize.width, upperWidth);
    }
    final lowerHeight = math.min(windowMinSize.height, upperHeight);

    final double targetWidth;
    if (displaySize.width <= pivotDisplayWidth) {
      targetWidth = displaySize.width * baseWidthRatio;
    } else {
      final t = ((displaySize.width - pivotDisplayWidth) / highResSpanWidth)
          .clamp(0.0, 1.0);
      targetWidth = pivotWidth + (maxLaunchWidth - pivotWidth) * math.sqrt(t);
    }

    final double targetHeight;
    if (displaySize.height <= pivotDisplayHeight) {
      targetHeight = displaySize.height * baseHeightRatio;
    } else {
      final t = ((displaySize.height - pivotDisplayHeight) / highResSpanHeight)
          .clamp(0.0, 1.0);
      targetHeight = pivotHeight + (maxLaunchHeight - pivotHeight) * math.sqrt(t);
    }

    var width = targetWidth.clamp(lowerWidth, upperWidth);
    var height = targetHeight.clamp(lowerHeight, upperHeight);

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
