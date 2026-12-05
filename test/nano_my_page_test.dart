import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/index.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/state/checkin.dart';
import 'package:phantom/state/configuration.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/theme.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/my/index.dart';
import 'package:phantom/view/nano/pages/my/my_effects.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_sparkler_effect.dart';
import 'package:phantom/view/nano/widgets/nano_traffic_progress_bar.dart';
import 'package:phantom/view/shared/presentation/hero_backgrounds.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final testUser = const UserInfo(
    email: 'user@example.com',
    transferEnable: 107374182400, // 100 GB
    createdAt: 1600000000,
    banned: 0,
    remindExpire: 0,
    remindTraffic: 0,
    balance: 1000,
    commissionBalance: 500,
    uuid: 'test-uuid-1234',
    avatarUrl: '',
  );

  final testPlan = Plan(
    id: 1,
    groupId: 1,
    transferEnable: 100,
    name: 'Nano VIP 订阅',
    show: 1,
    sort: 1,
    renew: 1,
    content: 'VIP Plan',
    resetTrafficMethod: 0,
    createdAt: 1600000000,
    updatedAt: 1600000000,
  );

  final testSubscribe = Subscribe(
    planId: 1,
    token: 'sub-token-123',
    expiredAt: 1800000000,
    u: 10737418240, // 10 GB
    d: 21474836480, // 20 GB
    transferEnable: 107374182400, // 100 GB
    email: 'user@example.com',
    uuid: 'test-uuid-1234',
    plan: testPlan,
    subscribeUrl: 'https://example.com/sub',
    resetDay: 15,
  );

  group('NanoMyInfoPage Tests', () {
    final redDotFinder = find.byWidgetPredicate((w) {
      if (w is! Container) return false;
      final dec = w.decoration;
      return dec is BoxDecoration &&
          dec.shape == BoxShape.circle &&
          dec.color == const Color(0xFFFF5A7A);
    });

    Future<void> pumpMyPage(
      WidgetTester tester, {
      required FakeGlobalStore store,
      Size? size,
      Key? key,
      ThemeData? theme,
      ImageProvider? heroBackgroundImageOverride,
      bool randomBackgroundEnabled = false,
    }) async {
      if (size != null) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
      }
      final prefs = InMemoryPreferences();
      if (randomBackgroundEnabled) {
        await prefs.write<bool>(RandomBackgroundController.storageKey, true);
      }
      await tester.pumpWidget(
        ProviderScope(
          key: key,
          overrides: [
            preferencesProvider.overrideWithValue(prefs),
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: theme,
              home: NanoMyInfoPage(
                heroBackgroundImageOverride: heroBackgroundImageOverride,
              ),
            ),
          ),
        ),
      );
      // Note: _AvatarHaloPainter uses indefinite repeat(), pump a fixed duration instead of pumpAndSettle
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('Renders all HTML-aligned elements in mobile view when logged in',
        (tester) async {
      final store = FakeGlobalStore(
        isLogin: true,
        userInfo: testUser,
        sub: testSubscribe,
      );

      await pumpMyPage(tester, store: store, size: const Size(390, 844));

      // 1. Hero Header
      expect(find.text('user@example.com'), findsOneWidget);
      expect(find.text(t.my.deviceCount(count: 3)), findsOneWidget);

      // 2. Plan Card stats & unified NanoPlanIconCard
      final iconCardFinder = find.byType(NanoPlanIconCard);
      expect(iconCardFinder, findsOneWidget);
      expect(tester.widget<NanoPlanIconCard>(iconCardFinder).isSelected, isTrue);

      expect(find.text('总流量'), findsOneWidget);
      expect(find.text('已用流量'), findsOneWidget);
      expect(find.text('剩余流量'), findsOneWidget);
      expect(find.text(t.my.trafficReset), findsOneWidget);
      expect(find.text(t.my.daysLater(days: 15)), findsOneWidget);
      expect(find.textContaining('15天后重置'), findsNothing);
      final resetValueText = tester.widget<Text>(
        find.text(t.my.daysLater(days: 15)),
      );
      expect(resetValueText.style?.color, const Color(0xFF7C5CF5));

      // Verify avatar pendant/effect painters & glass ring
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is AvatarHaloPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is AvatarHaloFxPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is AvatarPendantFxPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is AvatarCrownPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is AvatarCrownFxPainter,
        ),
        findsOneWidget,
      );

      // Verify centered 4-column stats layout & vertical dividers between columns
      for (final label in ['总流量', '已用流量', '剩余流量', t.my.trafficReset]) {
        final col = tester.widget<Column>(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(Column),
          ).first,
        );
        expect(col.crossAxisAlignment, CrossAxisAlignment.center);
      }
      final dividerBoxes = find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final dec = w.decoration;
        if (dec is! BoxDecoration) return false;
        final border = dec.border;
        return border is Border &&
            border.left.color == const Color(0xFFEEEBF7) &&
            border.left.width == 1.0;
      });
      expect(dividerBoxes, findsNWidgets(3));

      // 3. Quick cards
      expect(find.text('每日签到'), findsOneWidget);
      expect(find.text(t.my.dailyCheckinSubtitle), findsOneWidget);
      expect(find.text('邀请赚钱'), findsOneWidget);
      expect(find.text(t.my.inviteSubtitle), findsOneWidget);

      // 4. Function list items
      expect(find.text('我的订单'), findsOneWidget);
      expect(find.text('修改密码'), findsOneWidget);
      expect(find.text('工单列表'), findsOneWidget);
      expect(find.text('在线客服'), findsOneWidget);
      expect(find.text('申请代理'), findsOneWidget);
      expect(find.text(t.my.recruitingTag), findsOneWidget);
      expect(find.text('官方网站'), findsOneWidget);
      expect(find.text('应用设置'), findsOneWidget);

      // Verify 在线客服 is right below 工单列表 with distinct icons & colors
      final ticketRow = find.ancestor(
        of: find.text('工单列表'),
        matching: find.byType(Row),
      ).first;
      final csRow = find.ancestor(
        of: find.text('在线客服'),
        matching: find.byType(Row),
      ).first;
      expect(
        tester.getTopLeft(find.text('在线客服')).dy,
        greaterThan(tester.getTopLeft(find.text('工单列表')).dy),
      );
      final ticketIcon = tester.widget<Icon>(
        find.descendant(
          of: ticketRow,
          matching: find.byIcon(Icons.confirmation_number_rounded),
        ),
      );
      final csIcon = tester.widget<Icon>(
        find.descendant(
          of: csRow,
          matching: find.byIcon(Icons.support_agent_rounded),
        ),
      );
      expect(ticketIcon.color, isNotNull);
      expect(csIcon.color, isNotNull);
      expect(ticketIcon.color, isNot(equals(csIcon.color)));
    });

    testWidgets('Adapts cleanly across widths and renders one item per row on desktop',
        (tester) async {
      for (final w in [320.0, 414.0, 1024.0, 1200.0]) {
        final store = FakeGlobalStore(
          isLogin: true,
          userInfo: testUser,
          sub: testSubscribe,
        );
        await pumpMyPage(
          tester,
          key: ValueKey('width-$w'),
          store: store,
          size: Size(w, 800),
        );
        expect(tester.takeException(), isNull,
            reason: 'Failed without overflow on width $w');

        if (w == 1024.0) {
          // One item per row on desktop: no grid, shared left edge, distinct rows
          expect(find.byType(GridView), findsNothing);
          final a = tester.getTopLeft(find.text('我的订单'));
          final b = tester.getTopLeft(find.text('申请代理'));
          expect(a.dx, b.dx);
          expect(a.dy, isNot(b.dy));
        }
      }
    });

    testWidgets('Renders guest state appropriately when not logged in',
        (tester) async {
      final store = FakeGlobalStore(
        isLogin: false,
        userInfo: null,
        sub: null,
      );

      await pumpMyPage(tester, store: store, size: const Size(390, 844));

      // Need login text
      expect(find.text(t.menu.needLogin), findsAtLeastNWidgets(1));
      expect(find.text(t.my.notPurchased), findsOneWidget);
      expect(find.textContaining('设备数'), findsNothing);
    });

    testWidgets('Renders zero traffic and empty progress bar in offline mode',
        (tester) async {
      final store = FakeGlobalStore(
        isLogin: false,
        isOfflineMode: true,
        userInfo: null,
        sub: null,
      );

      await pumpMyPage(tester, store: store, size: const Size(390, 844));

      expect(find.text(t.home.offlinePlan), findsOneWidget);
      expect(find.text('50 GB'), findsNothing);
      expect(find.text('0 GB'), findsNWidgets(3));
      final bar = tester.widget<NanoTrafficProgressBar>(
        find.byType(NanoTrafficProgressBar),
      );
      expect(bar.factor, 0.0);
    });

    testWidgets('Plan card shows plan name with device count badge for each store plan',
        (tester) async {
      for (final plan in sampleNanoPlans) {
        final expectedDevices = NanoPlanMeta.fromPlan(plan).devices;
        final sub = Subscribe(
          planId: plan.id,
          token: 'sub-token-${plan.id}',
          expiredAt: 1800000000,
          u: 10737418240,
          d: 21474836480,
          transferEnable: 107374182400,
          email: 'user@example.com',
          uuid: 'test-uuid-1234',
          plan: plan,
          subscribeUrl: 'https://example.com/sub',
          resetDay: 15,
        );

        final store = FakeGlobalStore(
          isLogin: true,
          userInfo: testUser,
          sub: sub,
        );

        await pumpMyPage(
          tester,
          key: ValueKey('my-${plan.id}'),
          store: store,
          size: const Size(390, 844),
        );

        expect(find.text(plan.name), findsOneWidget);
        expect(
          find.text(t.my.deviceCount(count: expectedDevices)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Scroll behavior: does not scroll when fully displayable, scrolls when constrained',
        (tester) async {
      final store = FakeGlobalStore(
        isLogin: true,
        userInfo: testUser,
        sub: testSubscribe,
      );

      // 1. Tall mobile viewport (430 x 932) with realistic notch & home indicator safe area
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetPadding();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoResponsiveLayout(
                selectedIndex: 2,
                currentPath: '/account',
                child: NanoMyInfoPage(),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final scrollableFinder = find.byType(Scrollable);
      expect(scrollableFinder, findsOneWidget);

      final ScrollableState scrollableState = tester.state(scrollableFinder);
      final initialPosition = scrollableState.position.pixels;

      // On tall 932px height screen with real safe areas and floating bottom nav,
      // content completely fits within viewport above the bottom nav (maxScrollExtent == 0)
      expect(scrollableState.position.maxScrollExtent, 0.0);

      // Attempt to drag up - it should NOT scroll or change position
      await tester.drag(scrollableFinder, const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(scrollableState.position.pixels, initialPosition);

      // 2. Constrained / small viewport (375 x 580)
      tester.view.physicalSize = const Size(375, 580);
      tester.view.padding = FakeViewPadding.zero;
      await tester.pump(const Duration(milliseconds: 100));

      // Now content overflows viewport, so scrolling is enabled
      expect(scrollableState.position.maxScrollExtent, greaterThan(0.0));

      // Scrolling should smoothly advance
      await tester.drag(scrollableFinder, const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(scrollableState.position.pixels, greaterThan(0.0));
    });

    testWidgets('Subscription indicator dot reflects active, expired, permanent, and unpurchased states',
        (tester) async {
      final expiredSubscribe = Subscribe(
        planId: 1,
        token: 'sub-expired-123',
        expiredAt: 1600000000,
        u: 10737418240,
        d: 21474836480,
        transferEnable: 107374182400,
        email: 'user@example.com',
        uuid: 'test-uuid-1234',
        plan: testPlan,
        subscribeUrl: 'https://example.com/sub',
        resetDay: 15,
      );
      final unpurchasedSub = Subscribe(
        planId: null,
        token: 'sub-empty-123',
        expiredAt: 0,
        u: 0,
        d: 0,
        transferEnable: 0,
        email: 'user@example.com',
        uuid: 'test-uuid-1234',
        plan: null,
        subscribeUrl: '',
        resetDay: null,
      );

      final cases = [
        (
          key: 'active',
          store: FakeGlobalStore(isLogin: true, userInfo: testUser, sub: testSubscribe),
          expectedStatus: ExpireDotStatus.active,
          expectedText: '2027-',
          expectExpiredBorder: false,
          expectClockNull: false,
        ),
        (
          key: 'expired',
          store: FakeGlobalStore(
            isLogin: true,
            hasValidSubscription: false,
            subRemainingDays: -1,
            userInfo: testUser,
            sub: expiredSubscribe,
          ),
          expectedStatus: ExpireDotStatus.expired,
          expectedText: t.my.expTime,
          expectExpiredBorder: true,
          expectClockNull: false,
        ),
        (
          key: 'permanent',
          store: FakeGlobalStore(
            isLogin: true,
            isSubPermanent: true,
            hasValidSubscription: true,
            userInfo: testUser,
            sub: testSubscribe,
          ),
          expectedStatus: ExpireDotStatus.active,
          expectedText: t.my.permanentValid,
          expectExpiredBorder: false,
          expectClockNull: false,
        ),
        (
          key: 'unpurchased',
          store: FakeGlobalStore(
            isLogin: true,
            hasValidSubscription: false,
            subRemainingDays: -1,
            userInfo: testUser,
            sub: unpurchasedSub,
          ),
          expectedStatus: ExpireDotStatus.inactive,
          expectedText: t.my.noBuy,
          expectExpiredBorder: false,
          expectClockNull: true,
        ),
      ];

      for (final c in cases) {
        await pumpMyPage(tester, key: ValueKey('dot-${c.key}'), store: c.store);

        final customPaintFinder = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ExpireDotFxPainter,
        );
        expect(customPaintFinder, findsOneWidget);
        final painter = tester.widget<CustomPaint>(customPaintFinder).painter
            as ExpireDotFxPainter;
        expect(painter.status, c.expectedStatus);
        if (c.expectClockNull) {
          expect(painter.clock, isNull);
        }
        expect(find.textContaining(c.expectedText), findsOneWidget);

        if (c.expectExpiredBorder) {
          final pillContainerFinder = find.ancestor(
            of: customPaintFinder,
            matching: find.byType(Container),
          );
          final containerWidget = tester.widget<Container>(pillContainerFinder.first);
          final border = (containerWidget.decoration as BoxDecoration).border as Border;
          expect(border.top.color, const Color(0x66EF4444));
        }
      }
    });

    testWidgets('Daily check-in red dot shows when unchecked today and hides when already checked in',
        (tester) async {
      final now = DateTime.now();
      final todayTs = now.millisecondsSinceEpoch ~/ 1000;
      final yesterdayTs =
          now.subtract(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000;

      Future<void> pumpWithCheckinController({
        required Key key,
        required FakeGlobalStore store,
        required CheckinController controller,
      }) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        await tester.pumpWidget(
          ProviderScope(
            key: key,
            overrides: [
              preferencesProvider.overrideWithValue(InMemoryPreferences()),
              globalStoreProvider.overrideWith((ref) => store),
              checkinControllerProvider.overrideWith((ref) => controller),
            ],
            child: TranslationProvider(
              child: const MaterialApp(home: NanoMyInfoPage()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }

      // 1. Not checked in today (canCheckin: true, lastCheckinAt: yesterday) -> dot visible
      final controller1 = _TestCheckinController(
        CheckStatus(
          canCheckin: true,
          checkinDays: 1,
          lastCheckinAt: yesterdayTs,
          nextRewardGb: 1.5,
          nextRewardTraffic: '1.5GB',
        ),
      );
      await pumpWithCheckinController(
        key: const ValueKey('checkin-dot-visible'),
        store: FakeGlobalStore(isLogin: true, userInfo: testUser, sub: testSubscribe),
        controller: controller1,
      );
      expect(redDotFinder, findsOneWidget);

      // 2. Reactively hides when user completes check-in
      await controller1.checkIn();
      await tester.pump(const Duration(milliseconds: 50));
      expect(redDotFinder, findsNothing);

      // 3. Already checked in today (canCheckin: false) -> dot hidden
      await pumpWithCheckinController(
        key: const ValueKey('checkin-dot-can-false'),
        store: FakeGlobalStore(isLogin: true, userInfo: testUser, sub: testSubscribe),
        controller: _TestCheckinController(
          CheckStatus(
            canCheckin: false,
            checkinDays: 2,
            lastCheckinAt: todayTs,
            nextRewardGb: 2.0,
            nextRewardTraffic: '2GB',
          ),
        ),
      );
      expect(redDotFinder, findsNothing);

      // 4. Defensive check: lastCheckinAt is today even if canCheckin is true -> dot hidden
      await pumpWithCheckinController(
        key: const ValueKey('checkin-dot-same-day'),
        store: FakeGlobalStore(isLogin: true, userInfo: testUser, sub: testSubscribe),
        controller: _TestCheckinController(
          CheckStatus(
            canCheckin: true,
            checkinDays: 2,
            lastCheckinAt: todayTs,
            nextRewardGb: 2.0,
            nextRewardTraffic: '2GB',
          ),
        ),
      );
      expect(redDotFinder, findsNothing);

      // 5. Loading / null status, guest, and offline mode -> dot hidden
      await pumpWithCheckinController(
        key: const ValueKey('checkin-dot-null'),
        store: FakeGlobalStore(isLogin: true, userInfo: testUser, sub: testSubscribe),
        controller: _TestCheckinController(null),
      );
      expect(redDotFinder, findsNothing);

      await pumpWithCheckinController(
        key: const ValueKey('checkin-dot-guest'),
        store: FakeGlobalStore(isLogin: false),
        controller: _TestCheckinController(
          CheckStatus(
            canCheckin: true,
            checkinDays: 0,
            lastCheckinAt: 0,
            nextRewardGb: 1.0,
            nextRewardTraffic: '1GB',
          ),
        ),
      );
      expect(redDotFinder, findsNothing);

      await pumpWithCheckinController(
        key: const ValueKey('checkin-dot-offline'),
        store: FakeGlobalStore(isLogin: true, isOfflineMode: true),
        controller: _TestCheckinController(
          CheckStatus(
            canCheckin: true,
            checkinDays: 0,
            lastCheckinAt: 0,
            nextRewardGb: 1.0,
            nextRewardTraffic: '1GB',
          ),
        ),
      );
      expect(redDotFinder, findsNothing);
    });

    testWidgets('Fetches check-in status on mount when logged in and backend configured',
        (tester) async {
      final http = HttpClient();
      final configController = ConfigurationController(
        http,
        CommonService(http.dio),
        () async => throw UnimplementedError(),
      )..state = const ConfigurationState(backendUrl: 'https://example.com/api/v1');

      final fakeUserService = _FakeCheckinUserService(
        status: CheckStatus(
          canCheckin: true,
          checkinDays: 0,
          lastCheckinAt: 0,
          nextRewardGb: 1.0,
          nextRewardTraffic: '1GB',
        ),
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            globalStoreProvider.overrideWith(
              (ref) => FakeGlobalStore(
                isLogin: true,
                userInfo: testUser,
                sub: testSubscribe,
              ),
            ),
            configurationControllerProvider.overrideWith((ref) => configController),
            userServiceProvider.overrideWithValue(fakeUserService),
          ],
          child: TranslationProvider(
            child: const MaterialApp(home: NanoMyInfoPage()),
          ),
        ),
      );

      // Initially null -> dot hidden before fetch completes
      expect(redDotFinder, findsNothing);

      // Post-frame callback triggers refresh() and displays dot
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(fakeUserService.statusCalls, 1);
      expect(redDotFinder, findsOneWidget);
    });

    testWidgets('Uses Scheme A dark hero gradient, dark overlay, and dark expire pill in dark mode',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            globalStoreProvider.overrideWith(
              (ref) => FakeGlobalStore(
                isLogin: true,
                userInfo: testUser,
                sub: testSubscribe,
              ),
            ),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: ThemeData.dark().copyWith(
                extensions: const [NanoPalette.dark],
              ),
              home: const NanoMyInfoPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final heroContainer = tester.widget<Container>(
        find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final dec = w.decoration;
          if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
            return false;
          }
          final colors = (dec.gradient as LinearGradient).colors;
          return colors.contains(const Color(0xFF1E1348));
        }),
      );
      final heroGrad =
          (heroContainer.decoration as BoxDecoration).gradient as LinearGradient;
      expect(
        heroGrad.colors,
        const [
          Color(0xFF1E1348),
          Color(0xFF2B1C63),
          Color(0xFF372478),
        ],
      );

      final overlayBox = tester.widget<DecoratedBox>(
        find.byWidgetPredicate((w) {
          if (w is! DecoratedBox) return false;
          final dec = w.decoration;
          if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
            return false;
          }
          final colors = (dec.gradient as LinearGradient).colors;
          return colors.length == 2 &&
              colors.first == const Color(0x14A78BFF) &&
              colors.last == const Color(0x6B0E0B1C);
        }),
      );
      expect(overlayBox, isNotNull);

      final expirePillContainer = tester.widget<Container>(
        find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final dec = w.decoration;
          return dec is BoxDecoration &&
              dec.color == const Color(0x750E0B1C);
        }),
      );
      expect(expirePillContainer, isNotNull);

      // Dark mode cancels all decorative effects (edge sheen, avatar halo/pendant/crown, quick sweep, progress stripe & sparkler, expire dot flames)
      expect(
        find.byWidgetPredicate((w) => w is CustomPaint && w.painter is PlanEdgePainter),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              (w.painter is AvatarHaloPainter ||
                  w.painter is AvatarHaloFxPainter ||
                  w.painter is AvatarPendantFxPainter ||
                  w.painter is AvatarCrownPainter ||
                  w.painter is AvatarCrownFxPainter ||
                  w.painter is QuickCardFxPainter ||
                  w.painter is ProgressFlowStripePainter ||
                  w.painter is NanoSparklerPainter),
        ),
        findsNothing,
      );
      final expireDotPaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ExpireDotFxPainter,
        ),
      );
      final expirePainter = expireDotPaint.painter as ExpireDotFxPainter;
      expect(expirePainter.isDark, isTrue);
      expect(expirePainter.clock, isNull);

      // Dark mode retains the avatar outer ring border with darkened colors and no glow shadow
      final outerRing = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(NanoAvatarHalo),
          matching: find.byWidgetPredicate((w) {
            if (w is! DecoratedBox) return false;
            final dec = w.decoration;
            return dec is BoxDecoration &&
                dec.shape == BoxShape.circle &&
                dec.color == const Color(0x3D0E0B1C);
          }),
        ),
      );
      final outerDec = outerRing.decoration as BoxDecoration;
      expect(outerDec.boxShadow, isNull);
      expect((outerDec.border as Border).top.color, const Color(0x528B74D6));
    });

    test('pickRandomHeroBackgroundUrl rotates between legacy pool and touhou random api', () {
      expect(myHeroBackgroundUrls, hasLength(19));
      expect(myHeroBackgroundUrls, contains(touhouRandomBackgroundUrl));
      final first = pickRandomHeroBackgroundUrl(Random(0));
      final second = pickRandomHeroBackgroundUrl(Random(0));
      expect(myHeroBackgroundUrls, contains(first));
      expect(myHeroBackgroundUrls, contains(second));
      expect(
        {first, second}.contains(touhouRandomBackgroundUrl),
        isTrue,
      );
      expect(first == second, isFalse);

      // Fallback prefers a different host than the failed URL
      final fallback = pickFallbackHeroBackgroundUrl(
        {touhouRandomBackgroundUrl},
        lastFailedUrl: touhouRandomBackgroundUrl,
        random: Random(0),
      );
      expect(fallback, isNotNull);
      expect(fallback, isNot(touhouRandomBackgroundUrl));
      expect(myHeroBackgroundUrls, contains(fallback));

      final gtimgUrl = myHeroBackgroundUrls.firstWhere(
        (u) => u.contains('g.gtimg.cn'),
      );
      final crossHostFallback = pickFallbackHeroBackgroundUrl(
        {gtimgUrl},
        lastFailedUrl: gtimgUrl,
        random: Random(0),
      );
      expect(crossHostFallback, isNotNull);
      expect(Uri.parse(crossHostFallback!).host, isNot('g.gtimg.cn'));
    });

    testWidgets(
        'Light mobile hero shows random background with overlays on success and keeps purple fallback on failure',
        (tester) async {
      // Valid 1x1 RGBA PNG bytes for deterministic image load test
      final validPng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
        0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
        0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
      ]);
      final memoryProvider = MemoryImage(validPng);

      final scrimFinder = find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final dec = w.decoration;
        if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
          return false;
        }
        final colors = (dec.gradient as LinearGradient).colors;
        return colors.length == 3 &&
            colors.first == const Color(0x66000000) &&
            colors.last == Colors.transparent;
      });
      final bottomFadeFinder = find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final dec = w.decoration;
        if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
          return false;
        }
        final colors = (dec.gradient as LinearGradient).colors;
        return colors.length == 2 &&
            colors.first == Colors.transparent &&
            colors.last == NanoPalette.light.bgCanvas;
      });
      final lightHeroGradientFinder = find.byWidgetPredicate((w) {
        if (w is! Container) return false;
        final dec = w.decoration;
        if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
          return false;
        }
        final colors = (dec.gradient as LinearGradient).colors;
        return colors.length == 3 &&
            colors[0] == const Color(0xFF7C5CF5) &&
            colors[1] == const Color(0xFF8F6CF8) &&
            colors[2] == const Color(0xFFA78BFA);
      });

      final lightTheme = ThemeData.light().copyWith(
        extensions: const [NanoPalette.light],
      );
      final darkTheme = ThemeData.dark().copyWith(
        extensions: const [NanoPalette.dark],
      );
      FakeGlobalStore createStore() => FakeGlobalStore(
            isLogin: true,
            userInfo: testUser,
            sub: testSubscribe,
          );

      // 0. Mobile light mode with switch OFF (default) -> keeps purple gradient, does NOT load background image
      await pumpMyPage(
        tester,
        key: const ValueKey('mobile-light-off'),
        store: createStore(),
        size: const Size(390, 844),
        theme: lightTheme,
        heroBackgroundImageOverride: memoryProvider,
        randomBackgroundEnabled: false,
      );
      expect(
        find.byWidgetPredicate((w) => w is Image && w.image == memoryProvider),
        findsNothing,
      );
      expect(scrimFinder, findsNothing);

      // 1. Mobile light mode + switch ON + image load success -> displays image, dark scrim, and bottom canvas fade
      await pumpMyPage(
        tester,
        key: const ValueKey('mobile-light-on'),
        store: createStore(),
        size: const Size(390, 844),
        theme: lightTheme,
        heroBackgroundImageOverride: memoryProvider,
        randomBackgroundEnabled: true,
      );
      await tester.runAsync(() async {
        await precacheImage(
          memoryProvider,
          tester.element(find.byType(NanoMyInfoPage)),
        );
      });
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byWidgetPredicate((w) => w is Image && w.image == memoryProvider),
        findsOneWidget,
      );
      expect(scrimFinder, findsOneWidget);
      expect(bottomFadeFinder, findsOneWidget);
      expect(lightHeroGradientFinder, findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. Desktop wide light mode + switch ON -> keeps purple gradient card, does NOT render mobile background image
      await pumpMyPage(
        tester,
        key: const ValueKey('wide-light'),
        store: createStore(),
        size: const Size(1024, 800),
        theme: lightTheme,
        heroBackgroundImageOverride: memoryProvider,
        randomBackgroundEnabled: true,
      );
      expect(
        find.byWidgetPredicate((w) => w is Image && w.image == memoryProvider),
        findsNothing,
      );
      expect(scrimFinder, findsNothing);

      // 3. Mobile dark mode + switch pref ON -> keeps Scheme A dark hero gradient, does NOT render light mobile background image
      await pumpMyPage(
        tester,
        key: const ValueKey('mobile-dark'),
        store: createStore(),
        size: const Size(390, 844),
        theme: darkTheme,
        heroBackgroundImageOverride: memoryProvider,
        randomBackgroundEnabled: true,
      );
      expect(
        find.byWidgetPredicate((w) => w is Image && w.image == memoryProvider),
        findsNothing,
      );
      expect(scrimFinder, findsNothing);

      // 4. Mobile light mode + switch ON + network failure -> falls back silently to existing purple gradient background
      await pumpMyPage(
        tester,
        key: const ValueKey('mobile-light-network-fail'),
        store: createStore(),
        size: const Size(390, 844),
        theme: lightTheme,
        randomBackgroundEnabled: true,
      );
      expect(
        find.byWidgetPredicate(
          (w) {
            if (w is! Image) return false;
            final provider = w.image is ResizeImage
                ? (w.image as ResizeImage).imageProvider
                : w.image;
            return provider is NetworkImage &&
                myHeroBackgroundUrls.contains(provider.url);
          },
        ),
        findsOneWidget,
      );
      expect(scrimFinder, findsNothing);
      expect(bottomFadeFinder, findsNothing);
      expect(lightHeroGradientFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _TestCheckinController extends ResourceController<CheckStatus>
    implements CheckinController {
  _TestCheckinController(CheckStatus? initial) : super(() async => initial!) {
    state = ResourceState(data: initial, loading: false);
  }

  @override
  UserService get api => throw UnimplementedError();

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

class _FakeCheckinUserService implements UserService {
  final CheckStatus status;
  int statusCalls = 0;
  _FakeCheckinUserService({required this.status});

  @override
  Future<NyaResponse<CheckStatus>> checkInStatus() async {
    statusCalls++;
    return NyaResponse<CheckStatus>(
      status: 'success',
      message: 'ok',
      data: status,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
