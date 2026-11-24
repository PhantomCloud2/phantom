import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/view/shared/widgets/app_scroll_behavior.dart';

void main() {
  group('Safe fling velocity trackers', () {
    testWidgets('raw IOSScrollViewFlingVelocityTracker throws on smaller timestamp',
        (tester) async {
      final tracker = MacOSScrollViewFlingVelocityTracker(
        PointerDeviceKind.trackpad,
      );
      tracker.addPosition(
        const Duration(hours: 301, minutes: 28, seconds: 10, microseconds: 87062),
        Offset.zero,
      );

      expect(
        () => tracker.addPosition(
          const Duration(
            hours: 301,
            minutes: 28,
            seconds: 10,
            microseconds: 28811,
          ),
          const Offset(-5.0, -38.0),
        ),
        throwsFlutterError,
      );
    });

    testWidgets(
      'SafeMacOSScrollViewFlingVelocityTracker clamps out-of-order timestamps',
      (tester) async {
        final tracker = SafeMacOSScrollViewFlingVelocityTracker(
          PointerDeviceKind.trackpad,
        );
        const tStart = Duration(
          hours: 301,
          minutes: 28,
          seconds: 10,
          microseconds: 87062,
        );
        const tEarlierUpdate = Duration(
          hours: 301,
          minutes: 28,
          seconds: 10,
          microseconds: 28811,
        );
        const tLaterUpdate = Duration(
          hours: 301,
          minutes: 28,
          seconds: 10,
          microseconds: 105000,
        );

        tracker.addPosition(tStart, Offset.zero);
        tracker.addPosition(tEarlierUpdate, const Offset(-5.0, -38.0));
        tracker.addPosition(tLaterUpdate, const Offset(-10.0, -80.0));

        final estimate = tracker.getVelocityEstimate();
        expect(estimate.duration, greaterThanOrEqualTo(Duration.zero));
        expect(estimate.pixelsPerSecond.dy, lessThanOrEqualTo(0));
      },
    );

    testWidgets(
      'SafeIOSScrollViewFlingVelocityTracker clamps out-of-order timestamps',
      (tester) async {
        final tracker = SafeIOSScrollViewFlingVelocityTracker(
          PointerDeviceKind.touch,
        );
        tracker.addPosition(const Duration(milliseconds: 200), Offset.zero);
        tracker.addPosition(
          const Duration(milliseconds: 150),
          const Offset(0, -24),
        );
        tracker.addPosition(
          const Duration(milliseconds: 220),
          const Offset(0, -48),
        );

        final estimate = tracker.getVelocityEstimate();
        expect(estimate.duration, greaterThanOrEqualTo(Duration.zero));
      },
    );
  });

  group('AppScrollBehavior', () {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
      testWidgets(
        'handles out-of-order PointerPanZoom timestamps on $platform',
        (tester) async {
          final controller = ScrollController();
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              scrollBehavior: const AppScrollBehavior(),
              home: Scaffold(
                body: ListView.builder(
                  controller: controller,
                  itemCount: 40,
                  itemBuilder: (_, index) => SizedBox(
                    height: 60,
                    child: Text('Item $index'),
                  ),
                ),
              ),
            ),
          );

          final center = tester.getCenter(find.byType(ListView));
          const pointer = 42;

          tester.binding.handlePointerEvent(
            PointerPanZoomStartEvent(
              pointer: pointer,
              position: center,
              timeStamp: const Duration(
                hours: 301,
                minutes: 28,
                seconds: 10,
                microseconds: 87062,
              ),
            ),
          );
          tester.binding.handlePointerEvent(
            PointerPanZoomUpdateEvent(
              pointer: pointer,
              position: center,
              pan: const Offset(-5.0, -38.0),
              panDelta: const Offset(-5.0, -38.0),
              timeStamp: const Duration(
                hours: 301,
                minutes: 28,
                seconds: 10,
                microseconds: 28811,
              ),
            ),
          );
          tester.binding.handlePointerEvent(
            PointerPanZoomUpdateEvent(
              pointer: pointer,
              position: center,
              pan: const Offset(-5.0, -90.0),
              panDelta: const Offset(0.0, -52.0),
              timeStamp: const Duration(
                hours: 301,
                minutes: 28,
                seconds: 10,
                microseconds: 105000,
              ),
            ),
          );
          tester.binding.handlePointerEvent(
            PointerPanZoomEndEvent(
              pointer: pointer,
              position: center,
              timeStamp: const Duration(
                hours: 301,
                minutes: 28,
                seconds: 10,
                microseconds: 120000,
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(controller.offset, greaterThan(0));
        },
      );
    }
  });
}
