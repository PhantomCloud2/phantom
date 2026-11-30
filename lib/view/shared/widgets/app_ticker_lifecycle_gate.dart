import 'package:material_ui/material_ui.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';
import 'package:window_manager/window_manager.dart';

/// 全局动画生命周期门控：
/// 当应用退入后台、桌面窗口被最小化或隐藏至系统托盘时，自动关闭子树 [TickerMode]，
/// 使所有装饰动画与循环 [Ticker] 立即停止调度，避免后台空转占用 CPU。
class AppTickerLifecycleGate extends StatefulWidget {
  final Widget child;

  const AppTickerLifecycleGate({super.key, required this.child});

  @override
  State<AppTickerLifecycleGate> createState() => _AppTickerLifecycleGateState();
}

class _AppTickerLifecycleGateState extends State<AppTickerLifecycleGate>
    with WidgetsBindingObserver, WindowListener {
  bool _appVisible = true;
  bool _windowVisible = true;

  bool get _tickersEnabled => _appVisible && _windowVisible;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (PlatformUtils.isDesktop) {
      windowManager.addListener(this);
    }
  }

  @override
  void dispose() {
    NanoAmbientClock.instance.setAppVisible(true);
    if (PlatformUtils.isDesktop) {
      windowManager.removeListener(this);
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _setAppVisible(bool visible) {
    if (_appVisible == visible || !mounted) return;
    setState(() => _appVisible = visible);
    NanoAmbientClock.instance.setAppVisible(_tickersEnabled);
  }

  void _setWindowVisible(bool visible) {
    if (_windowVisible == visible || !mounted) return;
    setState(() => _windowVisible = visible);
    NanoAmbientClock.instance.setAppVisible(_tickersEnabled);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
      case AppLifecycleState.inactive:
        _setAppVisible(true);
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _setAppVisible(false);
    }
  }

  @override
  void onWindowMinimize() {
    _setWindowVisible(false);
  }

  @override
  void onWindowClose() {
    // 桌面端关闭按钮由 TrayService 拦截并隐藏窗口至托盘，同步暂停动画。
    _setWindowVisible(false);
  }

  @override
  void onWindowRestore() {
    _setWindowVisible(true);
  }

  @override
  void onWindowFocus() {
    _setWindowVisible(true);
  }

  @override
  void onWindowEvent(String eventName) {
    if (eventName == 'hide') {
      _setWindowVisible(false);
    } else if (eventName == 'show') {
      _setWindowVisible(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TickerMode(enabled: _tickersEnabled, child: widget.child);
  }
}
