import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// 全局共享的低帧率环境动效时钟（默认 20 FPS / 50ms 间隔）。
///
/// 为什么用单个共享 `Timer.periodic` 替代多个常驻 `Ticker`：
/// 1. Flutter 的 `RendererBinding.drawFrame()` 在存在任意活跃 `Ticker` 时，
///    每个 VSync（60/120Hz）都会执行 `compositeFrame()` 并触发整窗 `GPURasterizer::Draw`。
/// 2. 改用单一共享 `Timer` 后，帧间没有任何活跃 `Ticker`，Flutter 渲染管线在
///    两次 tick 之间完全休眠，真正把 `GPURasterizer::Draw` 压到 20 FPS；
/// 3. 所有首页/侧边栏/我的页装饰动效在同一帧同步更新，彻底消除错峰重绘；
/// 4. 基于引用计数管理定时器启停：无监听者或窗口隐藏/最小化时自动 `cancel()`，
///    保证后台 0% CPU 且测试销毁后无悬挂 Timer。
class NanoAmbientClock {
  NanoAmbientClock._();

  static final NanoAmbientClock instance = NanoAmbientClock._();

  static const int defaultFps = 20;
  static const int fastFps = 60;

  final Set<void Function(double seconds, double dt)> _callbacks = {};
  final Set<Object> _fastRequests = {};

  Timer? _timer;
  int _activeFps = defaultFps;
  bool _appVisible = true;
  double _elapsedSeconds = 0.0;
  int? _lastWallMicros;

  double get elapsedSeconds => _elapsedSeconds;

  bool get isRunning => _timer != null;

  /// 由 [AppTickerLifecycleGate] 在前后台 / 最小化 / 隐藏至托盘切换时同步调用。
  void setAppVisible(bool visible) {
    if (_appVisible == visible) return;
    _appVisible = visible;
    if (!visible) {
      _stopTimer();
    } else {
      _syncTimer();
    }
  }

  void addCallback(void Function(double seconds, double dt) callback) {
    _callbacks.add(callback);
    _syncTimer();
  }

  void removeCallback(void Function(double seconds, double dt) callback) {
    _callbacks.remove(callback);
    if (_callbacks.isEmpty) {
      _stopTimer();
    }
  }

  /// 短暂高频状态（如 VPN 连接中过渡动画）可申请临时提升帧率，结束后释放。
  void setFastMode(Object token, bool enabled) {
    final changed = enabled
        ? _fastRequests.add(token)
        : _fastRequests.remove(token);
    if (changed) {
      _syncTimer();
    }
  }

  int get _desiredFps => _fastRequests.isNotEmpty ? fastFps : defaultFps;

  void _syncTimer() {
    if (!_appVisible || _callbacks.isEmpty) {
      _stopTimer();
      return;
    }
    final desired = _desiredFps;
    if (_timer != null && _activeFps == desired) return;
    _stopTimer();
    _activeFps = desired;
    _lastWallMicros = null;
    final intervalMs = (1000 / desired).round();
    _timer = Timer.periodic(Duration(milliseconds: intervalMs), _onTimer);
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _lastWallMicros = null;
  }

  void _onTimer(Timer timer) {
    if (!_appVisible || _callbacks.isEmpty) {
      _stopTimer();
      return;
    }
    final nominalDt = 1.0 / _activeFps;
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final prev = _lastWallMicros;
    _lastWallMicros = nowMicros;

    // 在真机上使用真实时间增量（钳制上限防切后台回来跳变）；
    // 在 Widget 测试 FakeAsync 中 DateTime.now() 可能与虚拟时钟不同步，退回标称步长。
    double dt;
    if (prev == null) {
      dt = nominalDt;
    } else {
      final wallDt = (nowMicros - prev) / 1e6;
      dt = (wallDt > 0.001 && wallDt < 0.25) ? wallDt : nominalDt;
    }

    _elapsedSeconds += dt;
    final snapshot = List<void Function(double, double)>.of(_callbacks);
    for (final cb in snapshot) {
      if (_callbacks.contains(cb)) {
        cb(_elapsedSeconds, dt);
      }
    }
  }
}

/// 订阅全局共享 [NanoAmbientClock] 的轻量时钟适配器（输出累计秒数）。
///
/// 保持与原先相同的 API（`vsync`、`targetFps`、`listenable`、`setEnabled` 等），
/// 但底层不再持有常驻 Flutter `Ticker`，从而消除 60 FPS VSync 空转。
class NanoThrottledClock {
  final ValueNotifier<double> _clock = ValueNotifier<double>(0.0);
  final Object _fastToken = Object();
  int _targetFps;
  bool _enabled = false;
  bool _disposed = false;
  double _localSeconds = 0.0;
  double _accumDt = 0.0;

  NanoThrottledClock({
    TickerProvider? vsync,
    int targetFps = NanoAmbientClock.defaultFps,
  }) : _targetFps = targetFps;

  ValueListenable<double> get listenable => _clock;

  double get value => _clock.value;

  bool get isActive => _enabled;

  void setTargetFps(int targetFps) {
    if (_targetFps == targetFps) return;
    _targetFps = targetFps;
    if (_enabled) {
      NanoAmbientClock.instance.setFastMode(_fastToken, _targetFps > 30);
    }
  }

  void start() {
    if (_disposed || _enabled) return;
    _enabled = true;
    _accumDt = 0.0;
    NanoAmbientClock.instance.setFastMode(_fastToken, _targetFps > 30);
    NanoAmbientClock.instance.addCallback(_onTick);
  }

  void stop() {
    if (!_enabled) return;
    _enabled = false;
    NanoAmbientClock.instance.removeCallback(_onTick);
    NanoAmbientClock.instance.setFastMode(_fastToken, false);
  }

  void setEnabled(bool enabled) {
    if (enabled) {
      start();
    } else {
      stop();
    }
  }

  void _onTick(double _, double dt) {
    if (_disposed || !_enabled) return;
    _accumDt += dt;
    final minInterval = (1.0 / _targetFps) - 0.002;
    if (_accumDt < minInterval) return;
    _localSeconds += _accumDt;
    _accumDt = 0.0;
    _clock.value = _localSeconds;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
    _clock.dispose();
  }
}

/// 订阅全局共享 [NanoAmbientClock] 的步进适配器（供火花仿真、状态脉冲点使用）。
class NanoThrottledTicker {
  final void Function(Duration elapsed, double dt) onStep;
  final Object _fastToken = Object();
  final int _targetFps;
  final double _maxDt;
  bool _enabled = false;
  bool _disposed = false;
  double _localSeconds = 0.0;
  double _accumDt = 0.0;

  NanoThrottledTicker({
    TickerProvider? vsync,
    required this.onStep,
    int targetFps = NanoAmbientClock.defaultFps,
    double maxDt = 0.05,
  }) : _targetFps = targetFps,
       _maxDt = maxDt;

  bool get isActive => _enabled;

  void start() {
    if (_disposed || _enabled) return;
    _enabled = true;
    _accumDt = 0.0;
    NanoAmbientClock.instance.setFastMode(_fastToken, _targetFps > 30);
    NanoAmbientClock.instance.addCallback(_onTick);
  }

  void stop() {
    if (!_enabled) return;
    _enabled = false;
    NanoAmbientClock.instance.removeCallback(_onTick);
    NanoAmbientClock.instance.setFastMode(_fastToken, false);
  }

  void setEnabled(bool enabled) {
    if (enabled) {
      start();
    } else {
      stop();
    }
  }

  void _onTick(double _, double dt) {
    if (_disposed || !_enabled) return;
    _accumDt += dt;
    final minInterval = (1.0 / _targetFps) - 0.002;
    if (_accumDt < minInterval) return;
    final stepDt = _accumDt.clamp(0.0, _maxDt);
    _localSeconds += _accumDt;
    _accumDt = 0.0;
    onStep(Duration(microseconds: (_localSeconds * 1e6).round()), stepDt);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
  }
}
