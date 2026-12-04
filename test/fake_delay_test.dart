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

  group('resolveDelay & delay mapping tests', () {
    test(
      'maps 1..5000 monotonically into [6, 120] and compresses <=200ms within 20ms',
      () {
        expect(resolveDelay(1).displayDelay, 6);
        expect(resolveDelay(maxDelay).displayDelay, 120);

        int prev = resolveDelay(1).displayDelay;
        for (int r = 1; r <= maxDelay; r++) {
          final info = resolveDelay(r);
          expect(info.isTimeout, isFalse);
          expect(
            info.displayDelay >= 6 && info.displayDelay <= 120,
            isTrue,
            reason:
                'Delay for $r (${info.displayDelay}) must be within [6, 120]',
          );
          if (r > 1) {
            expect(
              info.displayDelay >= prev,
              isTrue,
              reason:
                  'There must be zero inversions at $r (${info.displayDelay} < $prev)',
            );
          }
          if (r <= 200) {
            expect(
              info.displayDelay <= 20,
              isTrue,
              reason:
                  'APAC latency $r ms (${info.displayDelay} ms) must be within 20ms',
            );
          }
          prev = info.displayDelay;
        }
      },
    );

    test(
      'sample check values match expected squared logarithmic compression curve',
      () {
        expect(resolveDelay(10).displayDelay, 6);
        expect(resolveDelay(32).displayDelay, 7);
        expect(resolveDelay(100).displayDelay, 12);
        expect(resolveDelay(200).displayDelay, 20);
        expect(resolveDelay(300).displayDelay, 26);
        expect(resolveDelay(500).displayDelay, 37);
        expect(resolveDelay(800).displayDelay, 49);
        expect(resolveDelay(1000).displayDelay, 56);
        expect(resolveDelay(1500).displayDelay, 69);
        expect(resolveDelay(2000).displayDelay, 80);
        expect(resolveDelay(2500).displayDelay, 89);
        expect(resolveDelay(3000).displayDelay, 96);
        expect(resolveDelay(4000).displayDelay, 109);
        expect(resolveDelay(5000).displayDelay, 120);
      },
    );

    test('timeout and boundary inputs are preserved and detected correctly', () {
      expect(isDelayTimeout(0), isTrue);
      expect(isDelayTimeout(-1), isTrue);
      expect(isDelayTimeout(-999), isTrue);
      expect(isDelayTimeout(5001), isTrue);
      expect(isDelayTimeout(15000), isTrue);

      expect(isDelayTimeout(1), isFalse);
      expect(isDelayTimeout(5000), isFalse);

      expect(resolveDelay(0).displayDelay, 0);
      expect(resolveDelay(-10).displayDelay, -10);
      expect(resolveDelay(5001).displayDelay, 5001);
      expect(resolveDelay(15000).displayDelay, 15000);
    });

    test('resolveDelay matches 80/100/120 user specification boundaries', () {
      expect(resolveDelay(0).level, DelayLevel.timeout);
      expect(resolveDelay(-1).level, DelayLevel.timeout);
      expect(resolveDelay(5001).level, DelayLevel.timeout);

      // 80 以内绿 (<= 80, 对应真实延时 <= 2035ms)
      expect(resolveDelay(10).level, DelayLevel.good);
      expect(resolveDelay(200).level, DelayLevel.good);
      expect(resolveDelay(500).level, DelayLevel.good);
      expect(resolveDelay(1000).level, DelayLevel.good);
      expect(resolveDelay(2000).level, DelayLevel.good);
      expect(resolveDelay(2035).level, DelayLevel.good);

      // 80-100 黄 (81 ~ 100, 对应真实延时 2036 ~ 3290ms)
      expect(resolveDelay(2036).level, DelayLevel.medium);
      expect(resolveDelay(2500).level, DelayLevel.medium);
      expect(resolveDelay(3000).level, DelayLevel.medium);
      expect(resolveDelay(3290).level, DelayLevel.medium);

      // 100-120 红 (101 ~ 120, 对应真实延时 3291 ~ 5000ms)
      expect(resolveDelay(3291).level, DelayLevel.slow);
      expect(resolveDelay(4000).level, DelayLevel.slow);
      expect(resolveDelay(5000).level, DelayLevel.slow);
    });

    test('getDelayColorForLevel is consistent with DelayLevel', () {
      expect(getDelayColorForLevel(DelayLevel.good), Colors.green);
      expect(getDelayColorForLevel(DelayLevel.medium), Colors.orange);
      expect(getDelayColorForLevel(DelayLevel.slow), Colors.red);
      expect(getDelayColorForLevel(DelayLevel.timeout), Colors.red);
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
