import 'dart:async';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/store/create_order.dart';
import 'package:phantom/view/nano/pages/store/payment.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

class _MockPlanService implements PlanService {
  final Future<NyaResponse<String>> Function()? onCreateOrder;
  final Coupon? coupon;
  final List<String> submittedPeriods = [];

  _MockPlanService({this.onCreateOrder, this.coupon});

  @override
  Future<NyaResponse<Coupon>> getDiscount(String code, int planId) async {
    return NyaResponse<Coupon>(
      status: 'success',
      message: 'ok',
      data: coupon ??
          Coupon(
            id: 1,
            code: code,
            name: 'TestCoupon',
            type: 1,
            value: 100,
            show: 1,
            startedAt: 0,
            endedAt: 9999999999,
            createdAt: 0,
            updatedAt: 0,
          ),
    );
  }

  @override
  Future<NyaResponse<String>> createOrder(
    int planId,
    String period,
    String? couponCode,
  ) async {
    submittedPeriods.add(period);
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
  final int detailStatus;
  final String detailPeriod;
  final double detailTotalAmount;
  final double? detailHandlingAmount;
  final double? detailDiscountAmount;
  final double? detailBalanceAmount;
  final dynamic detailSurplusAmount;
  final dynamic detailRefundAmount;
  final int? detailPaymentId;
  final List<Payment>? paymentMethods;
  final Future<List<Payment>> Function()? onGetPaymentMethod;
  final Future<CheckOrderResponse> Function()? onCheckOrder;
  final Future<Order> Function()? onGetOrderDetail;

  _MockOrderService({
    required this.orders,
    required this.plan,
    this.detailStatus = 0,
    this.detailPeriod = 'year_price',
    this.detailTotalAmount = 30000,
    this.detailHandlingAmount,
    this.detailDiscountAmount,
    this.detailBalanceAmount,
    this.detailSurplusAmount,
    this.detailRefundAmount,
    this.detailPaymentId,
    this.paymentMethods,
    this.onGetPaymentMethod,
    this.onCheckOrder,
    this.onGetOrderDetail,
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
    final order = onGetOrderDetail != null
        ? await onGetOrderDetail!()
        : Order(
            planId: plan.id,
            paymentId: detailPaymentId,
            type: 1,
            period: detailPeriod,
            tradeNo: tradeNo,
            totalAmount: detailTotalAmount,
            handlingAmount: detailHandlingAmount,
            discountAmount: detailDiscountAmount,
            balanceAmount: detailBalanceAmount,
            surplusAmount: detailSurplusAmount,
            refundAmount: detailRefundAmount,
            status: detailStatus,
            commissionStatus: 0,
            commissionBalance: 0,
            createdAt: 1700000000,
            updatedAt: 1700000000,
            plan: plan,
          );
    return NyaResponse<Order>(
      status: 'success',
      message: 'ok',
      data: order,
    );
  }

  @override
  Future<NyaResponse<List<Payment>>> getPaymentMethod() async {
    final data = onGetPaymentMethod != null
        ? await onGetPaymentMethod!()
        : (paymentMethods ??
            [
              Payment(
                id: 1,
                name: '支付宝',
                payment: 'Alipay',
                handlingFeeFixed: 0,
                handlingFeePercent: '0',
              ),
            ]);
    return NyaResponse<List<Payment>>(
      status: 'success',
      message: 'ok',
      data: data,
    );
  }

  @override
  Future<CheckOrderResponse> checkOrder(String tradeNo, int paymentId) async {
    if (onCheckOrder != null) {
      return await onCheckOrder!();
    }
    return CheckOrderResponse(data: null, type: 1);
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
    required FakeGlobalStore globalStore,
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

  testWidgets('NanoCreateOrderPage uses two-column layout on PC wide window without handling fee', (tester) async {
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: FakeGlobalStore(),
    );

    expect(find.text('确认订单'), findsOneWidget);
    expect(find.text('极速黄金套餐'), findsWidgets);
    expect(find.textContaining('手续费'), findsNothing);
    expect(find.textContaining('支付手续费'), findsNothing);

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
      globalStore: FakeGlobalStore(),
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
    final mockGlobalStore = FakeGlobalStore();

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
      globalStore: FakeGlobalStore(),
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
      globalStore: FakeGlobalStore(),
      initialCycle: 'month',
      now: DateTime(2026, 11, 20),
    );
    expect(find.text('月付(30天)'), findsOneWidget);
    expect(find.text('到期后可续费'), findsOneWidget);

    await LocaleSettings.setLocale(AppLocale.en);
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: FakeGlobalStore(),
      initialCycle: 'month',
      now: DateTime(2025, 2, 14),
    );
    expect(find.text('Monthly (28 Days)'), findsOneWidget);
    expect(find.text('Renewable upon expiration'), findsOneWidget);
  });

  testWidgets('NanoPaymentPage success bottom sheet does not overflow on short viewports', (tester) async {
    tester.view.physicalSize = const Size(440, 590);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: const [],
      detailStatus: 3, // 已完成支付，触发 _showSuccessSheet
    );
    final mockGlobalStore = FakeGlobalStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => mockGlobalStore),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'PAID_TRADE_001',
            plan: testPlan,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.store.cashier.paySuccess), findsOneWidget);
    expect(find.text(t.store.cashier.backToStore), findsOneWidget);

    // 验证极矮窗口下仍可通过滚动容器正常渲染而不发生 RenderFlex overflow
    tester.view.physicalSize = const Size(440, 280);
    await tester.pumpAndSettle();
    expect(find.text(t.store.cashier.paySuccess), findsOneWidget);

    // 卸载页面以清理倒计时定时器
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage success bottom sheet displays actual paid amount and method instead of yearPrice fallback', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan, // monthPrice = 30.00, yearPrice = 300.00
      orders: const [],
      detailStatus: 3, // 已完成
      detailPeriod: 'month_price',
      detailTotalAmount: 0, // 优惠券抵扣后实付 ¥0.00
      detailHandlingAmount: 0,
      detailPaymentId: 2,
      paymentMethods: [
        Payment(
          id: 1,
          name: '支付宝',
          payment: 'Alipay',
          handlingFeeFixed: 0,
          handlingFeePercent: '3',
        ),
        Payment(
          id: 2,
          name: '微信',
          payment: 'Wechat',
          handlingFeeFixed: 0,
          handlingFeePercent: '0',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'PAID_MONTHLY_001',
            plan: testPlan,
            cycleLabel: '月付',
            basePrice: 30.0,
            couponDiscount: 30.0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.store.cashier.paySuccess), findsOneWidget);
    expect(find.textContaining('月付'), findsWidgets);
    expect(find.textContaining('微信'), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('实付金额：¥0.00'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('300.00'),
      ),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage success bottom sheet includes order handling fee in actual paid amount', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: const [],
      detailStatus: 3,
      detailPeriod: 'month_price',
      detailTotalAmount: 3000, // 30.00
      detailHandlingAmount: 150, // 1.50
      detailPaymentId: 1,
      paymentMethods: [
        Payment(
          id: 1,
          name: '支付宝',
          payment: 'Alipay',
          handlingFeeFixed: 0,
          handlingFeePercent: '5',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'PAID_MONTHLY_FEE_002',
            plan: testPlan,
            cycleLabel: '月付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('实付金额：¥31.50'),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoCreateOrderPage keeps year_price when monthly-only coupon is rejected and submits year_price', (tester) async {
    final monthlyOnlyCoupon = Coupon(
      id: 7,
      code: 'MONTH1',
      name: '仅月付券',
      type: 1,
      value: 100,
      show: 1,
      limitPeriod: ['month_price'],
      startedAt: 0,
      endedAt: 9999999999,
      createdAt: 0,
      updatedAt: 0,
    );
    final planService = _MockPlanService(coupon: monthlyOnlyCoupon);
    final orderService = _MockOrderService(
      plan: testPlan,
      orders: const [],
      detailPeriod: 'year_price',
      detailTotalAmount: 30000,
    );

    await pumpCreateOrderPage(
      tester,
      planService: planService,
      globalStore: FakeGlobalStore(),
      orderService: orderService,
      initialCycle: 'year',
    );

    await tester.enterText(find.byType(TextField), 'MONTH1');
    await tester.tap(find.text(t.store.coupon.apply));
    await tester.pumpAndSettle();

    expect(find.text(t.store.coupon.invalidPeriodToast), findsOneWidget);

    // Wait for SnackBar to dismiss so it doesn't obscure the bottom submit button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('创建订单'));
    await tester.pumpAndSettle();

    expect(planService.submittedPeriods, ['year_price']);
    expect(find.byType(NanoPaymentPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage shows loading placeholder instead of mockMethods before payment methods load', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final methodsCompleter = Completer<List<Payment>>();
    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'year_price',
      detailTotalAmount: 30000,
      onGetPaymentMethod: () => methodsCompleter.future,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'LOADING_METHODS_001',
            plan: testPlan,
            cycleLabel: '年付',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text(t.store.cashier.loadingPayMethods), findsOneWidget);
    expect(find.text('支付宝'), findsNothing);
    expect(find.text('微信支付'), findsNothing);
    expect(find.text('银联卡支付'), findsNothing);

    methodsCompleter.complete([
      Payment(
        id: 8,
        name: '字节跳动',
        payment: 'Bytedance',
        handlingFeeFixed: 0,
        handlingFeePercent: '0',
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text(t.store.cashier.loadingPayMethods), findsNothing);
    expect(find.text('字节跳动'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage submittingRedirect snackbar floats above the bottom pay button', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final checkoutCompleter = Completer<CheckOrderResponse>();
    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'year_price',
      detailTotalAmount: 30000,
      onCheckOrder: () => checkoutCompleter.future,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'REDIRECT_SNACKBAR_001',
            plan: testPlan,
            cycleLabel: '年付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final payBtnFinder = find.byType(ElevatedButton);
    expect(payBtnFinder, findsOneWidget);
    final payBtnRect = tester.getRect(payBtnFinder);

    await tester.tap(payBtnFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final snackFinder = find.text(t.store.cashier.submittingRedirect);
    expect(snackFinder, findsOneWidget);
    final snackCardFinder = find.ancestor(
      of: snackFinder,
      matching: find.byType(Material),
    ).first;
    final snackRect = tester.getRect(snackCardFinder);

    // 提示窗应位于底部支付按钮上方，留出清晰间距且不遮挡按钮
    expect(snackRect.bottom, lessThan(payBtnRect.top - 8));

    checkoutCompleter.complete(
      CheckOrderResponse(data: null, type: 1),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoCreateOrderPage hides reset pack option when plan.resetPrice is null', (tester) async {
    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: FakeGlobalStore(),
      initialCycle: 'month',
    );

    expect(find.text(t.store.orderConfirm.resetPack), findsNothing);
    expect(find.textContaining('15.00'), findsNothing);
  });

  testWidgets('NanoCreateOrderPage does not fabricate order for plan id 102 on createOrder timeout', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final plan102 = Plan(
      id: 102,
      groupId: 1,
      transferEnable: 280,
      name: '白羊座',
      show: 1,
      sort: 2,
      renew: 1,
      content: '4台设备',
      monthPrice: 2800,
      yearPrice: 26880,
      resetTrafficMethod: 0,
      createdAt: 1700000000,
      updatedAt: 1700000000,
    );
    final mockPlanService = _MockPlanService(
      onCreateOrder: () async => throw const OperationException(FailureKind.timeout),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          planServiceProvider.overrideWithValue(mockPlanService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoCreateOrderPage(plan: plan102),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, '创建订单 ¥268.80'));
    await tester.pumpAndSettle();

    expect(find.byType(NanoPaymentPage), findsNothing);
    expect(
      find.text(describeError(const OperationException(FailureKind.timeout))),
      findsOneWidget,
    );
  });

  testWidgets('NanoPaymentPage shows retry state without default plan or price when order detail times out', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockOrderService = _MockOrderService(
      plan: testPlan,
      orders: const [],
      onGetOrderDetail: () async => throw const OperationException(FailureKind.timeout),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: const MaterialApp(
          home: NanoPaymentPage(tradeNo: 'TIMEOUT_ORDER_001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.general.loadFailed), findsOneWidget);
    expect(find.text(t.general.retry), findsOneWidget);
    expect(find.textContaining('白羊座'), findsNothing);
    expect(find.textContaining('268.80'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoCreateOrderPage does not display estimated current plan deduction', (tester) async {
    final currentPlan = Plan(
      id: 999,
      groupId: 1,
      transferEnable: 100,
      name: '白银套餐',
      show: 1,
      sort: 1,
      renew: 1,
      content: '基础节点',
      monthPrice: 1000, // 10.00 元/月
      yearPrice: 10000,
      resetTrafficMethod: 0,
      createdAt: 1700000000,
      updatedAt: 1700000000,
    );
    final futureExpiredAt =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400 * 365;
    final activeSub = Subscribe(
      planId: currentPlan.id,
      token: 'sub-token',
      expiredAt: futureExpiredAt,
      u: 0,
      d: 0,
      transferEnable: 100,
      email: 'test@example.com',
      uuid: 'sub-uuid',
      plan: currentPlan,
      subscribeUrl: 'https://example.com/sub',
      resetDay: null,
    );

    await pumpCreateOrderPage(
      tester,
      planService: _MockPlanService(),
      globalStore: FakeGlobalStore(sub: activeSub),
    );

    expect(find.text('原套餐抵扣'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, '创建订单 ¥300.00'), findsOneWidget);
  });

  testWidgets('NanoPaymentPage displays original goods amount and balance refund when deduction exceeds item price', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan, // monthPrice = 3000 (¥30.00)
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'month_price',
      detailTotalAmount: 0, // 抵扣后实付 ¥0.00
      detailSurplusAmount: 10200, // 原套餐抵扣 ¥102.00
      detailRefundAmount: 7200, // 退款至余额 ¥72.00
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'SURPLUS_REFUND_001',
            plan: testPlan,
            cycleLabel: '月付',
            basePrice: 30.0,
            totalAmount: 30.0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.store.bill.goodsAmount), findsOneWidget);
    expect(find.text('¥30.00'), findsOneWidget);
    expect(find.text(t.store.bill.planDeduct), findsOneWidget);
    expect(find.text('-¥102.00'), findsOneWidget);
    expect(find.text(t.store.bill.refundToBalance), findsOneWidget);
    expect(find.text('+¥72.00'), findsOneWidget);
    expect(find.text(t.store.bill.actualPay), findsOneWidget);
    expect(find.text('提交支付 ¥0.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage hides refund row when server refund_amount is null and reconstructs goods amount if period price is missing', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    // 1. 当服务端 refund_amount 为 null 或 0 时，不凭空展示退款行
    final noRefundOrderService = _MockOrderService(
      plan: testPlan, // monthPrice = 3000 (¥30.00)
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'month_price',
      detailTotalAmount: 0,
      detailSurplusAmount: 10200, // ¥102.00
      detailRefundAmount: null,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(noRefundOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'NO_REFUND_002',
            plan: testPlan,
            cycleLabel: '月付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('¥30.00'), findsOneWidget);
    expect(find.text('-¥102.00'), findsOneWidget);
    expect(find.text(t.store.bill.refundToBalance), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    // 2. 当套餐对应周期原价已移除（goodsAmountInYuan == null）时，仍能根据订单金额与抵扣反推原价 ¥30.00
    final missingPriceOrderService = _MockOrderService(
      plan: testPlan, // quarterPrice == null
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'quarter_price',
      detailTotalAmount: 0,
      detailSurplusAmount: 10200, // ¥102.00
      detailRefundAmount: 7200, // ¥72.00
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(missingPriceOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'RECONSTRUCT_PRICE_002B',
            plan: testPlan,
            cycleLabel: '季付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('¥30.00'), findsOneWidget);
    expect(find.text('-¥102.00'), findsOneWidget);
    expect(find.text(t.store.bill.refundToBalance), findsOneWidget);
    expect(find.text('+¥72.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage hides refund row when deduction is less than item price', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan, // monthPrice = 3000 (¥30.00)
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'month_price',
      detailTotalAmount: 2000, // ¥20.00
      detailSurplusAmount: 1000, // ¥10.00
      detailRefundAmount: null,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'SURPLUS_PARTIAL_003',
            plan: testPlan,
            cycleLabel: '月付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('¥30.00'), findsOneWidget);
    expect(find.text('-¥10.00'), findsOneWidget);
    expect(find.text(t.store.bill.balanceDeduct), findsNothing);
    expect(find.text(t.store.bill.refundToBalance), findsNothing);
    expect(find.text('¥20.00'), findsOneWidget);
    expect(find.text('提交支付 ¥20.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage accounts for coupon discount when computing balance refund', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan, // monthPrice = 3000 (¥30.00)
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'month_price',
      detailTotalAmount: 0,
      detailDiscountAmount: 500, // 优惠券 ¥5.00
      detailSurplusAmount: 3000, // 原套餐抵扣 ¥30.00
      detailRefundAmount: 500, // 退款至余额 ¥5.00
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'SURPLUS_COUPON_004',
            plan: testPlan,
            cycleLabel: '月付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('¥30.00'), findsOneWidget);
    expect(find.text('-¥30.00'), findsOneWidget);
    expect(find.text('-¥5.00'), findsOneWidget);
    expect(find.text(t.store.bill.refundToBalance), findsOneWidget);
    expect(find.text('+¥5.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('NanoPaymentPage displays balance deduction row when order has balance_amount', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final mockOrderService = _MockOrderService(
      plan: testPlan, // monthPrice = 3000 (¥30.00)
      orders: const [],
      detailStatus: 0,
      detailPeriod: 'month_price',
      detailTotalAmount: 1800, // 实付 ¥18.00
      detailBalanceAmount: 1200, // 余额抵扣 ¥12.00
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderServiceProvider.overrideWithValue(mockOrderService),
          globalStoreProvider.overrideWith((_) => FakeGlobalStore()),
        ],
        child: MaterialApp(
          home: NanoPaymentPage(
            tradeNo: 'BALANCE_DEDUCT_005',
            plan: testPlan,
            cycleLabel: '月付',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('¥30.00'), findsOneWidget);
    expect(find.text(t.store.bill.balanceDeduct), findsOneWidget);
    expect(find.text('-¥12.00'), findsOneWidget);
    expect(find.text('¥18.00'), findsOneWidget);
    expect(find.text('提交支付 ¥18.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
