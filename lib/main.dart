import "package:flutter/material.dart";
import 'package:phantom/core/localization/translations.dart';
import 'package:phantom/services/tray.dart';
import "package:phantom/utils/local_storage.dart";
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter_single_instance/flutter_single_instance.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:phantom/store/i18n.dart';
import 'package:phantom/utils/platform_utils.dart';
import "app.dart";

Future<void> runWithAdminPrivileges() async {
  if (Platform.isMacOS && !PlatformUtils.isMacOS26OrAbove) {
    try {
      final result = await Process.run('id', ['-u']);
      if (result.stdout.toString().trim() != '0') {
        final script =
            '''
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

Future<void> main() async {
  // 必须先初始化 Flutter 绑定
  WidgetsFlutterBinding.ensureInitialized();

  // 确保 cache 目录存在，flutter_single_instance 和 libcore.dylib 启动时
  // 会在 ~/Library/Caches/<bundle-id>/ 下写文件，DMG 首次安装后该目录不存在
  if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
    final cacheDir = await getApplicationCacheDirectory();
    await cacheDir.create(recursive: true);
  }

  if (!await FlutterSingleInstance().isFirstInstance()) {
    exit(0);
  }
  
  await runWithAdminPrivileges();

  await LocalStorage.initSharedPreferences();

  // 初始化国际化
  await I18nManager().initialize();

  const minSize = Size(800, 500);
  const launchSize = Size(900, 630);

  // 初始化窗口管理器（仅在桌面平台）
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    await windowManager.ensureInitialized();

    WindowOptions windowOptions = const WindowOptions(
      size: launchSize,
      minimumSize: minSize,
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden, // 隐藏系统标题栏
    );

    // 设置窗口关闭时不退出应用
    await windowManager.setPreventClose(true);

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();

      // 初始化系统托盘
      await TrayService().initSystemTray();
    });
  }

  runApp(ProviderScope(child: TranslationProvider(child: const UwU())));

  // 配置bitsdojo_window（仅在桌面平台）
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    doWhenWindowReady(() {
      final win = appWindow;
      const initialSize = launchSize;
      win.minSize = minSize;
      win.size = initialSize;
      win.alignment = Alignment.center;
      win.title = "Phantom";
      win.show();
    });
  }
}
