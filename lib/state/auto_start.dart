import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:phantom/services/auto_start_service.dart';
import 'package:phantom/state/lifecycle.dart';

class AutoStartState {
  final bool enabled;
  final bool loading;
  final bool updating;

  const AutoStartState({
    this.enabled = false,
    this.loading = false,
    this.updating = false,
  });

  bool get busy => loading || updating;

  AutoStartState copyWith({
    bool? enabled,
    bool? loading,
    bool? updating,
  }) => AutoStartState(
    enabled: enabled ?? this.enabled,
    loading: loading ?? this.loading,
    updating: updating ?? this.updating,
  );
}

/// 管理桌面端开机启动状态与系统启动项同步。
class AutoStartController extends StateController<AutoStartState> {
  final AutoStartService service;
  Future<void>? _loadFuture;

  AutoStartController(this.service, {bool autoLoad = true})
    : super(AutoStartState(loading: autoLoad)) {
    if (autoLoad) {
      unawaited(load());
    }
  }

  Future<void> load() {
    return _loadFuture ??= _performLoad().whenComplete(() {
      _loadFuture = null;
    });
  }

  Future<void> _performLoad() async {
    if (!state.loading) {
      state = state.copyWith(loading: true);
    }
    try {
      final enabled = await service.isEnabled();
      state = AutoStartState(enabled: enabled);
      if (enabled) {
        try {
          await service.syncIfEnabled();
        } catch (e) {
          debugPrint('AutoStartController syncIfEnabled failed: $e');
        }
      }
    } catch (e) {
      debugPrint('AutoStartController load failed: $e');
      state = state.copyWith(loading: false);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (_loadFuture != null) {
      await _loadFuture;
    }
    if (state.updating || state.enabled == enabled) return;
    final previous = state.enabled;
    state = state.copyWith(enabled: enabled, updating: true);
    try {
      await service.setEnabled(enabled);
      final verified = await service.isEnabled();
      state = AutoStartState(enabled: verified);
    } catch (e) {
      state = AutoStartState(enabled: previous);
      rethrow;
    }
  }
}
