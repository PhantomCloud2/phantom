import "package:flutter/material.dart";
import 'package:flutter/services.dart';
import 'dart:math';
import 'package:phantom/services/tray.dart';
import "package:phantom/singbox/service/singbox_service.dart";
import "package:phantom/utils/local_storage.dart";
// import 'package:flutter_riverpod/flutter_riverpod.dart';
import "package:provider/provider.dart";
import 'package:window_manager/window_manager.dart';
import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'dart:io';
import 'package:phantom/store/sb.dart';
import 'package:phantom/store/index.dart';
import "app.dart";

// 系统托盘管理类

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStorage.initSharedPreferences();

  const launchSize = Size(1000, 766);
  const minSize = Size(800, 755);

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

  runApp(MultiProvider(
    providers: [
      Provider(create: (_) => SingboxService()),
      ChangeNotifierProvider(create: (_) => GlobalStore()),
      ChangeNotifierProvider(
        create: (context) {
          final singboxService =
              Provider.of<SingboxService>(context, listen: false);
          final store = Provider.of<GlobalStore>(context, listen: false);
          final singboxState = SingboxState(singboxService, store);
          singboxState.initService();

          return singboxState;
        },
      ),
    ],
    child: const UwU(),
  ));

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
