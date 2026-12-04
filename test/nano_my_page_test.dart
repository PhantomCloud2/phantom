import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/my/index.dart';
import 'package:phantom/view/nano/pages/my/my_effects.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_traffic_progress_bar.dart';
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
    Future<void> pumpMyPage(
      WidgetTester tester, {
      required FakeGlobalStore store,
      Size? size,
      Key? key,
    }) async {
      if (size != null) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
      }
      await tester.pumpWidget(
        ProviderScope(
          key: key,
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(home: NanoMyInfoPage()),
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
  });
}
