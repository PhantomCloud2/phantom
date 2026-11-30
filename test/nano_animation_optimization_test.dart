import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';
import 'package:phantom/view/shared/widgets/app_ticker_lifecycle_gate.dart';

class _ClockHarness extends StatefulWidget {
  final int targetFps;
  final void Function(double value) onEmit;

  const _ClockHarness({required this.targetFps, required this.onEmit});

  @override
  State<_ClockHarness> createState() => _ClockHarnessState();
}

class _ClockHarnessState extends State<_ClockHarness> {
  late final NanoThrottledClock _clock;

  @override
  void initState() {
    super.initState();
    _clock = NanoThrottledClock(targetFps: widget.targetFps);
    _clock.listenable.addListener(_handleEmit);
    _clock.start();
  }

  void _handleEmit() => widget.onEmit(_clock.value);

  @override
  void dispose() {
    _clock.listenable.removeListener(_handleEmit);
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  group('Nano animation & lifecycle optimizations', () {
    testWidgets(
        'NanoThrottledClock emits at ~20fps via shared Timer and cancels cleanly on unmount',
        (tester) async {
      final emissions = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          home: _ClockHarness(targetFps: 20, onEmit: emissions.add),
        ),
      );
      expect(NanoAmbientClock.instance.isRunning, isTrue);

      // Simulate 1 second at 50ms steps (20Hz)
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(emissions.length, greaterThanOrEqualTo(15));
      expect(emissions.length, lessThanOrEqualTo(25));

      // Unmount must stop shared timer so no pending timers remain
      await tester.pumpWidget(const SizedBox.shrink());
      expect(NanoAmbientClock.instance.isRunning, isFalse);
    });

    testWidgets(
        'AppTickerLifecycleGate disables TickerMode and NanoAmbientClock when hidden/paused and restores on resumed',
        (tester) async {
      bool? tickerEnabled;

      await tester.pumpWidget(
        MaterialApp(
          home: AppTickerLifecycleGate(
            child: Builder(
              builder: (context) {
                tickerEnabled = TickerMode.valuesOf(context).enabled;
                return _ClockHarness(targetFps: 20, onEmit: (_) {});
              },
            ),
          ),
        ),
      );

      expect(tickerEnabled, isTrue);
      expect(NanoAmbientClock.instance.isRunning, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(tickerEnabled, isFalse);
      expect(NanoAmbientClock.instance.isRunning, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(tickerEnabled, isFalse);
      expect(NanoAmbientClock.instance.isRunning, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tickerEnabled, isTrue);
      expect(NanoAmbientClock.instance.isRunning, isTrue);
    });
  });
}
