import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/store/index.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

Plan createTestPlan({
  required int id,
  required String name,
  int? capacityLimit,
  int renew = 1,
  int? monthPrice = 2000,
  int? yearPrice = 20000,
}) {
  return Plan(
    id: id,
    groupId: 1,
    transferEnable: 100,
    name: name,
    show: 1,
    sort: 1,
    renew: renew,
    content: '5台设备 不限速',
    monthPrice: monthPrice,
    yearPrice: yearPrice,
    resetTrafficMethod: 0,
    capacityLimit: capacityLimit,
    createdAt: 1700000000,
    updatedAt: 1700000000,
  );
}

class _FakePlanService implements PlanService {
  final List<Plan> _plans;
  final Future<List<Plan>> Function()? onGetPlans;
  _FakePlanService(this._plans, {this.onGetPlans});

  @override
  Future<NyaResponse<List<Plan>>> getPlans() async {
    final data = onGetPlans != null ? await onGetPlans!() : _plans;
    return NyaResponse<List<Plan>>(
      status: 'success',
      message: 'ok',
      data: data,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Plan Model - isCapacityFull & isSoldOutFor Tests', () {
    test('capacityLimit is null -> not full and not sold out', () {
      final plan = createTestPlan(id: 1, name: '无限额套餐', capacityLimit: null);
      expect(plan.isCapacityFull, isFalse);
      expect(plan.isSoldOutFor(), isFalse);
      expect(plan.isSoldOutFor(currentPlanId: 1), isFalse);
      expect(plan.isSoldOutFor(currentPlanId: 2), isFalse);
    });

    test('capacityLimit > 0 -> has remaining slots, not sold out', () {
      final plan = createTestPlan(id: 2, name: '有名额套餐', capacityLimit: 10);
      expect(plan.isCapacityFull, isFalse);
      expect(plan.isSoldOutFor(), isFalse);
      expect(plan.isSoldOutFor(currentPlanId: 99), isFalse);
    });

    test('capacityLimit <= 0 -> full/sold out for new users, renewable if renew == 1', () {
      for (final limit in [0, -2]) {
        final plan = createTestPlan(
          id: limit == 0 ? 3 : 4,
          name: limit == 0 ? '已满额套餐' : '超员套餐',
          capacityLimit: limit,
          renew: 1,
        );
        expect(plan.isCapacityFull, isTrue);

        // 新购或换购其他套餐 -> 售罄
        expect(plan.isSoldOutFor(), isTrue);
        expect(plan.isSoldOutFor(currentPlanId: 99), isTrue);

        // 当前持有该套餐且允许续费的用户 -> 允许续费，不视为售罄
        expect(plan.isSoldOutFor(currentPlanId: plan.id), isFalse);
      }
    });

    test('capacityLimit == 0 but renew == 0 -> sold out even for current subscribers', () {
      final plan = createTestPlan(id: 5, name: '不可续费套餐', capacityLimit: 0, renew: 0);
      expect(plan.isCapacityFull, isTrue);
      expect(plan.isSoldOutFor(currentPlanId: 5), isTrue);
    });
  });

  group('NanoPlanMeta Locale Cache Tests', () {
    test('NanoPlanMeta cache invalidates on locale switch', () async {
      addTearDown(() => LocaleSettings.setLocale(AppLocale.zhCn));
      final testPlan = createTestPlan(
        id: 999,
        name: '金牛座 - 极速稳健',
        monthPrice: 2500,
        yearPrice: 24000,
        capacityLimit: 10,
      );

      // Chinese locale
      await LocaleSettings.setLocale(AppLocale.zhCn);
      final metaZh = NanoPlanMeta.fromPlan(testPlan);
      expect(metaZh.discountChipLabel, '8折');
      expect(metaZh.tagline, '平稳大容量 · 坚如磐石');
      expect(metaZh.speedText, '不限速');

      // English locale
      await LocaleSettings.setLocale(AppLocale.en);
      final metaEn = NanoPlanMeta.fromPlan(testPlan);
      expect(metaEn.discountChipLabel, '20% OFF');
      expect(metaEn.tagline, 'Stable High Capacity · Rock Solid');
      expect(metaEn.speedText, 'Unlimited');
    });

    test('NanoPlanMeta does not fabricate resetPrice when backend omits it', () {
      final plan = createTestPlan(
        id: 201,
        name: '自定义套餐',
        monthPrice: 3000,
        yearPrice: 30000,
      );
      final meta = NanoPlanMeta.fromPlan(plan);
      expect(meta.hasResetPrice, isFalse);
      expect(meta.resetPrice, 0.0);
    });
  });

  group('NanoStorePage - UI & Sold Out Tests', () {
    Future<void> pumpStorePage(
      WidgetTester tester, {
      required List<Plan> plans,
      Subscribe? sub,
      Size size = const Size(800, 1200),
      Key? key,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          key: key,
          overrides: [
            planServiceProvider.overrideWithValue(_FakePlanService(plans)),
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore(sub: sub)),
          ],
          child: const MaterialApp(home: NanoStorePage()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('CTA button completely clears NanoBottomNav when scrolled to bottom', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetPadding();
      });

      final fakePlanService = _FakePlanService(sampleNanoPlans);
      final store = FakeGlobalStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakePlanService),
            globalStoreProvider.overrideWith((ref) => store),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: NanoResponsiveLayout(
                selectedIndex: 0,
                currentPath: '/store',
                child: NanoStorePage(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final scrollableFinder = find.byType(Scrollable);
      expect(scrollableFinder, findsWidgets);

      // Scroll to the very bottom
      await tester.drag(scrollableFinder.first, const Offset(0, -3000));
      await tester.pump(const Duration(milliseconds: 100));

      // Locate CTA button (mockPlans defaults to 白羊座 ¥268.80 once plans load)
      final ctaFinder = find.widgetWithText(ElevatedButton, '去结算 ¥268.80');
      expect(ctaFinder, findsOneWidget);
      final ctaRect = tester.getRect(ctaFinder);

      // Locate Bottom Nav Pill Container
      final bottomNavFinder = find.byType(NanoBottomNav);
      expect(bottomNavFinder, findsOneWidget);
      final pillFinder = find.descendant(
        of: bottomNavFinder,
        matching: find.byWidgetPredicate((w) => w is ClipRRect && w.borderRadius == BorderRadius.circular(30)),
      );
      expect(pillFinder, findsOneWidget);
      final pillRect = tester.getRect(pillFinder);

      // CTA button's bottom must be strictly above the pill container's top edge with clearance
      expect(ctaRect.bottom, lessThan(pillRect.top));
      final clearance = pillRect.top - ctaRect.bottom;
      expect(clearance, greaterThanOrEqualTo(15.0));
    });

    testWidgets('CTA button reflects sold-out, renewal, and available plan states', (tester) async {
      final soldOutPlan = createTestPlan(
        id: 101,
        name: '白羊座',
        capacityLimit: 0,
        renew: 1,
        yearPrice: 24000,
      );
      final activeSub = Subscribe(
        planId: 101,
        token: 'test_token',
        u: 1024,
        d: 1024,
        transferEnable: 100 * 1024 * 1024 * 1024,
        email: 'test@example.com',
        uuid: 'uuid-1',
        plan: soldOutPlan,
        subscribeUrl: 'https://example.com/sub',
        resetDay: null,
      );
      final availablePlan = createTestPlan(
        id: 102,
        name: '白羊座',
        capacityLimit: 50,
        yearPrice: 24000,
      );

      // 1. Sold-out plan for new user -> disabled "已售罄"
      await pumpStorePage(
        tester,
        key: const ValueKey('store-sold-out'),
        plans: [soldOutPlan],
      );
      expect(find.text('已售罄'), findsWidgets);
      expect(find.text('该套餐已达最大容纳人数，当前已售罄'), findsOneWidget);
      final soldOutBtn = find.widgetWithText(ElevatedButton, '已售罄');
      expect(soldOutBtn, findsOneWidget);
      expect(tester.widget<ElevatedButton>(soldOutBtn).onPressed, isNull);

      // 2. Active subscriber on sold-out plan -> enabled "续费 ¥240.00"
      await pumpStorePage(
        tester,
        key: const ValueKey('store-renew'),
        plans: [soldOutPlan],
        sub: activeSub,
      );
      final renewBtn = find.widgetWithText(ElevatedButton, '续费 ¥240.00');
      expect(renewBtn, findsOneWidget);
      expect(tester.widget<ElevatedButton>(renewBtn).onPressed, isNotNull);

      // 3. Available plan -> enabled "去结算 ¥240.00"
      await pumpStorePage(
        tester,
        key: const ValueKey('store-available'),
        plans: [availablePlan],
      );
      final buyBtn = find.widgetWithText(ElevatedButton, '去结算 ¥240.00');
      expect(buyBtn, findsOneWidget);
      expect(tester.widget<ElevatedButton>(buyBtn).onPressed, isNotNull);
    });

    testWidgets('PC wide window uses left-select / right-detail split layout and handles 640x630 without overflow', (tester) async {
      // 默认桌面窗口 900×630（此处无侧栏，直接以内容区 900 宽验证）
      final plans = [
        createTestPlan(id: 1, name: '猎户座', yearPrice: 17280, monthPrice: 1800),
        createTestPlan(id: 2, name: '白羊座', yearPrice: 26880, monthPrice: 2800),
        createTestPlan(id: 3, name: '双鱼座', yearPrice: 46080, monthPrice: 4800),
        createTestPlan(id: 4, name: '射手座', yearPrice: 84480, monthPrice: 8800),
      ];

      await pumpStorePage(tester, plans: plans, size: const Size(900, 630));

      // 购买按钮与套餐网格同屏可见（无需滚动），且位于套餐网格右侧
      final ctaFinder = find.byType(ElevatedButton);
      expect(ctaFinder, findsOneWidget);
      final ctaRect = tester.getRect(ctaFinder);
      expect(ctaRect.bottom, lessThanOrEqualTo(630.0));

      final planCardRect = tester.getRect(find.text('猎户座').first);
      expect(ctaRect.left, greaterThan(planCardRect.right));

      // 点击左侧套餐，右侧规格实时联动
      await tester.tap(find.text('射手座').first);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ElevatedButton, '去结算 ¥844.80'), findsOneWidget);

      // 缩窄至最小分栏宽度 640x518（对应 720p 默认窗口内容区）与售罄提示时无溢出
      tester.view.physicalSize = const Size(640, 518);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 缩窄至 800x500 最小窗口对应内容区（560x460）回退单列时无溢出
      tester.view.physicalSize = const Size(560, 460);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('sold-out notice and CTA button fit cleanly in narrow 640px 2-column split', (tester) async {
      final plans = [
        createTestPlan(id: 1, name: '白羊座', yearPrice: 26880, monthPrice: 2800, capacityLimit: 0),
        createTestPlan(id: 2, name: '金牛座', yearPrice: 36880, monthPrice: 3800),
      ];

      await pumpStorePage(tester, plans: plans, size: const Size(640, 518));
      expect(find.text(t.store.soldOut), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('first load timeout shows retry state without any default plans or prices, and recovers on retry', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      int calls = 0;
      final realPlan = createTestPlan(
        id: 501,
        name: '专属云套餐',
        monthPrice: 5500,
        yearPrice: 55000,
      );
      final fakeService = _FakePlanService(
        const [],
        onGetPlans: () async {
          calls++;
          if (calls == 1) {
            throw const OperationException(FailureKind.timeout);
          }
          return [realPlan];
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakeService),
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore()),
          ],
          child: const MaterialApp(home: NanoStorePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.general.loadFailed), findsOneWidget);
      expect(
        find.text(describeError(const OperationException(FailureKind.timeout))),
        findsOneWidget,
      );
      expect(find.text(t.general.retry), findsOneWidget);

      for (final forbidden in [
        '猎户座',
        '白羊座',
        '双鱼座',
        '射手座',
        '172.80',
        '268.80',
        '460.80',
        '844.80',
        '18.00',
        '28.00',
        '48.00',
        '88.00',
      ]) {
        expect(find.textContaining(forbidden), findsNothing);
      }

      await tester.tap(find.text(t.general.retry));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('专属云套餐'), findsWidgets);
      expect(find.widgetWithText(ElevatedButton, '去结算 ¥550.00'), findsOneWidget);
    });

    testWidgets('empty API plan list shows empty state instead of default plans or prices', (tester) async {
      await pumpStorePage(tester, plans: const []);

      expect(find.text(t.store.emptyPlans), findsOneWidget);
      expect(find.text(t.store.emptyPlansDesc), findsOneWidget);
      expect(find.text(t.store.refresh), findsOneWidget);
      expect(find.textContaining('猎户座'), findsNothing);
      expect(find.textContaining('白羊座'), findsNothing);
      expect(find.textContaining('268.80'), findsNothing);
    });

    testWidgets('refresh timeout after empty API plan list shows retry error state instead of staying on empty state', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      int calls = 0;
      final fakeService = _FakePlanService(
        const [],
        onGetPlans: () async {
          calls++;
          if (calls == 1) {
            return const [];
          }
          throw const OperationException(FailureKind.timeout);
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakeService),
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore()),
          ],
          child: const MaterialApp(home: NanoStorePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.store.emptyPlans), findsOneWidget);
      expect(find.text(t.store.refresh), findsOneWidget);

      await tester.tap(find.text(t.store.refresh));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text(t.general.loadFailed), findsOneWidget);
      expect(
        find.text(describeError(const OperationException(FailureKind.timeout))),
        findsOneWidget,
      );
      expect(find.text(t.general.retry), findsOneWidget);
      expect(find.text(t.store.emptyPlans), findsNothing);
    });

    testWidgets('refresh timeout preserves already-loaded real plans and shows error snackbar', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      int calls = 0;
      final realPlan = createTestPlan(
        id: 502,
        name: '真实套餐A',
        monthPrice: 3900,
        yearPrice: 39000,
      );
      final fakeService = _FakePlanService(
        const [],
        onGetPlans: () async {
          calls++;
          if (calls == 1) {
            return [realPlan];
          }
          throw const OperationException(FailureKind.timeout);
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakeService),
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore()),
          ],
          child: const MaterialApp(home: NanoStorePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('真实套餐A'), findsWidgets);
      expect(find.widgetWithText(ElevatedButton, '去结算 ¥390.00'), findsOneWidget);

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('真实套餐A'), findsWidgets);
      expect(find.widgetWithText(ElevatedButton, '去结算 ¥390.00'), findsOneWidget);
      expect(
        find.text(describeError(const OperationException(FailureKind.timeout))),
        findsOneWidget,
      );
      expect(find.textContaining('268.80'), findsNothing);
    });
  });
}
