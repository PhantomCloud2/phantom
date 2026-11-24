import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/nano/widgets/nano_delay_widgets.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/view/shared/presentation/ui_utils.dart';
import 'package:phantom/view/shared/widgets/node_delay_badge.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('fakeDelay tests', () {
    test('strictly monotonic non-decreasing for all inputs 1..5000 (0 inversions)', () {
      int prev = fakeDelay(1);
      int inversions = 0;
      for (int r = 2; r <= maxDelay; r++) {
        final current = fakeDelay(r);
        if (current < prev) {
          inversions++;
        }
        prev = current;
      }
      expect(inversions, 0, reason: 'There must be zero inversions in delay mapping');
    });

    test('all mapped values in 1..5000 strictly stay in [6, 120]', () {
      expect(fakeDelay(1), 6);
      expect(fakeDelay(maxDelay), 120);

      for (int r = 1; r <= maxDelay; r++) {
        final mapped = fakeDelay(r);
        expect(mapped >= 6 && mapped <= 120, isTrue,
            reason: 'Delay for $r ($mapped) must be within [6, 120]');
      }
    });

    test('APAC typical latencies <= 200ms are strictly compressed within 20ms', () {
      for (int r = 1; r <= 200; r++) {
        expect(fakeDelay(r) <= 20, isTrue,
            reason: 'APAC latency $r ms (${fakeDelay(r)} ms) must be within 20ms');
      }
    });

    test('sample check values match expected squared logarithmic compression curve', () {
      expect(fakeDelay(10), 6);
      expect(fakeDelay(32), 7);
      expect(fakeDelay(100), 12);
      expect(fakeDelay(200), 20);
      expect(fakeDelay(300), 26);
      expect(fakeDelay(500), 37);
      expect(fakeDelay(800), 49);
      expect(fakeDelay(1000), 56);
      expect(fakeDelay(1500), 69);
      expect(fakeDelay(2000), 80);
      expect(fakeDelay(2500), 89);
      expect(fakeDelay(3000), 96);
      expect(fakeDelay(4000), 109);
      expect(fakeDelay(5000), 120);
    });

    test('timeout and boundary inputs are preserved and detected correctly', () {
      expect(isDelayTimeout(0), isTrue);
      expect(isDelayTimeout(-1), isTrue);
      expect(isDelayTimeout(-999), isTrue);
      expect(isDelayTimeout(5001), isTrue);
      expect(isDelayTimeout(15000), isTrue);

      expect(isDelayTimeout(1), isFalse);
      expect(isDelayTimeout(5000), isFalse);

      expect(fakeDelay(0), 0);
      expect(fakeDelay(-10), -10);
      expect(fakeDelay(5001), 5001);
      expect(fakeDelay(15000), 15000);
    });

    test('getDelayLevel matches 80/100/120 user specification boundaries', () {
      expect(getDelayLevel(0), DelayLevel.timeout);
      expect(getDelayLevel(-1), DelayLevel.timeout);
      expect(getDelayLevel(5001), DelayLevel.timeout);

      // 80 以内绿 (<= 80, 对应真实延时 <= 2035ms)
      expect(getDelayLevel(10), DelayLevel.good);
      expect(getDelayLevel(200), DelayLevel.good);
      expect(getDelayLevel(500), DelayLevel.good);
      expect(getDelayLevel(1000), DelayLevel.good);
      expect(getDelayLevel(2000), DelayLevel.good);
      expect(getDelayLevel(2035), DelayLevel.good);

      // 80-100 黄 (81 ~ 100, 对应真实延时 2036 ~ 3290ms)
      expect(getDelayLevel(2036), DelayLevel.medium);
      expect(getDelayLevel(2500), DelayLevel.medium);
      expect(getDelayLevel(3000), DelayLevel.medium);
      expect(getDelayLevel(3290), DelayLevel.medium);

      // 100-120 红 (101 ~ 120, 对应真实延时 3291 ~ 5000ms)
      expect(getDelayLevel(3291), DelayLevel.slow);
      expect(getDelayLevel(4000), DelayLevel.slow);
      expect(getDelayLevel(5000), DelayLevel.slow);
    });

    test('getDelayColor and getDelayText are consistent with DelayLevel', () {
      expect(getDelayColor(100), Colors.green);
      expect(getDelayColor(2500), Colors.orange);
      expect(getDelayColor(4000), Colors.red);
      expect(getDelayColor(0), Colors.red);
      expect(getDelayColor(6000), Colors.red);

      expect(getDelayColorForLevel(DelayLevel.good), Colors.green);
      expect(getDelayColorForLevel(DelayLevel.medium), Colors.orange);
      expect(getDelayColorForLevel(DelayLevel.slow), Colors.red);
      expect(getDelayColorForLevel(DelayLevel.timeout), Colors.red);

      expect(getDelayText(32), '7 ms');
      expect(getDelayText(200), '20 ms');
      expect(getDelayText(0), t.nodes.timeout);
      expect(getDelayText(5001), t.nodes.timeout);
    });

    test('resolveDelay and delayLevelFromMapped match single-pass semantics', () {
      expect(delayLevelFromMapped(80), DelayLevel.good);
      expect(delayLevelFromMapped(81), DelayLevel.medium);
      expect(delayLevelFromMapped(100), DelayLevel.medium);
      expect(delayLevelFromMapped(101), DelayLevel.slow);
      expect(delayLevelFromMapped(120), DelayLevel.slow);
      expect(delayLevelFromMapped(121), DelayLevel.timeout);
      expect(delayLevelFromMapped(0), DelayLevel.timeout);

      final good = resolveDelay(32);
      expect(good.isTimeout, isFalse);
      expect(good.displayDelay, 7);
      expect(good.level, DelayLevel.good);
      expect(formatDelayText(good), '7 ms');

      final medium = resolveDelay(2500);
      expect(medium.isTimeout, isFalse);
      expect(medium.displayDelay, 89);
      expect(medium.level, DelayLevel.medium);
      expect(formatDelayText(medium), '89 ms');

      final slow = resolveDelay(4000);
      expect(slow.isTimeout, isFalse);
      expect(slow.displayDelay, 109);
      expect(slow.level, DelayLevel.slow);
      expect(formatDelayText(slow), '109 ms');

      final timeoutZero = resolveDelay(0);
      expect(timeoutZero.isTimeout, isTrue);
      expect(timeoutZero.displayDelay, 0);
      expect(timeoutZero.level, DelayLevel.timeout);
      expect(formatDelayText(timeoutZero), t.nodes.timeout);

      final timeoutHigh = resolveDelay(5500);
      expect(timeoutHigh.isTimeout, isTrue);
      expect(timeoutHigh.displayDelay, 5500);
      expect(timeoutHigh.level, DelayLevel.timeout);
      expect(formatDelayText(timeoutHigh), t.nodes.timeout);
    });
  });

  group('Delay UI widgets tests', () {
    testWidgets('Phantom NodeDelayBadge renders mapped latency and timeout state',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                NodeDelayBadge(delay: 32),
                NodeDelayBadge(delay: 2500),
                NodeDelayBadge(delay: 5500),
              ],
            ),
          ),
        ),
      );

      expect(find.text('7 ms'), findsOneWidget);
      expect(find.text('89 ms'), findsOneWidget);
      expect(find.text(t.nodes.timeout), findsOneWidget);
      expect(find.byIcon(Icons.signal_wifi_4_bar), findsOneWidget);
      expect(find.byIcon(Icons.network_wifi_3_bar), findsOneWidget);
      expect(find.byIcon(Icons.signal_wifi_off), findsOneWidget);
    });

    testWidgets('NanoLatencyBadge supports split and combined unit layouts',
        (tester) async {
      final goodInfo = resolveDelay(32);
      final timeoutInfo = resolveDelay(5500);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const NanoSignalBars(level: DelayLevel.good),
                NanoLatencyBadge(info: goodInfo),
                NanoLatencyBadge(info: goodInfo, splitUnit: false),
                NanoLatencyBadge(info: timeoutInfo),
              ],
            ),
          ),
        ),
      );

      expect(find.text('7'), findsOneWidget);
      expect(find.text('ms'), findsOneWidget);
      expect(find.text('7 ms'), findsOneWidget);
      expect(find.text(t.nodes.timeout), findsOneWidget);
    });
  });
}
