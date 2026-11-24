import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/checkin.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/view/nano/pages/daily_checkin/index.dart';

class _FakePreferences implements Preferences {
  final Map<String, dynamic> _storage = {};

  @override
  T read<T>(String key, T fallback) => (_storage[key] as T?) ?? fallback;

  @override
  Future<void> write<T>(String key, T value) async {
    _storage[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _storage.remove(key);
  }
}

class _FakeCheckinController extends ResourceController<CheckStatus>
    implements CheckinController {
  _FakeCheckinController(CheckStatus initial)
      : super(() async => initial) {
    state = ResourceState(data: initial, loading: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<CheckStatus> refresh() async => state.data!;

  @override
  Future<CheckIn> checkIn() async {
    final updated = CheckStatus(
      canCheckin: false,
      checkinDays: (state.data?.checkinDays ?? 0) + 1,
      lastCheckinAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      nextRewardGb: 1.5,
      nextRewardTraffic: '1.5GB',
      checkinTraffic: '1GB',
      totalTraffic: '1GB',
    );
    state = ResourceState(data: updated, loading: false);
    return CheckIn(
      checkinDays: updated.checkinDays,
      rewardTraffic: '1GB',
      totalTraffic: '1GB',
      checkinTraffic: '1GB',
      message: t.checkIn.checkInSuccess(traffic: '1GB'),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('NanoDailyCheckinPage Tests', () {
    testWidgets('renders all HTML aligned sections accurately in mobile view', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final fakeStatus = CheckStatus(
        canCheckin: true,
        checkinDays: 0,
        lastCheckinAt: 0,
        nextRewardGb: 1,
        nextRewardTraffic: '1GB',
      );

      final fakePrefs = _FakePreferences();
      final fakeController = _FakeCheckinController(fakeStatus);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            checkinControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: const MaterialApp(
            home: NanoDailyCheckinPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Header checks
      expect(find.text('每日签到'), findsOneWidget);
      expect(find.text('已领取流量'), findsOneWidget);
      expect(find.text('MB'), findsOneWidget);

      // 2. Main card checks & width verification against rewards section
      expect(find.text('签到'), findsOneWidget);
      expect(find.text('领 1GB 流量'), findsOneWidget);

      final mainCardFinder = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(28),
      );
      final rewardsCardFinder = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == Colors.white &&
            (w.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(24),
      );
      expect(mainCardFinder, findsOneWidget);
      expect(rewardsCardFinder, findsOneWidget);
      final mainCardWidth = tester.getSize(mainCardFinder).width;
      final rewardsCardWidth = tester.getSize(rewardsCardFinder).width;
      expect(mainCardWidth, equals(390 - 32)); // 358px on a 390px mobile screen
      expect(mainCardWidth, equals(rewardsCardWidth));

      // 3. Rewards section checks
      expect(find.text('连续签到奖励'), findsOneWidget);
      expect(find.text('本轮 0/7'), findsOneWidget);
      expect(find.text('第1天'), findsOneWidget);
      expect(find.text('1GB'), findsOneWidget); // 第 1 天（今天）
      expect(find.text('1.5GB'), findsOneWidget);
      expect(find.text('2GB'), findsOneWidget);
      expect(find.text('2.5GB'), findsOneWidget);
      expect(find.text('3GB'), findsOneWidget);
      expect(find.text('4GB'), findsOneWidget);
      expect(find.text('今天'), findsOneWidget);
      expect(find.text('第7天 · 大礼包'), findsOneWidget);
      expect(find.text('10 GB'), findsOneWidget);

      // Verify CSS Grid 4-column geometric alignment between Row 1 and Row 2
      final day1Finder = find.ancestor(of: find.text('第1天'), matching: find.byType(Stack)).first;
      final day2Finder = find.ancestor(of: find.text('第2天'), matching: find.byType(Stack)).first;
      final day3Finder = find.ancestor(of: find.text('第3天'), matching: find.byType(Stack)).first;
      final day4Finder = find.ancestor(of: find.text('第4天'), matching: find.byType(Stack)).first;
      final day5Finder = find.ancestor(of: find.text('第5天'), matching: find.byType(Stack)).first;
      final day6Finder = find.ancestor(of: find.text('第6天'), matching: find.byType(Stack)).first;
      final day7Finder = find.ancestor(of: find.text('第7天 · 大礼包'), matching: find.byType(Stack)).first;

      // Col 1 alignment: Day 1 & Day 5
      expect(tester.getTopLeft(day5Finder).dx, equals(tester.getTopLeft(day1Finder).dx));
      expect(tester.getSize(day5Finder).width, equals(tester.getSize(day1Finder).width));

      // Col 2 alignment: Day 2 & Day 6
      expect(tester.getTopLeft(day6Finder).dx, equals(tester.getTopLeft(day2Finder).dx));
      expect(tester.getSize(day6Finder).width, equals(tester.getSize(day2Finder).width));

      // Col 3 & 4 alignment: Day 7 strictly spans Column 3 and Column 4
      expect(tester.getTopLeft(day7Finder).dx, equals(tester.getTopLeft(day3Finder).dx));
      expect(tester.getTopRight(day7Finder).dx, equals(tester.getTopRight(day4Finder).dx));
      expect(tester.getSize(day7Finder).width, closeTo(tester.getSize(day3Finder).width * 2 + 9.0, 0.01));

      // 4. Stats checks
      expect(find.text('连续签到'), findsOneWidget);
      expect(find.text('累计签到'), findsOneWidget);

      // 5. Rule check
      expect(find.text(t.checkIn.rules), findsOneWidget);
    });

    testWidgets('renders without any RenderFlex overflow on intermediate and narrow widths', (tester) async {
      final fakeStatus = CheckStatus(
        canCheckin: true,
        checkinDays: 0,
        lastCheckinAt: 0,
        nextRewardGb: 1,
        nextRewardTraffic: '1GB',
      );
      final fakePrefs = _FakePreferences();
      final fakeController = _FakeCheckinController(fakeStatus);

      final testSizes = [
        const Size(320, 568), // Ultra-narrow phone (iPhone SE 1st gen)
        const Size(375, 667), // Standard iPhone SE
        const Size(600, 800), // Intermediate desktop width where overflow previously occurred
        const Size(720, 900), // Narrow desktop window
        const Size(780, 900), // Just above two-column threshold
      ];

      for (final size in testSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(fakePrefs),
              checkinControllerProvider.overrideWith((ref) => fakeController),
            ],
            child: const MaterialApp(
              home: NanoDailyCheckinPage(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Verify widgets render cleanly without throwing RenderFlex overflow errors
        expect(tester.takeException(), isNull);
        expect(find.text('每日签到'), findsOneWidget);
        expect(find.text('连续签到奖励'), findsOneWidget);
      }

      tester.view.resetPhysicalSize();
    });

    testWidgets('check-in action successfully updates UI to signed state and triggers toast', (tester) async {
      final fakeStatus = CheckStatus(
        canCheckin: true,
        checkinDays: 0,
        lastCheckinAt: 0,
        nextRewardGb: 1,
        nextRewardTraffic: '1GB',
      );

      final fakePrefs = _FakePreferences();
      final fakeController = _FakeCheckinController(fakeStatus);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            checkinControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: const MaterialApp(
            home: NanoDailyCheckinPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Tap check-in
      await tester.tap(find.text('签到'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify signed state
      expect(find.text('已签到'), findsOneWidget);
      expect(find.text('明天再来'), findsOneWidget);

      // Verify toast
      expect(find.text('签到成功，获得 1GB 流量'), findsOneWidget);

      // 已领取流量 1GB = 1024MB，等待数字滚动动画结束后顶部自适应切换为 GB
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1'), findsWidgets);
      expect(find.text('GB'), findsOneWidget);
    });

    Future<void> pumpUnsigned(
      WidgetTester tester, {
      required int streak,
      required String nextTraffic,
      required double nextGb,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final status = CheckStatus(
        canCheckin: true,
        checkinDays: streak,
        lastCheckinAt: yesterday.millisecondsSinceEpoch ~/ 1000,
        nextRewardGb: nextGb,
        nextRewardTraffic: nextTraffic,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('checkin-$streak'),
          overrides: [
            preferencesProvider.overrideWithValue(_FakePreferences()),
            checkinControllerProvider
                .overrideWith((ref) => _FakeCheckinController(status)),
          ],
          child: const MaterialApp(home: NanoDailyCheckinPage()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('7-day reward cycle highlights day 2, day 7, and wraps after day 7', (tester) async {
      final cases = [
        (streak: 1, nextTraffic: '1.5GB', nextGb: 1.5, roundLabel: '本轮 1/7', cta: '领 1.5GB 流量'),
        (streak: 6, nextTraffic: '10GB', nextGb: 10.0, roundLabel: '本轮 6/7', cta: '领 10GB 流量'),
        (streak: 7, nextTraffic: '1GB', nextGb: 1.0, roundLabel: '本轮 0/7', cta: '领 1GB 流量'),
      ];

      for (final c in cases) {
        await pumpUnsigned(
          tester,
          streak: c.streak,
          nextTraffic: c.nextTraffic,
          nextGb: c.nextGb,
        );
        expect(find.text(c.roundLabel), findsOneWidget);
        expect(find.text(c.cta), findsOneWidget);
        if (c.streak == 1) {
          expect(find.text('10 GB'), findsOneWidget);
        }
      }
    });

    testWidgets('renders all sections and performs check-in accurately in English locale', (tester) async {
      await LocaleSettings.setLocale(AppLocale.en);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() async {
        tester.view.resetPhysicalSize();
        await LocaleSettings.setLocale(AppLocale.zhCn);
      });

      final fakeStatus = CheckStatus(
        canCheckin: true,
        checkinDays: 0,
        lastCheckinAt: 0,
        nextRewardGb: 1,
        nextRewardTraffic: '1GB',
      );

      final fakePrefs = _FakePreferences();
      final fakeController = _FakeCheckinController(fakeStatus);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            checkinControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: const MaterialApp(
            home: NanoDailyCheckinPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Header checks in English
      expect(find.text('Daily Check-in'), findsOneWidget);
      expect(find.text('Traffic Claimed'), findsOneWidget);

      // 2. Main card checks
      expect(find.text('Check In'), findsOneWidget);
      expect(find.text('Claim 1GB Traffic'), findsOneWidget);

      // 3. Rewards section checks
      expect(find.text('Streak Rewards'), findsOneWidget);
      expect(find.text('Round 0/7'), findsOneWidget);
      expect(find.text('Day 1'), findsOneWidget);
      expect(find.text('1GB'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Day 7 · Gift Pack'), findsOneWidget);
      expect(find.text('10 GB'), findsOneWidget);

      // 4. Stats checks
      expect(find.text('Streak'), findsOneWidget);
      expect(find.text('Total Check-ins'), findsOneWidget);
      expect(find.text('days'), findsNWidgets(2));

      // 5. Rule check in English
      expect(find.text(t.checkIn.rules), findsOneWidget);

      // 6. Tap check-in in English
      await tester.tap(find.text('Check In'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify signed state in English
      expect(find.text('Checked In'), findsOneWidget);
      expect(find.text('Come Back Tomorrow'), findsOneWidget);

      // Verify toast in English
      expect(find.text('Check-in successful! Received 1GB traffic'), findsOneWidget);

      // 7. Verify already checked in toast on repeated tap
      await tester.tap(find.text('Checked In'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Already checked in today'), findsOneWidget);
    });

    testWidgets('displays claimed traffic from checkin_traffic field accurately and updates on check-in', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final fakeStatus = CheckStatus(
        canCheckin: true,
        checkinDays: 2,
        lastCheckinAt: 0,
        nextRewardGb: 2,
        nextRewardTraffic: '2GB',
        checkinTraffic: '2.5GB',
      );

      final fakePrefs = _FakePreferences();
      final fakeController = _FakeCheckinController(fakeStatus);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            checkinControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: const MaterialApp(
            home: NanoDailyCheckinPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Header should display 2.5 and GB from checkinTraffic
      expect(find.text('2.5'), findsOneWidget);
      expect(find.text('GB'), findsWidgets);
    });

    testWidgets('triggers confetti animation on check-in and paints correctly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final fakeStatus = CheckStatus(
        canCheckin: true,
        checkinDays: 0,
        lastCheckinAt: 0,
        nextRewardGb: 1,
        nextRewardTraffic: '1GB',
      );

      final fakePrefs = _FakePreferences();
      final fakeController = _FakeCheckinController(fakeStatus);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            checkinControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: const MaterialApp(
            home: NanoDailyCheckinPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final checkinButton = find.text('签到');
      expect(checkinButton, findsOneWidget);
      await tester.tap(checkinButton);
      await tester.pump();

      // Confetti animation is now running across its 1600ms duration
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(CustomPaint), findsWidgets);

      // Advance through animation finish
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
