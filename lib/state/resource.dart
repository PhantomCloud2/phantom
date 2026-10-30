import 'dart:async';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/core/errors/app_exception.dart';

class ResourceState<T> {
  final T? data;
  final bool loading, busy;
  final Object? error;
  const ResourceState({
    this.data,
    this.loading = false,
    this.busy = false,
    this.error,
  });
}

/// A shared request owner, independent of Widget lifetime and presentation.
class ResourceController<T> extends StateController<ResourceState<T>> {
  final Future<T> Function() load;
  Future<T>? _request;
  ResourceController(this.load) : super(ResourceState<T>());
  Future<T> refresh() =>
      _request ??= _refresh().whenComplete(() => _request = null);
  Future<T> _refresh() async {
    if (isDisposed) {
      throw const OperationException(FailureKind.cancelled);
    }
    state = ResourceState(data: state.data, loading: true, busy: state.busy);
    try {
      final result = await load();
      state = ResourceState(data: result, busy: state.busy);
      return result;
    } catch (error) {
      state = ResourceState(data: state.data, busy: state.busy, error: error);
      rethrow;
    }
  }

  Future<R> perform<R>(Future<R> Function() action) async {
    if (isDisposed) {
      throw const OperationException(FailureKind.cancelled);
    }
    if (state.busy) throw const OperationException(FailureKind.busy);
    state = ResourceState(data: state.data, loading: state.loading, busy: true);
    try {
      return await action();
    } catch (error) {
      state = ResourceState(
        data: state.data,
        loading: state.loading,
        busy: true,
        error: error,
      );
      rethrow;
    } finally {
      state = ResourceState(
        data: state.data,
        loading: state.loading,
        error: state.error,
      );
    }
  }

  Future<void> refreshAfterAction() async {
    try {
      await _request;
    } catch (_) {
      /* Retry the latest state after mutation. */
    }
    if (isDisposed) return;
    try {
      await refresh();
    } catch (_) {
      // The mutation already succeeded. Keep the refresh error in state so the
      // UI can retry reading data without submitting the mutation again.
    }
  }
}

/// Schedules the next request only after the previous one has settled.
class PollingResource<T> extends ResourceController<T> {
  final bool Function(T) shouldPoll;
  final Duration interval;
  Timer? _timer;
  bool _polling = false;
  PollingResource(
    super.load, {
    required this.shouldPoll,
    this.interval = const Duration(seconds: 3),
  });
  void startPolling() {
    if (_polling || isDisposed) return;
    _polling = true;
    unawaited(_tick());
  }

  Future<void> _tick() async {
    try {
      await refresh();
    } catch (_) {
      /* Error is available in state; retry serially. */
    }
    if (isDisposed || !_polling) return;
    final data = state.data;
    if (data != null && !shouldPoll(data)) {
      _polling = false;
      return;
    }
    _timer = Timer(interval, _tick);
  }

  @override
  void dispose() {
    _polling = false;
    _timer?.cancel();
    super.dispose();
  }
}
