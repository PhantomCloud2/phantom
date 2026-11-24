import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/my/index.dart';
import 'package:phantom/view/nano/pages/my/my_effects.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/shared/widgets/user_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  final bool _isLogin;
  final bool _isOffline;
  final bool _isPermanent;
  final bool? _hasValidSubscription;
  final int? _subRemainingDays;
  final UserInfo? _userInfo;
  final Subscribe? _subscribe;

  _FakeGlobalStore({
    bool isLogin = true,
    bool isOffline = false,
    bool isPermanent = false,
    bool? hasValidSubscription,
    int? subRemainingDays,
    UserInfo? userInfo,
    Subscribe? subscribe,
  })  : _isLogin = isLogin,
        _isOffline = isOffline,
        _isPermanent = isPermanent,
        _hasValidSubscription = hasValidSubscription,
        _subRemainingDays = subRemainingDays,
        _userInfo = userInfo,
        _subscribe = subscribe;

  @override
  bool get isLogin => _isLogin;

  @override
  bool get isOfflineMode => _isOffline;

  @override
  bool get isSubPermanent => _isPermanent;

  @override
  int? get subRemainingDays => _subRemainingDays;

  @override
  bool get hasValidSubscription => _hasValidSubscription ?? (_subscribe != null);

  @override
  Map<String, double> get flowData => {
        'totalFlow': 100.0,
        'usedFlow': 30.0,
        'remainFlow': 70.0,
      };

  @override
  UserInfo? get userInfo => _userInfo;

  @override
  Subscribe? get sub => _subscribe;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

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
    testWidgets('Renders all HTML-aligned elements in mobile view when logged in',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final store = _FakeGlobalStore(
        isLogin: true,
        userInfo: testUser,
        subscribe: testSubscribe,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );

      // Note: _AvatarHaloPainter uses indefinite repeat(), pump a fixed duration instead of pumpAndSettle
      await tester.pump(const Duration(milliseconds: 100));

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
      expect(find.text('申请代理'), findsOneWidget);
      expect(find.text(t.my.recruitingTag), findsOneWidget);
      expect(find.text('官方网站'), findsOneWidget);
      expect(find.text('应用设置'), findsOneWidget);
    });

    testWidgets('Desktop layout renders one item per row',
        (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final store = _FakeGlobalStore(
        isLogin: true,
        userInfo: testUser,
        subscribe: testSubscribe,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // One item per row on desktop: no grid, shared left edge, distinct rows
      expect(find.byType(GridView), findsNothing);
      final a = tester.getTopLeft(find.text('我的订单'));
      final b = tester.getTopLeft(find.text('申请代理'));
      expect(a.dx, b.dx);
      expect(a.dy, isNot(b.dy));
    });

    testWidgets('Renders guest state appropriately when not logged in',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final store = _FakeGlobalStore(
        isLogin: false,
        userInfo: null,
        subscribe: null,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // Need login text
      expect(find.text(t.menu.needLogin), findsAtLeastNWidgets(1));
      expect(find.text(t.my.notPurchased), findsOneWidget);
      expect(find.textContaining('设备数'), findsNothing);
    });

    testWidgets('Plan card shows plan name with device count badge for each store plan',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      for (final plan in NanoPlanMeta.mockPlans) {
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

        final store = _FakeGlobalStore(
          isLogin: true,
          userInfo: testUser,
          subscribe: sub,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('my-${plan.id}'),
            overrides: [
              globalStoreProvider.overrideWith((ref) => store),
            ],
            child: TranslationProvider(
              child: const MaterialApp(
                home: NanoMyInfoPage(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text(plan.name), findsOneWidget);
        expect(
          find.text(t.my.deviceCount(count: expectedDevices)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Adapts on various widths (320px, 414px, 768px, 1200px) without overflow',
        (tester) async {
      final widths = [320.0, 414.0, 768.0, 1200.0];

      for (final w in widths) {
        tester.view.physicalSize = Size(w, 800);
        tester.view.devicePixelRatio = 1.0;

        final store = _FakeGlobalStore(
          isLogin: true,
          userInfo: testUser,
          subscribe: testSubscribe,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('width-$w'),
            overrides: [
              globalStoreProvider.overrideWith((ref) => store),
            ],
            child: TranslationProvider(
              child: const MaterialApp(
                home: NanoMyInfoPage(),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 100));

        // Expect no render overflow exceptions
        expect(tester.takeException(), isNull,
            reason: 'Failed without overflow on width $w');
      }
      tester.view.resetPhysicalSize();
    });

    testWidgets('Scroll behavior: does not scroll when fully displayable, scrolls when constrained',
        (tester) async {
      final store = _FakeGlobalStore(
        isLogin: true,
        userInfo: testUser,
        subscribe: testSubscribe,
      );

      // 1. Standard viewport (390 x 844) with realistic notch & home indicator safe area
      tester.view.physicalSize = const Size(390, 844);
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

      // On standard 844px height screen with real safe areas and floating bottom nav,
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

    testWidgets(
        'Avatar-to-plan-card spacing matches HTML layout (24px) on mobile and desktop',
        (tester) async {
      addTearDown(() => tester.view.resetPhysicalSize());

      for (final size in const [Size(390, 844), Size(1024, 768)]) {
        final store = _FakeGlobalStore(
          isLogin: true,
          userInfo: testUser,
          subscribe: testSubscribe,
        );

        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('spacing-${size.width}'),
            overrides: [
              globalStoreProvider.overrideWith((ref) => store),
            ],
            child: TranslationProvider(
              child: const MaterialApp(
                home: NanoMyInfoPage(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final avatarBoxFinder = find.ancestor(
          of: find.byType(UserAvatar),
          matching: find.byWidgetPredicate(
            (w) => w is SizedBox && w.width == 84 && w.height == 84,
          ),
        );
        expect(avatarBoxFinder, findsOneWidget);

        final avatarBottom = tester.getBottomLeft(avatarBoxFinder).dy;
        final planCardTop =
            tester.getTopLeft(find.byType(NanoPlanIconCard)).dy - 12.0;

        // Matches 用户中心.html: .hero padding-bottom (62px) - .plan margin-top (-38px) = 24px
        // Ensures outer halo (.rg, extends 13px-20px below avatar box) has clear breathing room.
        expect(planCardTop - avatarBottom, closeTo(24.0, 0.5));

        // Ensure the overlapped top header button ("立即购买") remains hit-testable
        // even though it sits inside the -38px upward shift region.
        final buyTextFinder = find.text(t.store.buyNow);
        final buyRenderObject = tester.renderObject(buyTextFinder);
        final hitResult = tester.hitTestOnBinding(tester.getCenter(buyTextFinder));
        expect(
          hitResult.path.any((entry) => entry.target == buyRenderObject),
          isTrue,
        );
      }
    });

    testWidgets('Active subscription shows green indicator dot with dynamic outer flame glow',
        (tester) async {
      final store = _FakeGlobalStore(
        isLogin: true,
        userInfo: testUser,
        subscribe: testSubscribe, // expiredAt: 1800000000 (year 2027, valid)
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Expire dot painter should be active (green dynamic flame/glow)
      final customPaintFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ExpireDotFxPainter,
      );
      expect(customPaintFinder, findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(customPaintFinder);
      final painter = customPaint.painter as ExpireDotFxPainter;
      expect(painter.status, ExpireDotStatus.active);

      // Verify label and date text
      expect(find.textContaining(t.my.expTime), findsOneWidget);
      expect(find.textContaining('2027-'), findsOneWidget);
    });

    testWidgets('Expired subscription changes indicator dot to red with dynamic flame glow and red accent styling',
        (tester) async {
      // Past expired timestamp (2020-09-13)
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

      final store = _FakeGlobalStore(
        isLogin: true,
        hasValidSubscription: false,
        subRemainingDays: -1,
        userInfo: testUser,
        subscribe: expiredSubscribe,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Expire dot painter should be expired (red dynamic flame/glow)
      final customPaintFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ExpireDotFxPainter,
      );
      expect(customPaintFinder, findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(customPaintFinder);
      final painter = customPaint.painter as ExpireDotFxPainter;
      expect(painter.status, ExpireDotStatus.expired);

      // Container border should have red accent Color(0x66EF4444)
      final pillContainerFinder = find.ancestor(
        of: customPaintFinder,
        matching: find.byType(Container),
      );
      expect(pillContainerFinder, findsWidgets);

      final containerWidget = tester.widget<Container>(pillContainerFinder.first);
      final decoration = containerWidget.decoration as BoxDecoration;
      final border = decoration.border as Border;
      expect(border.top.color, const Color(0x66EF4444));
    });

    testWidgets('Permanent subscription displays permanentValid and active green indicator',
        (tester) async {
      final store = _FakeGlobalStore(
        isLogin: true,
        isPermanent: true,
        hasValidSubscription: true,
        userInfo: testUser,
        subscribe: testSubscribe,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final customPaintFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ExpireDotFxPainter,
      );
      expect(customPaintFinder, findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(customPaintFinder);
      final painter = customPaint.painter as ExpireDotFxPainter;
      expect(painter.status, ExpireDotStatus.active);
      expect(find.textContaining(t.my.permanentValid), findsOneWidget);
    });

    testWidgets(
        'Unpurchased user with expiredAt == 0 and no plan shows noBuy with inactive dot (not expired)',
        (tester) async {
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

      final store = _FakeGlobalStore(
        isLogin: true,
        hasValidSubscription: false,
        subRemainingDays: -1,
        userInfo: testUser,
        subscribe: unpurchasedSub,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoMyInfoPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final customPaintFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ExpireDotFxPainter,
      );
      expect(customPaintFinder, findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(customPaintFinder);
      final painter = customPaint.painter as ExpireDotFxPainter;
      expect(painter.status, ExpireDotStatus.inactive);
      expect(painter.clock, isNull);
      expect(find.textContaining(t.my.noBuy), findsOneWidget);
    });

    test('QuickCardBackdropPainter renders continuous border with no transparent gaps',
        () async {
      const size = Size(180, 60);
      const styles = [
        QuickCardStyle(
          c1: Color(0xFF2DD4B0),
          c2: Color(0xFFB4F1E6),
          sweepDelay: 0,
          watermark: QuickWatermark.calendar,
          watermarkColor: Color(0xFF0F9D84),
        ),
        QuickCardStyle(
          c1: Color(0xFF7C5CF5),
          c2: Color(0xFFD6C9FF),
          sweepDelay: 2.2,
          watermark: QuickWatermark.share,
          watermarkColor: Color(0xFF7C5CF5),
        ),
      ];

      for (final style in styles) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        QuickCardBackdropPainter(style).paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        picture.dispose();
        expect(data, isNotNull);
        final bytes = data!.buffer.asUint8List();
        final w = size.width.toInt();
        final h = size.height.toInt();

        int alphaAt(int x, int y) => bytes[(y * w + x) * 4 + 3];

        // Straight portions of top & bottom borders (x in [20, w - 20]) must
        // remain continuously visible without a transparent gap in the middle.
        for (var x = 20; x <= w - 20; x++) {
          final topAlpha = alphaAt(x, 0) > alphaAt(x, 1) ? alphaAt(x, 0) : alphaAt(x, 1);
          final bottomAlpha = alphaAt(x, h - 1) > alphaAt(x, h - 2)
              ? alphaAt(x, h - 1)
              : alphaAt(x, h - 2);
          expect(topAlpha, greaterThanOrEqualTo(60),
              reason: 'Missing top border at x=$x');
          expect(bottomAlpha, greaterThanOrEqualTo(60),
              reason: 'Missing bottom border at x=$x');
        }

        // Straight portions of left & right borders (y in [20, h - 20]).
        for (var y = 20; y <= h - 20; y++) {
          final leftAlpha = alphaAt(0, y) > alphaAt(1, y) ? alphaAt(0, y) : alphaAt(1, y);
          final rightAlpha = alphaAt(w - 1, y) > alphaAt(w - 2, y)
              ? alphaAt(w - 1, y)
              : alphaAt(w - 2, y);
          expect(leftAlpha, greaterThanOrEqualTo(60),
              reason: 'Missing left border at y=$y');
          expect(rightAlpha, greaterThanOrEqualTo(60),
              reason: 'Missing right border at y=$y');
        }
      }
    });
  });
}
