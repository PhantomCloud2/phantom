import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/services/desktop_background_service.dart';
import 'package:phantom/state/lifecycle.dart';

class DesktopBackgroundState {
  final ImageProvider? imageProvider;
  final bool loading;
  final int attempt;

  const DesktopBackgroundState({
    this.imageProvider,
    this.loading = false,
    this.attempt = 0,
  });
}

/// 管理桌面端并发测速背景图的加载状态、自动重试与取消逻辑。
class DesktopBackgroundController
    extends StateController<DesktopBackgroundState> {
  final DesktopBackgroundService service;
  final int maxRetries;
  final List<Duration> retryDelays;

  int _generation = 0;
  Timer? _retryTimer;
  final List<CancelToken> _activeTokens = [];
  ImageProvider? _failedDecodeProvider;
  int _decodeRetryCount = 0;
  bool _disposed = false;

  DesktopBackgroundController(
    this.service, {
    this.maxRetries = 3,
    this.retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
    ],
  }) : super(const DesktopBackgroundState());

  /// 若尚未加载且未在加载/重试中，则发起并发请求。
  void ensureLoaded() {
    if (_disposed ||
        state.imageProvider != null ||
        state.loading ||
        (_retryTimer?.isActive ?? false)) {
      return;
    }
    _generation++;
    unawaited(_runAttempt(0, _generation));
  }

  /// 强制重新并发竞速拉取背景图。
  void reload() {
    if (_disposed) return;
    _cancelPending();
    _generation++;
    _decodeRetryCount = 0;
    _failedDecodeProvider = null;
    unawaited(_runAttempt(0, _generation, clearImage: true));
  }

  /// 暂停当前在途请求与重试（保留已成功加载的图片以供切回浅色模式复用）。
  void pause() {
    if (_disposed) return;
    _cancelPending();
    _generation++;
    if (state.loading) {
      state = DesktopBackgroundState(
        imageProvider: state.imageProvider,
        loading: false,
        attempt: state.attempt,
      );
    }
  }

  /// 关闭开关时清空已加载图片并取消一切在途请求与重试。
  void reset() {
    if (_disposed) return;
    _cancelPending();
    _generation++;
    _decodeRetryCount = 0;
    _failedDecodeProvider = null;
    if (state.imageProvider != null || state.loading || state.attempt != 0) {
      state = const DesktopBackgroundState();
    }
  }

  /// 当图片解码阶段失败时清理坏图并触发重试。
  void onImageDecodeFailed(ImageProvider failedProvider) {
    if (_disposed ||
        state.imageProvider != failedProvider ||
        _failedDecodeProvider == failedProvider) {
      return;
    }
    _failedDecodeProvider = failedProvider;
    _cancelPending();
    _generation++;
    if (_decodeRetryCount < maxRetries) {
      _decodeRetryCount++;
      _scheduleRetry(_decodeRetryCount, _generation, clearImage: true);
    } else {
      state = DesktopBackgroundState(
        imageProvider: null,
        loading: false,
        attempt: _decodeRetryCount,
      );
    }
  }

  Future<void> _runAttempt(
    int attemptIndex,
    int generation, {
    bool clearImage = false,
  }) async {
    if (_disposed || generation != _generation) return;
    _cancelActiveTokens();
    state = DesktopBackgroundState(
      imageProvider: clearImage ? null : state.imageProvider,
      loading: true,
      attempt: attemptIndex,
    );

    final tokens = <CancelToken>[];
    final future = service.fetchFastest(activeTokensOut: tokens);
    _activeTokens.addAll(tokens);

    try {
      final bytes = await future;
      if (_disposed || generation != _generation) return;
      _activeTokens.clear();
      _failedDecodeProvider = null;
      state = DesktopBackgroundState(
        imageProvider: MemoryImage(bytes),
        loading: false,
        attempt: attemptIndex,
      );
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _activeTokens.clear();
      if (attemptIndex < maxRetries) {
        _scheduleRetry(attemptIndex + 1, generation);
      } else {
        state = DesktopBackgroundState(
          imageProvider: state.imageProvider,
          loading: false,
          attempt: attemptIndex,
        );
      }
    }
  }

  void _scheduleRetry(
    int nextAttempt,
    int generation, {
    bool clearImage = false,
  }) {
    _retryTimer?.cancel();
    state = DesktopBackgroundState(
      imageProvider: clearImage ? null : state.imageProvider,
      loading: true,
      attempt: nextAttempt,
    );
    _retryTimer = Timer(_delayForAttempt(nextAttempt), () {
      if (_disposed || generation != _generation) return;
      unawaited(_runAttempt(nextAttempt, generation));
    });
  }

  Duration _delayForAttempt(int nextAttempt) {
    if (retryDelays.isEmpty) return Duration.zero;
    final index = (nextAttempt - 1).clamp(0, retryDelays.length - 1);
    return retryDelays[index];
  }

  void _cancelPending() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _cancelActiveTokens();
  }

  void _cancelActiveTokens() {
    for (final token in _activeTokens) {
      if (!token.isCancelled) {
        token.cancel('Desktop background request cancelled');
      }
    }
    _activeTokens.clear();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _cancelPending();
    super.dispose();
  }
}
