import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/checkin.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/view/nano/pages/daily_checkin/index.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

import 'support/fakes.dart';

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

  group('NanoDailyCheckinPage Tests', () {
    Future<void> pumpCheckinPage(
      WidgetTester tester, {
      required CheckStatus status,
      Size size = const Size(390, 844),
      EdgeInsets padding = EdgeInsets.zero,
      Key? key,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          key: key,
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            checkinControllerProvider
                .overrideWith((ref) => _FakeCheckinController(status)),
          ],
          child: MaterialApp(
            home: padding == EdgeInsets.zero
                ? const NanoDailyCheckinPage()
                : MediaQuery(
                    data: MediaQueryData(size: size, padding: padding),
                    child: const NanoDailyCheckinPage(),
                  ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('renders all HTML aligned sections accurately in mobile view', (tester) async {
      await pumpCheckinPage(
        tester,
        status: CheckStatus(
          canCheckin: true,
          checkinDays: 0,
          lastCheckinAt: 0,
          nextRewardGb: 1,
          nextRewardTraffic: '1GB',
        ),
      );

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

    testWidgets('renders without overflow across narrow/intermediate widths and uses 2-column layout with landscape SafeArea at 640px', (tester) async {
      final status = CheckStatus(
        canCheckin: true,
        checkinDays: 0,
        lastCheckinAt: 0,
        nextRewardGb: 1,
        nextRewardTraffic: '1GB',
      );

      final testConfigs = [
        (size: const Size(320, 568), padding: EdgeInsets.zero, expectTwoCol: false),
        (size: const Size(560, 460), padding: EdgeInsets.zero, expectTwoCol: false),
        (size: const Size(600, 800), padding: EdgeInsets.zero, expectTwoCol: false),
        (
          size: const Size(640, 412),
          padding: const EdgeInsets.only(right: 36, bottom: 20),
          expectTwoCol: true,
        ),
        (size: const Size(640, 518), padding: EdgeInsets.zero, expectTwoCol: true),
        (size: const Size(780, 900), padding: EdgeInsets.zero, expectTwoCol: true),
        (size: const Size(860, 660), padding: EdgeInsets.zero, expectTwoCol: true),
      ];

      for (final c in testConfigs) {
        await pumpCheckinPage(
          tester,
          key: ValueKey('checkin-layout-${c.size.width}x${c.size.height}'),
          status: status,
          size: c.size,
          padding: c.padding,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('每日签到'), findsOneWidget);
        expect(find.text('连续签到奖励'), findsOneWidget);
        if (c.expectTwoCol) {
          final checkinRect = tester.getRect(find.text('签到'));
          final rewardsRect = tester.getRect(find.text('连续签到奖励'));
          expect(rewardsRect.left, greaterThan(checkinRect.right));
        }
      }
    });

    testWidgets('check-in action successfully updates UI to signed state and triggers toast', (tester) async {
      await pumpCheckinPage(
        tester,
        status: CheckStatus(
          canCheckin: true,
          checkinDays: 0,
          lastCheckinAt: 0,
          nextRewardGb: 1,
          nextRewardTraffic: '1GB',
        ),
      );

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

      // Verify already checked in toast on repeated tap
      await tester.tap(find.text('已签到'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(t.checkIn.alreadyCheckedInToast), findsOneWidget);
    });

    testWidgets('7-day reward cycle highlights day 2, day 7, and wraps after day 7', (tester) async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final cases = [
        (streak: 1, nextTraffic: '1.5GB', nextGb: 1.5, roundLabel: '本轮 1/7', cta: '领 1.5GB 流量'),
        (streak: 6, nextTraffic: '10GB', nextGb: 10.0, roundLabel: '本轮 6/7', cta: '领 10GB 流量'),
        (streak: 7, nextTraffic: '1GB', nextGb: 1.0, roundLabel: '本轮 0/7', cta: '领 1GB 流量'),
      ];

      for (final c in cases) {
        await pumpCheckinPage(
          tester,
          key: ValueKey('checkin-${c.streak}'),
          status: CheckStatus(
            canCheckin: true,
            checkinDays: c.streak,
            lastCheckinAt: yesterday.millisecondsSinceEpoch ~/ 1000,
            nextRewardGb: c.nextGb,
            nextRewardTraffic: c.nextTraffic,
          ),
        );
        expect(find.text(c.roundLabel), findsOneWidget);
        expect(find.text(c.cta), findsOneWidget);
        if (c.streak == 1) {
          expect(find.text('10 GB'), findsOneWidget);
        }
      }
    });

    testWidgets('displays claimed traffic from checkin_traffic field accurately', (tester) async {
      await pumpCheckinPage(
        tester,
        status: CheckStatus(
          canCheckin: true,
          checkinDays: 2,
          lastCheckinAt: 0,
          nextRewardGb: 2,
          nextRewardTraffic: '2GB',
          checkinTraffic: '2.5GB',
        ),
      );

      // Header should display 2.5 and GB from checkinTraffic
      expect(find.text('2.5'), findsOneWidget);
      expect(find.text('GB'), findsWidgets);
    });

    testWidgets('uses dark Scheme A header gradient and dark date pill in mobile dark mode',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            checkinControllerProvider.overrideWith(
              (ref) => _FakeCheckinController(
                CheckStatus(
                  canCheckin: true,
                  checkinDays: 0,
                  lastCheckinAt: 0,
                  nextRewardGb: 1,
                  nextRewardTraffic: '1GB',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: NanoTheme.light(),
            darkTheme: NanoTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const NanoDailyCheckinPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final headerContainer = tester.widget<Container>(
        find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final dec = w.decoration;
          if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
            return false;
          }
          return (dec.gradient as LinearGradient).colors.contains(
            const Color(0xFF1E1348),
          );
        }),
      );
      final grad =
          (headerContainer.decoration as BoxDecoration).gradient
              as LinearGradient;
      expect(
        grad.colors,
        const [
          Color(0xFF1E1348),
          Color(0xFF2B1C63),
          Color(0xFF372478),
        ],
      );

      final darkDatePill = tester.widget<Container>(
        find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final dec = w.decoration;
          return dec is BoxDecoration &&
              dec.color == const Color(0x520E0B1C) &&
              dec.borderRadius == BorderRadius.circular(99);
        }),
      );
      expect(darkDatePill, isNotNull);
    });

    testWidgets('darkens completed day cards and big day 7 card in dark mode',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            checkinControllerProvider.overrideWith(
              (ref) => _FakeCheckinController(
                CheckStatus(
                  canCheckin: false,
                  checkinDays: 7,
                  lastCheckinAt: nowSec,
                  nextRewardGb: 1,
                  nextRewardTraffic: '1GB',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: NanoTheme.light(),
            darkTheme: NanoTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const NanoDailyCheckinPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final doneDayCards = find.byWidgetPredicate((w) {
        if (w is! Container) return false;
        final dec = w.decoration;
        if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
          return false;
        }
        final colors = (dec.gradient as LinearGradient).colors;
        return colors.length == 2 &&
            colors.first == NanoColors.storeBtn1Dark &&
            colors.last == NanoColors.storeBtn2Dark &&
            dec.borderRadius == BorderRadius.circular(20);
      });
      expect(doneDayCards, findsNWidgets(7));

      final doneBadges = find.byWidgetPredicate((w) {
        if (w is! Container) return false;
        final dec = w.decoration;
        return dec is BoxDecoration &&
            dec.shape == BoxShape.circle &&
            dec.color == const Color(0x3D0E0B1C);
      });
      expect(doneBadges, findsNWidgets(7));
    });
  });
}
