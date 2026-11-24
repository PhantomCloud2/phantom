import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/store/create_order.dart';
import 'package:phantom/view/nano/pages/store/payment.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockPlanService implements PlanService {
  final Future<NyaResponse<String>> Function()? onCreateOrder;

  _MockPlanService({this.onCreateOrder});

  @override
  Future<NyaResponse<String>> createOrder(
    int planId,
    String period,
    String? couponCode,
  ) async {
    if (onCreateOrder != null) {
      return await onCreateOrder!();
    }
    return NyaResponse<String>(status: 'success', message: 'ok', data: 'TRADE123');
  }

  @override
  Future<NyaResponse<List<Plan>>> getPlans() async {
    return NyaResponse<List<Plan>>(
      status: 'success',
      message: 'ok',
      data: [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockOrderService implements OrderService {
  final List<Order> orders;
  final List<String> cancelledTradeNos = [];
  final Plan plan;

  _MockOrderService({
    required this.orders,
    required this.plan,
  });

  @override
  Future<NyaResponse<List<Order>>> getOrderList() async {
    return NyaResponse<List<Order>>(
      status: 'success',
      message: 'ok',
      data: orders,
    );
  }

  @override
  Future<NyaResponse<bool>> cancelOrder(String tradeNo) async {
    cancelledTradeNos.add(tradeNo);
    return NyaResponse<bool>(status: 'success', message: 'ok', data: true);
  }

  @override
  Future<NyaResponse<Order>> getOrderDetail(String tradeNo) async {
    return NyaResponse<Order>(
      status: 'success',
      message: 'ok',
      data: Order(
        planId: plan.id,
        type: 1,
        period: 'year_price',
        tradeNo: tradeNo,
        totalAmount: 30000,
        status: 0,
        commissionStatus: 0,
        commissionBalance: 0,
        createdAt: 1700000000,
        updatedAt: 1700000000,
        plan: plan,
      ),
    );
  }

  @override
  Future<NyaResponse<List<Payment>>> getPaymentMethod() async {
    return NyaResponse<List<Payment>>(
      status: 'success',
      message: 'ok',
      data: [
        Payment(
          id: 1,
          name: '支付宝',
          payment: 'Alipay',
          handlingFeeFixed: 0,
          handlingFeePercent: '0',
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockGlobalStore extends ChangeNotifier implements GlobalStore {
  final int _unpaidCount;
  bool fetchStatCalled = false;

  _MockGlobalStore({int unpaidCount = 0}) : _unpaidCount = unpaidCount;

  @override
  int get unpaidOrdersCount => _unpaidCount;

  @override
  Subscribe? get sub => null;

  @override
  bool get isLogin => true;

  @override
  UserCommonConfig? get uC => null;

  @override
  Future<void> fetchStat() async {
    fetchStatCalled = true;
  }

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

  final testPlan = Plan(
    id: 99,
    groupId: 1,
    transferEnable: 200,
    name: '极速黄金套餐',
    show: 1,
    sort: 1,
    renew: 1,
    content: '高速节点',
    monthPrice: 3000, // 30.00 元
    yearPrice: 30000, // 300.00 元
    resetTrafficMethod: 0,
    createdAt: 1700000000,
    updatedAt: 1700000000,
  );

  Order makeOrder(String tradeNo, int status) => Order(
        planId: testPlan.id,
        type: 1,
        period: 'month_price',
        tradeNo: tradeNo,
        totalAmount: 3000,
        status: status,
        commissionStatus: 0,
        commissionBalance: 0,
        createdAt: 1700000000,
        updatedAt: 1700000000,
        plan: testPlan,
      );

  DioException unpaidOrderError([String message = '您有未付款或开通中的订单，请稍后再试或将其取消']) =>
      DioException(
        requestOptions: RequestOptions(path: '/user/order/save'),
        response: Response(
          requestOptions: RequestOptions(path: '/user/order/save'),
          statusCode: 500,
          data: {'message': message},
        ),
      );

  Future<void> pumpCreateOrderPage(
    WidgetTester tester, {
    required _MockPlanService planService,
    required _MockGlobalStore globalStore,
    _MockOrderService? orderService,
    RouterConfig<Object>? routerConfig,
    String? initialCycle,
    DateTime? now,
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          planServiceProvider.overrideWithValue(planService),
          globalStoreProvider.overrideWith((_) => globalStore),
          if (orderService != null)
            orderServiceProvider.overrideWithValue(orderService),
        ],
        child: routerConfig != null
            ? MaterialApp.router(routerConfig: routerConfig)
            : MaterialApp(
                home: NanoCreateOrderPage(
                  plan: testPlan,
                  initialCycle: initialCycle,
                  now: now,
                ),
              ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('NanoCreateOrderPage does NOT display handling fee (手续费)', (tester) async {
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: _MockGlobalStore(),
    );

    // 确认界面渲染了订单确认信息
    expect(find.text('确认订单'), findsOneWidget);
    expect(find.text('极速黄金套餐'), findsWidgets);

    // 重点验证 1：二级界面尚未选择支付方式，严禁展示“支付手续费”
    expect(find.textContaining('手续费'), findsNothing);
    expect(find.textContaining('支付手续费'), findsNothing);
  });

  testWidgets('NanoCreateOrderPage uses two-column layout on PC wide window', (tester) async {
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: _MockGlobalStore(),
    );

    // 创建订单按钮固定在右栏，位于左栏优惠券输入框右侧，且在视口内
    final submitRect = tester.getRect(find.byType(ElevatedButton).last);
    final couponRect = tester.getRect(find.byType(TextField));
    expect(submitRect.left, greaterThan(couponRect.right));
    expect(submitRect.bottom, lessThanOrEqualTo(1200.0));
  });

  testWidgets('NanoCreateOrderPage shows unpaid dialog and navigates to order list on viewOrders', (tester) async {
    bool pushedOrderRoute = false;

    final mockPlanService = _MockPlanService(
      onCreateOrder: () async => throw unpaidOrderError('你有未完成的订单未支付'),
    );

    final router = GoRouter(
      initialLocation: '/create-order',
      routes: [
        GoRoute(
          path: '/create-order',
          builder: (context, state) => NanoCreateOrderPage(plan: testPlan),
        ),
        GoRoute(
          path: '/order',
          builder: (context, state) {
            pushedOrderRoute = true;
            return const Scaffold(body: Text('OrderListPage'));
          },
        ),
      ],
    );

    await pumpCreateOrderPage(
      tester,
      planService: mockPlanService,
      globalStore: _MockGlobalStore(),
      routerConfig: router,
    );

    // 点击创建订单按钮
    final submitButtonFinder = find.widgetWithText(ElevatedButton, '创建订单 ¥300.00');
    expect(submitButtonFinder, findsOneWidget);
    await tester.tap(submitButtonFinder);
    await tester.pumpAndSettle();

    // 重点验证 2：必须弹出统一的 NanoStatusAlertDialog，提示固定文案与「查看订单」「直接下单」按钮
    expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
    expect(find.byType(NanoHaloIcon), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(t.order.unpaidNotice), findsOneWidget); // 未完成订单提示
    expect(find.text(t.order.unpaidPrompt), findsOneWidget);
    expect(find.text(t.order.viewOrders), findsOneWidget); // 查看订单
    expect(find.text(t.order.directOrder), findsOneWidget); // 直接下单

    // 点击“查看订单”按钮
    await tester.tap(find.text(t.order.viewOrders));
    await tester.pumpAndSettle();

    // 验证弹窗已关闭且路由跳转到 /order
    expect(find.byType(NanoStatusAlertDialog), findsNothing);
    expect(pushedOrderRoute, isTrue);
    expect(find.text('OrderListPage'), findsOneWidget);
  });

  testWidgets('NanoCreateOrderPage directOrder cancels pending orders and resubmits', (tester) async {
    int createOrderCalls = 0;
    final mockPlanService = _MockPlanService(
      onCreateOrder: () async {
        createOrderCalls++;
        if (createOrderCalls == 1) {
          throw unpaidOrderError();
        }
        return NyaResponse<String>(
          status: 'success',
          message: 'ok',
          data: 'NEW_TRADE_999',
        );
      },
    );

    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: [
        makeOrder('OLD_PENDING_001', 0),
        makeOrder('OLD_COMPLETED_002', 3),
      ],
    );
    final mockGlobalStore = _MockGlobalStore();

    await pumpCreateOrderPage(
      tester,
      planService: mockPlanService,
      orderService: mockOrderService,
      globalStore: mockGlobalStore,
    );

    // 首次点击创建订单
    await tester.tap(find.widgetWithText(ElevatedButton, '创建订单 ¥300.00'));
    await tester.pumpAndSettle();

    expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
    expect(find.text(t.order.unpaidPrompt), findsOneWidget);

    // 点击“直接下单”
    await tester.tap(find.text(t.order.directOrder));
    await tester.pumpAndSettle();

    // 验证自动取消了待支付旧订单并提交了新订单，跳转至收银台
    expect(mockOrderService.cancelledTradeNos, ['OLD_PENDING_001']);
    expect(createOrderCalls, 2);
    expect(mockGlobalStore.fetchStatCalled, isTrue);
    expect(find.byType(NanoPaymentPage), findsOneWidget);

    // 卸载页面以清理收银台倒计时与轮询定时器
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoCreateOrderPage directOrder warns without looping when only processing order exists', (tester) async {
    int createOrderCalls = 0;
    final mockPlanService = _MockPlanService(
      onCreateOrder: () async {
        createOrderCalls++;
        throw unpaidOrderError();
      },
    );

    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: [makeOrder('PROCESSING_001', 1)],
    );

    await pumpCreateOrderPage(
      tester,
      planService: mockPlanService,
      orderService: mockOrderService,
      globalStore: _MockGlobalStore(),
    );

    await tester.tap(find.widgetWithText(ElevatedButton, '创建订单 ¥300.00'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.order.directOrder));
    await tester.pumpAndSettle();

    expect(mockOrderService.cancelledTradeNos, isEmpty);
    expect(createOrderCalls, 1);
    expect(find.byType(NanoStatusAlertDialog), findsNothing);
    expect(find.text(t.order.processingCannotAutoCancel), findsOneWidget);
  });

  group('NanoPeriodHelper days calculation tests', () {
    test('Calculates actual days in month for normal years and leap years', () {
      final expectedDays = {
        DateTime(2025, 1, 1): 31,
        DateTime(2025, 2, 15): 28,
        DateTime(2024, 2, 20): 29,
        DateTime(2000, 2, 1): 29,
        DateTime(1900, 2, 1): 28,
        DateTime(2026, 3, 31): 31,
        DateTime(2026, 4, 1): 30,
        DateTime(2026, 5, 10): 31,
        DateTime(2026, 6, 1): 30,
        DateTime(2026, 7, 20): 31,
        DateTime(2026, 8, 15): 31,
        DateTime(2026, 9, 1): 30,
        DateTime(2026, 10, 1): 31,
        DateTime(2026, 11, 20): 30,
        DateTime(2026, 12, 31): 31,
      };
      for (final entry in expectedDays.entries) {
        expect(NanoPeriodHelper.getDaysInCurrentMonth(entry.key), entry.value);
      }
    });

    test('getTitle and getOrderDescription format monthly days accurately', () async {
      await LocaleSettings.setLocale(AppLocale.zhCn);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.zhCn));

      expect(NanoPeriodHelper.getTitle('month_price', DateTime(2026, 11, 20)), '月付(30天)');
      expect(NanoPeriodHelper.getOrderDescription('month_price', DateTime(2026, 11, 20)), '月付 · 有效期 30 天');
      expect(NanoPeriodHelper.getTitle('month_price', DateTime(2025, 2, 5)), '月付(28天)');
      expect(NanoPeriodHelper.getOrderDescription('month_price', DateTime(2025, 2, 5)), '月付 · 有效期 28 天');
      expect(NanoPeriodHelper.getTitle('month_price', DateTime(2024, 2, 5)), '月付(29天)');
      expect(NanoPeriodHelper.getOrderDescription('month_price', DateTime(2024, 2, 5)), '月付 · 有效期 29 天');
      expect(NanoPeriodHelper.getTitle('month_price', DateTime(2026, 12, 25)), '月付(31天)');
      expect(NanoPeriodHelper.getOrderDescription('month_price', DateTime(2026, 12, 25)), '月付 · 有效期 31 天');

      await LocaleSettings.setLocale(AppLocale.en);
      expect(NanoPeriodHelper.getTitle('month_price', DateTime(2026, 11, 20)), 'Monthly (30 Days)');
      expect(NanoPeriodHelper.getOrderDescription('month_price', DateTime(2026, 11, 20)), 'Monthly · Valid for 30 days');
      expect(NanoPeriodHelper.getTitle('month_price', DateTime(2025, 2, 5)), 'Monthly (28 Days)');
      expect(NanoPeriodHelper.getOrderDescription('month_price', DateTime(2025, 2, 5)), 'Monthly · Valid for 28 days');
    });
  });

  testWidgets('NanoCreateOrderPage forwards now date to dynamic monthly days label in zh_CN and en', (tester) async {
    addTearDown(() => LocaleSettings.setLocale(AppLocale.zhCn));

    await LocaleSettings.setLocale(AppLocale.zhCn);
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: _MockGlobalStore(),
      initialCycle: 'month',
      now: DateTime(2026, 11, 20),
    );
    expect(find.text('月付(30天)'), findsOneWidget);
    expect(find.text('到期后可续费'), findsOneWidget);

    await LocaleSettings.setLocale(AppLocale.en);
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: _MockGlobalStore(),
      initialCycle: 'month',
      now: DateTime(2025, 2, 14),
    );
    expect(find.text('Monthly (28 Days)'), findsOneWidget);
    expect(find.text('Renewable upon expiration'), findsOneWidget);
  });
}
