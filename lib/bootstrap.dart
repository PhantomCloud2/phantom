import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_single_instance/flutter_single_instance.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/services/tray.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

Future<void> runWithAdminPrivileges() async {
  if (Platform.isMacOS && !PlatformUtils.isMacOS26OrAbove) {
    try {
      final result = await Process.run('id', ['-u']);
      if (result.stdout.toString().trim() != '0') {
        final script = '''
    do shell script "${Platform.resolvedExecutable} > /dev/null 2>&1 &" with administrator privileges
    ''';
        await Process.run('osascript', ['-e', script]);
        exit(0);
      }
    } catch (e) {
      debugPrint('Error checking admin privileges: $e');
    }
  }
}

Future<Size?> _getActiveDisplayLogicalSize() async {
  try {
    final primaryDisplay = await screenRetriever.getPrimaryDisplay();
    var targetDisplay = primaryDisplay;

    try {
      final allDisplays = await screenRetriever.getAllDisplays();
      if (allDisplays.length > 1) {
        final cursorPoint = await screenRetriever.getCursorScreenPoint();
        for (final display in allDisplays) {
          final origin = display.visiblePosition;
          if (origin != null &&
              Rect.fromLTWH(
                origin.dx,
                origin.dy,
                display.size.width,
                display.size.height,
              ).contains(cursorPoint)) {
            targetDisplay = display;
            break;
          }
        }
      }
    } catch (_) {
      // 部分平台不支持全局光标查询时直接使用主显示器
    }

    final usableSize = targetDisplay.visibleSize ?? targetDisplay.size;
    if (usableSize.width > 0 && usableSize.height > 0) {
      return usableSize;
    }
  } catch (e) {
    debugPrint('[bootstrap] 获取屏幕尺寸失败，尝试备用方案: $e');
  }

  final displays = PlatformDispatcher.instance.displays;
  if (displays.isNotEmpty) {
    final primary = displays.first;
    final dpr = primary.devicePixelRatio > 0 ? primary.devicePixelRatio : 1.0;
    final logicalSize = primary.size / dpr;
    if (logicalSize.width > 0 && logicalSize.height > 0) {
      return logicalSize;
    }
  }
  return null;
}

/// 跨品牌通用的应用启动初始化装配逻辑
Future<void> bootstrapApplication({
  required AppBrandConfig brand,
  required AppBrandUiConfig uiConfig,
  required Widget Function(SharedPreferences preferences) appBuilder,
}) async {
  // 设置当前全局品牌引用
  BrandConfig.current = brand;
  BrandUiConfig.current = uiConfig;

  // 必须先初始化 Flutter 绑定
  WidgetsFlutterBinding.ensureInitialized();

  // 全局异常兜底与错误日志，防止未捕获异常导致应用崩溃
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError] ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[PlatformDispatcher] 未捕获异常: $error\n$stack');
    return true; // 拦截阻止桌面端崩溃闪退
  };

  // 确保 cache 目录存在
  if (PlatformUtils.isDesktop) {
    try {
      final cacheDir = await getApplicationCacheDirectory();
      await cacheDir.create(recursive: true);
    } catch (e) {
      debugPrint('[bootstrap] 缓存目录初始化跳过: $e');
    }
  }

  // 桌面单例检查
  if (!await FlutterSingleInstance().isFirstInstance()) {
    exit(0);
  }

  // await runWithAdminPrivileges();

  // 初始化国际化并注入当前品牌名称
  await I18nManager().initialize(appName: brand.appName);

  // 初始化窗口管理器（仅在桌面平台）
  if (PlatformUtils.isDesktop) {
    await windowManager.ensureInitialized();

    final displaySize = await _getActiveDisplayLogicalSize();
    final launchSize = uiConfig.resolveLaunchSizeForDisplay(displaySize);

    final windowOptions = WindowOptions(
      size: launchSize,
      minimumSize: uiConfig.windowMinSize,
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden, // 隐藏系统标题栏
      title: brand.appName,
    );

    await windowManager.setPreventClose(true);

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();

      // 初始化系统托盘
      await TrayService().initSystemTray();
    });
  }

  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(
          SharedPreferencesAdapter(preferences),
        ),
        brandConfigProvider.overrideWithValue(brand),
      ],
      child: TranslationProvider(
        child: appBuilder(preferences),
      ),
    ),
  );
}
