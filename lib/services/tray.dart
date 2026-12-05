import 'dart:io';

import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/connection.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

class TrayService with TrayListener, WindowListener {
  ConnectionController? sb;

  static final TrayService _instance = TrayService._internal();
  factory TrayService() => _instance;
  TrayService._internal();

  void setSb(ConnectionController sb) {
    this.sb = sb;
  }

  Future<void> initSystemTray() async {
    // 初始化系统托盘
    await trayManager.setIcon(
      Platform.isWindows
          ? BrandUiConfig.windowsTrayIcon
          : BrandUiConfig.trayIcon,
    );

    // 设置托盘提示文本
    await trayManager.setToolTip(BrandConfig.appName);

    // 设置托盘菜单
    Menu menu = Menu(
      items: [
        MenuItem(key: 'show_window', label: t.general.showWindow),
        MenuItem.separator(),
        MenuItem(key: 'exit_app', label: t.general.exit),
      ],
    );
    await trayManager.setContextMenu(menu);

    // 添加监听器
    trayManager.addListener(this);
    windowManager.addListener(this);
  }

  @override
  void onTrayIconMouseDown() {
    // 左键点击托盘图标显示窗口
    _showWindow();
  }

  @override
  void onTrayIconRightMouseDown() {
    // 右键点击显示菜单（自动处理）
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show_window':
        _showWindow();
        break;
      case 'exit_app':
        _exitApp();
        break;
    }
  }

  @override
  void onWindowClose() {
    // 拦截窗口关闭事件，最小化到托盘
    _hideWindow();
  }

  void _showWindow() async {
    await windowManager.show();
    await windowManager.focus();
  }

  void _hideWindow() async {
    await windowManager.hide();
  }

  void _exitApp() async {
    // SingboxState
    try {
      await sb?.stop(preserveAutoConnect: true);
    } catch (_) {}
    await trayManager.destroy();
    exit(0);
  }

  void dispose() {
    trayManager.removeListener(this);
    windowManager.removeListener(this);
  }
}
