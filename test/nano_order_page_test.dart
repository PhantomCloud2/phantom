import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/order.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOrderService implements OrderService {
  final List<Order> _orders;
  _FakeOrderService(this._orders);

  @override
  Future<NyaResponse<List<Order>>> getOrderList() async {
    return NyaResponse<List<Order>>(
      status: 'success',
      message: 'ok',
      data: _orders,
    );
  }

  @override
  Future<NyaResponse<bool>> cancelOrder(String tradeNo) async {
    return NyaResponse<bool>(status: 'success', message: 'ok', data: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  @override
  bool get isLogin => true;

  @override
  bool get isOfflineMode => false;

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

  final ariesPlan = Plan(
    id: 1,
    groupId: 1,
    transferEnable: 100,
    name: '白羊座',
    show: 1,
    sort: 1,
    renew: 1,
    content: '白羊座套餐',
    resetTrafficMethod: 0,
    createdAt: 1600000000,
    updatedAt: 1600000000,
  );

  final piscesPlan = Plan(
    id: 2,
    groupId: 1,
    transferEnable: 200,
    name: '双鱼座',
    show: 1,
    sort: 2,
    renew: 1,
    content: '双鱼座套餐',
    resetTrafficMethod: 0,
    createdAt: 1600000000,
    updatedAt: 1600000000,
  );

  final trafficPlan = Plan(
    id: 3,
    groupId: 1,
    transferEnable: 50,
    name: '流量包 50GB',
    show: 1,
    sort: 3,
    renew: 1,
    content: '50GB 流量叠加包',
    resetTrafficMethod: 0,
    createdAt: 1600000000,
    updatedAt: 1600000000,
  );

  final testOrders = [
    // 1. 双鱼座 月付 已取消
    Order(
      planId: piscesPlan.id,
      type: 1,
      period: 'month_price',
      tradeNo: '2026110510110953964048737',
      totalAmount: 1500, // 15.00
      status: 2, // cancelled
      commissionStatus: 0,
      commissionBalance: 0,
      createdAt: 1762309269,
      updatedAt: 1762309269,
      plan: piscesPlan,
    ),
    // 2. 白羊座 年付 已完成
    Order(
      planId: ariesPlan.id,
      type: 1,
      period: 'year_price',
      tradeNo: '2026110508112368761429380',
      totalAmount: 12000, // 120.00
      status: 3, // completed
      commissionStatus: 0,
      commissionBalance: 0,
      createdAt: 1762303403,
      updatedAt: 1762303403,
      plan: ariesPlan,
    ),
    // 3. 流量包 50GB 待支付
    Order(
      planId: trafficPlan.id,
      type: 1,
      period: 'reset_price',
      tradeNo: '2026110609302145871036254',
      totalAmount: 2000, // 20.00
      status: 0, // pending
      commissionStatus: 0,
      commissionBalance: 0,
      createdAt: 1762392621,
      updatedAt: 1762392621,
      plan: trafficPlan,
    ),
  ];

  group('Ticket Card Geometry & Icon Resolution Tests', () {
    test('Ticket path cutout notches are placed at y=80 with radius 10', () {
      const size = Size(400, 240);
      final path = buildTicketPath(
        size: size,
        cutY: 80.0,
        notchRadius: 10.0,
        cornerRadius: 24.0,
      );

      expect(path.contains(const Offset(200, 80)), isTrue);
      // Left notch cuts inward
      expect(path.contains(const Offset(5, 80)), isFalse);
      expect(path.contains(const Offset(15, 80)), isTrue);
      // Right notch cuts inward
      expect(path.contains(const Offset(395, 80)), isFalse);
      expect(path.contains(const Offset(385, 80)), isTrue);
    });

    test(
      'Horizontal ticket path cutout notches are placed at top/bottom cutX with radius 8.5',
      () {
        const size = Size(604, 140);
        final path = buildHorizontalTicketPath(
          size: size,
          cutX: 204.0,
          notchRadius: 8.5,
          cornerRadius: 20.0,
        );

        // Center of stub and body are inside path
        expect(path.contains(const Offset(100, 70)), isTrue);
        expect(path.contains(const Offset(400, 70)), isTrue);
        // Top notch cuts inward downward at x=204
        expect(path.contains(const Offset(204, 4)), isFalse);
        expect(path.contains(const Offset(204, 15)), isTrue);
        // Bottom notch cuts inward upward at x=204
        expect(path.contains(const Offset(204, 136)), isFalse);
        expect(path.contains(const Offset(204, 125)), isTrue);
        // Corner rounding clips sharp corner
        expect(path.contains(const Offset(2, 2)), isFalse);
      },
    );

    test(
      'Package icon resolution matches home page for regular plans and uses bolt for traffic packs',
      () {
        // 1. 白羊座 matches home page icon 'aries'
        expect(
          NanoPlanMeta.resolveIconChar(ariesPlan, ariesPlan.name),
          equals('aries'),
        );

        // 2. 双鱼座 matches home page icon 'pisces'
        expect(
          NanoPlanMeta.resolveIconChar(piscesPlan, piscesPlan.name),
          equals('pisces'),
        );

        // 3. 流量包 resolves to 'traffic_pack'
        expect(
          NanoPlanMeta.resolveIconChar(trafficPlan, trafficPlan.name),
          equals('traffic_pack'),
        );
      },
    );
  });

  group('NanoMyOrderPage Widget Tests', () {
    Widget buildTestWidget({
      Size size = const Size(400, 800),
      Brightness brightness = Brightness.light,
    }) {
      final fakeApi = _FakeOrderService(testOrders);

      return ProviderScope(
        overrides: [
          globalStoreProvider.overrideWith((ref) => _FakeGlobalStore()),
          orderListControllerProvider.overrideWith(
            (ref) => OrderListController(fakeApi),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: MediaQuery(
            data: MediaQueryData(size: size),
            child: const NanoMyOrderPage(),
          ),
        ),
      );
    }

    testWidgets('Renders all mock orders from HTML, headers and search bar', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Header title
      expect(find.text(t.order.pageTitle), findsOneWidget);

      // Search hint
      expect(find.text(t.order.searchHint), findsOneWidget);

      // Tabs
      expect(find.text(t.order.filterAll), findsOneWidget);
      expect(find.text(t.order.filterMonth), findsAtLeastNWidgets(1));
      expect(find.text(t.order.filterYear), findsAtLeastNWidgets(1));
      expect(find.text(t.order.filterTraffic), findsAtLeastNWidgets(1));

      // Package names
      expect(find.text('双鱼座'), findsOneWidget);
      expect(find.text('白羊座'), findsOneWidget);
      expect(find.text('流量包 50GB'), findsOneWidget);

      // Status labels
      expect(find.text('已取消'), findsOneWidget);
      expect(find.text('已完成'), findsOneWidget);
      expect(find.text('待支付'), findsOneWidget);

      // Amounts
      expect(find.text('15.00'), findsOneWidget);
      expect(find.text('120.00'), findsOneWidget);
      expect(find.text('20.00'), findsOneWidget);
    });

    testWidgets(
      'Tab filtering switches between all, month, year, traffic packs',
      (tester) async {
        await tester.pumpWidget(buildTestWidget());
        await tester.pumpAndSettle();

        // Tap "月付" tab
        await tester.tap(find.text(t.order.filterMonth).first);
        await tester.pumpAndSettle();

        // Only 双鱼座 (月付) should be visible
        expect(find.text('双鱼座'), findsOneWidget);
        expect(find.text('白羊座'), findsNothing);
        expect(find.text('流量包 50GB'), findsNothing);

        // Tap "年付" tab
        await tester.tap(find.text(t.order.filterYear).first);
        await tester.pumpAndSettle();

        // Only 白羊座 (年付) should be visible
        expect(find.text('白羊座'), findsOneWidget);
        expect(find.text('双鱼座'), findsNothing);
        expect(find.text('流量包 50GB'), findsNothing);

        // Tap "流量包" tab
        await tester.tap(find.text(t.order.filterTraffic).first);
        await tester.pumpAndSettle();

        // Only 流量包 50GB should be visible
        expect(find.text('流量包 50GB'), findsOneWidget);
        expect(find.text('白羊座'), findsNothing);
        expect(find.text('双鱼座'), findsNothing);

        // Tap "全部" tab
        await tester.tap(find.text(t.order.filterAll).first);
        await tester.pumpAndSettle();

        expect(find.text('双鱼座'), findsOneWidget);
        expect(find.text('白羊座'), findsOneWidget);
        expect(find.text('流量包 50GB'), findsOneWidget);
      },
    );

    testWidgets('Search input filters orders by tradeNo', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Enter a tradeNo query matching only 白羊座
      await tester.enterText(find.byType(TextField), '202611050811');
      await tester.pumpAndSettle();

      expect(find.text('白羊座'), findsOneWidget);
      expect(find.text('双鱼座'), findsNothing);
      expect(find.text('流量包 50GB'), findsNothing);

      // Clear button clears search
      final clearBtn = find.byIcon(Icons.clear_rounded);
      expect(clearBtn, findsOneWidget);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      expect(find.text('白羊座'), findsOneWidget);
      expect(find.text('双鱼座'), findsOneWidget);
      expect(find.text('流量包 50GB'), findsOneWidget);
    });

    testWidgets('Shows empty state when no matching orders found', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '999999999999999');
      await tester.pumpAndSettle();

      expect(find.text('双鱼座'), findsNothing);
      expect(find.text('白羊座'), findsNothing);
      expect(find.textContaining(t.order.searchEmpty), findsOneWidget);
    });

    testWidgets(
      'Mobile narrow viewport (400x800) uses HTML vertical ticket layout',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildTestWidget(size: const Size(400, 800)));
        await tester.pumpAndSettle();

        expect(
          find.byWidgetPredicate(
            (w) => w is ClipPath && w.clipper is TicketCardClipper,
          ),
          findsNWidgets(3),
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is ClipPath && w.clipper is HorizontalTicketCardClipper,
          ),
          findsNothing,
        );
        expect(find.text('双鱼座'), findsOneWidget);
        expect(find.text('白羊座'), findsOneWidget);
        expect(find.text('流量包 50GB'), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop layout renders single-column horizontal tickets and minimalist header at 660x630 & 1024x768',
      (tester) async {
        for (final viewport in const [Size(660, 630), Size(1024, 768)]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(buildTestWidget(size: viewport));
          await tester.pumpAndSettle();

          // Uses horizontal ticket cards instead of two-column grid or vertical cards
          expect(
            find.byWidgetPredicate(
              (w) => w is ClipPath && w.clipper is HorizontalTicketCardClipper,
            ),
            findsNWidgets(3),
          );
          expect(
            find.byWidgetPredicate(
              (w) => w is ClipPath && w.clipper is TicketCardClipper,
            ),
            findsNothing,
          );

          // Single order per row: Y positions strictly increase downward
          final y1 = tester.getTopLeft(find.text('双鱼座')).dy;
          final y2 = tester.getTopLeft(find.text('白羊座')).dy;
          final y3 = tester.getTopLeft(find.text('流量包 50GB')).dy;
          expect(y1, lessThan(y2));
          expect(y2, lessThan(y3));

          // Minimalist header: title only, no refresh button or extra subtitle
          expect(find.text(t.order.pageTitle), findsOneWidget);
          expect(find.byIcon(Icons.refresh_rounded), findsNothing);

          // Full 25-digit order numbers are rendered cleanly
          expect(find.text('2026110510110953964048737'), findsOneWidget);
          expect(find.text('2026110508112368761429380'), findsOneWidget);
          expect(find.text('2026110609302145871036254'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'Desktop header shows back button + title when pushed and pops cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(900, 630);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final fakeApi = _FakeOrderService(testOrders);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith((ref) => _FakeGlobalStore()),
              orderListControllerProvider.overrideWith(
                (ref) => OrderListController(fakeApi),
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => TextButton(
                    onPressed: () => Navigator.of(ctx).push(
                      MaterialPageRoute(
                        builder: (_) => const NanoMyOrderPage(),
                      ),
                    ),
                    child: const Text('OpenOrders'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OpenOrders'));
        await tester.pumpAndSettle();

        final titleFinder = find.text(t.order.pageTitle);
        expect(titleFinder, findsOneWidget);
        final titleWidget = tester.widget<Text>(titleFinder);
        expect(titleWidget.style?.fontSize, 18);
        expect(titleWidget.style?.fontWeight, FontWeight.w700);
        expect(tester.getCenter(titleFinder).dx, closeTo(450, 12));

        final backIcon = find.byIcon(Icons.arrow_back_ios_new_rounded);
        expect(backIcon, findsOneWidget);
        expect(find.byIcon(Icons.refresh_rounded), findsNothing);

        await tester.tap(backIcon);
        await tester.pumpAndSettle();
        expect(find.text('OpenOrders'), findsOneWidget);
      },
    );

    testWidgets('Desktop ticket card handles mouse hover without errors', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 630);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildTestWidget(size: const Size(900, 630)));
      await tester.pumpAndSettle();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.text('白羊座')));
      await tester.pumpAndSettle();

      await gesture.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dark mode renders properly without error', (tester) async {
      await tester.pumpWidget(buildTestWidget(brightness: Brightness.dark));
      await tester.pumpAndSettle();

      expect(find.text('双鱼座'), findsOneWidget);
      expect(find.text('白羊座'), findsOneWidget);
      expect(find.text('流量包 50GB'), findsOneWidget);
    });

    testWidgets('Tapping order number triggers copy toast', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Tap the order number / copy text for first order
      final copyFinder = find.text('复制').first;
      await tester.tap(copyFinder);
      await tester.pump();

      // The toast text should appear
      expect(find.text(t.order.orderNoCopied), findsOneWidget);
    });

    testWidgets('Tapping cancel button shows confirmation dialog', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Cancel button is visible for pending order
      final cancelBtn = find.text(t.order.cancelOrder);
      expect(cancelBtn, findsOneWidget);

      await tester.tap(cancelBtn);
      await tester.pumpAndSettle();

      // Warning dialog appears
      expect(find.text(t.order.cancelWarning), findsOneWidget);

      // Tap cancel in dialog
      await tester.tap(find.text(t.general.cancel));
      await tester.pumpAndSettle();

      // Dialog dismissed
      expect(find.text(t.order.cancelWarning), findsNothing);
    });

    testWidgets(
      'Pending order action buttons are vertically aligned without offset',
      (tester) async {
        await tester.pumpWidget(buildTestWidget());
        await tester.pumpAndSettle();

        final cancelFinder = find.text(t.order.cancelOrder);
        final payFinder = find.text(t.order.pay);

        expect(cancelFinder, findsOneWidget);
        expect(payFinder, findsOneWidget);

        final cancelCenter = tester.getCenter(cancelFinder);
        final payCenter = tester.getCenter(payFinder);

        // Both buttons are horizontally adjacent and vertically aligned to the exact same Y center
        expect((cancelCenter.dy - payCenter.dy).abs(), lessThan(1.0));

        final cancelTop = tester.getTopLeft(cancelFinder).dy;
        final payTop = tester.getTopLeft(payFinder).dy;
        expect((cancelTop - payTop).abs(), lessThan(1.0));

        // Both button containers have identical height of 36.0px
        final cancelContainer = tester.widget<Container>(
          find.ancestor(
            of: cancelFinder,
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.constraints?.maxHeight == 36.0,
            ),
          ),
        );
        final payContainer = tester.widget<Container>(
          find.ancestor(
            of: payFinder,
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.constraints?.maxHeight == 36.0,
            ),
          ),
        );
        expect(cancelContainer.constraints?.maxHeight, equals(36.0));
        expect(payContainer.constraints?.maxHeight, equals(36.0));
      },
    );
  });
}
