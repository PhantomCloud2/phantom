import 'package:flutter/foundation.dart';

/// Mutable owner of immutable snapshots. Disposal invalidates in-flight work.
abstract class StateController<T> extends ChangeNotifier {
  StateController(this._state);
  T _state;
  T get state => _state;
  bool _disposed = false;
  bool get isDisposed => _disposed;
  set state(T value) {
    if (_disposed) return;
    _state = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
