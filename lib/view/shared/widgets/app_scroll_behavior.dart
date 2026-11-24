import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Ensures position timestamps passed to [IOSScrollViewFlingVelocityTracker]
/// are monotonically non-decreasing.
///
/// On macOS/iOS, trackpad pan-zoom or scroll events (e.g. a synthesized
/// [PointerPanZoomStartEvent] followed by a [PointerPanZoomUpdateEvent] whose
/// hardware timestamp is slightly earlier) can arrive out of chronological order,
/// triggering a [FlutterError] assertion in
/// [IOSScrollViewFlingVelocityTracker.addPosition] and negative `dt` values.
mixin _MonotonicTimestampTrackerMixin on IOSScrollViewFlingVelocityTracker {
  Duration? _lastTimestamp;

  @override
  void addPosition(Duration time, Offset position) {
    final safeTime =
        _lastTimestamp != null && time < _lastTimestamp! ? _lastTimestamp! : time;
    _lastTimestamp = safeTime;
    super.addPosition(safeTime, position);
  }
}

/// An [IOSScrollViewFlingVelocityTracker] that clamps out-of-order timestamps.
class SafeIOSScrollViewFlingVelocityTracker
    extends IOSScrollViewFlingVelocityTracker
    with _MonotonicTimestampTrackerMixin {
  SafeIOSScrollViewFlingVelocityTracker(super.kind);
}

/// A [MacOSScrollViewFlingVelocityTracker] that clamps out-of-order timestamps.
class SafeMacOSScrollViewFlingVelocityTracker
    extends MacOSScrollViewFlingVelocityTracker
    with _MonotonicTimestampTrackerMixin {
  SafeMacOSScrollViewFlingVelocityTracker(super.kind);
}

/// Application-wide [MaterialScrollBehavior] that guards iOS/macOS fling
/// velocity trackers against non-monotonic pointer event timestamps.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  GestureVelocityTrackerBuilder velocityTrackerBuilder(BuildContext context) {
    switch (getPlatform(context)) {
      case TargetPlatform.iOS:
        return (PointerEvent event) =>
            SafeIOSScrollViewFlingVelocityTracker(event.kind);
      case TargetPlatform.macOS:
        return (PointerEvent event) =>
            SafeMacOSScrollViewFlingVelocityTracker(event.kind);
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return super.velocityTrackerBuilder(context);
    }
  }
}
