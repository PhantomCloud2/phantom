import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/store/index.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  _FakePlanService(this._plans);

  @override
  Future<NyaResponse<List<Plan>>> getPlans() async {
    return NyaResponse<List<Plan>>(
      status: 'success',
      message: 'ok',
      data: _plans,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  final Subscribe? _sub;
  _FakeGlobalStore({Subscribe? sub}) : _sub = sub;

  @override
  Subscribe? get sub => _sub;

  @override
  bool get isLogin => true;

  @override
  bool get isOfflineMode => false;

  @override
  bool get isSubPermanent => false;

  @override
  bool get hasValidSubscription => _sub != null;

  @override
  Map<String, double> get flowData => {
        'totalFlow': 100.0,
        'usedFlow': 30.0,
        'remainFlow': 70.0,
      };

  @override
  UserInfo? get userInfo => null;

  @override
  UserCommonConfig? get uC => null;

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
  });

  group('NanoStorePage - UI & Sold Out Tests', () {
    testWidgets('CTA button completely clears NanoBottomNav when scrolled to bottom', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetPadding();
      });

      final fakePlanService = _FakePlanService(NanoPlanMeta.mockPlans);
      final store = _FakeGlobalStore();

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

    testWidgets('Sold out plan displays 已售罄 and is disabled for new users', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final soldOutPlan = createTestPlan(
        id: 101,
        name: '白羊座',
        capacityLimit: 0,
      );

      final fakePlanService = _FakePlanService([soldOutPlan]);
      final fakeGlobalStore = _FakeGlobalStore(sub: null);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakePlanService),
            globalStoreProvider.overrideWith((ref) => fakeGlobalStore),
          ],
          child: const MaterialApp(
            home: NanoStorePage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 方卡上应显示已售罄角标
      expect(find.text('已售罄'), findsWidgets);

      // 规格提示条应显示
      expect(find.text('该套餐已达最大容纳人数，当前已售罄'), findsOneWidget);

      // 底部 CTA 按钮应显示“已售罄”
      final soldOutBtnFinder = find.widgetWithText(ElevatedButton, '已售罄');
      expect(soldOutBtnFinder, findsOneWidget);

      // 按钮应处于禁用状态 (onPressed == null)
      final ElevatedButton btnWidget = tester.widget(soldOutBtnFinder);
      expect(btnWidget.onPressed, isNull);
    });

    testWidgets('Active subscriber can renew sold out plan with 续费 button', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final soldOutPlan = createTestPlan(
        id: 101,
        name: '白羊座',
        capacityLimit: 0,
        renew: 1,
        yearPrice: 24000,
      );

      final fakePlanService = _FakePlanService([soldOutPlan]);
      final fakeSub = Subscribe(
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
      final fakeGlobalStore = _FakeGlobalStore(sub: fakeSub);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakePlanService),
            globalStoreProvider.overrideWith((ref) => fakeGlobalStore),
          ],
          child: const MaterialApp(
            home: NanoStorePage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 底部 CTA 按钮应对老用户显示“续费 ...”并允许点击
      final renewBtnFinder = find.widgetWithText(ElevatedButton, '续费 ¥240.00');
      expect(renewBtnFinder, findsOneWidget);

      final ElevatedButton btnWidget = tester.widget(renewBtnFinder);
      expect(btnWidget.onPressed, isNotNull);
    });

    testWidgets('Available plan displays 去结算 and is enabled', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final availablePlan = createTestPlan(
        id: 102,
        name: '白羊座',
        capacityLimit: 50,
        yearPrice: 24000,
      );

      final fakePlanService = _FakePlanService([availablePlan]);
      final fakeGlobalStore = _FakeGlobalStore(sub: null);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(fakePlanService),
            globalStoreProvider.overrideWith((ref) => fakeGlobalStore),
          ],
          child: const MaterialApp(
            home: NanoStorePage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 底部 CTA 按钮应显示“去结算 ¥240.00”
      final ctaBtnFinder = find.widgetWithText(ElevatedButton, '去结算 ¥240.00');
      expect(ctaBtnFinder, findsOneWidget);

      final ElevatedButton btnWidget = tester.widget(ctaBtnFinder);
      expect(btnWidget.onPressed, isNotNull);
    });

    testWidgets('PC wide window uses left-select / right-detail split layout and handles 640x630 without overflow', (tester) async {
      // 默认桌面窗口 900×630（此处无侧栏，直接以内容区 900 宽验证）
      tester.view.physicalSize = const Size(900, 630);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final plans = [
        createTestPlan(id: 1, name: '猎户座', yearPrice: 17280, monthPrice: 1800),
        createTestPlan(id: 2, name: '白羊座', yearPrice: 26880, monthPrice: 2800),
        createTestPlan(id: 3, name: '双鱼座', yearPrice: 46080, monthPrice: 4800),
        createTestPlan(id: 4, name: '射手座', yearPrice: 84480, monthPrice: 8800),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(_FakePlanService(plans)),
            globalStoreProvider.overrideWith((ref) => _FakeGlobalStore(sub: null)),
          ],
          child: const MaterialApp(home: NanoStorePage()),
        ),
      );
      await tester.pumpAndSettle();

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

      // 缩窄至最小分栏宽度 640x630 时无 RenderFlex 溢出
      tester.view.physicalSize = const Size(640, 630);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile plan cards use compact spacing without stretched vertical gaps', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planServiceProvider.overrideWithValue(_FakePlanService(NanoPlanMeta.mockPlans)),
            globalStoreProvider.overrideWith((ref) => _FakeGlobalStore(sub: null)),
          ],
          child: const MaterialApp(home: NanoStorePage()),
        ),
      );
      await tester.pumpAndSettle();

      // 同行两张卡片高度一致且保持紧凑（不被 AspectRatio 撑出多余空隙）
      final card1 = find.ancestor(
        of: find.text('猎户座').first,
        matching: find.byType(AnimatedContainer),
      ).first;
      final card2 = find.ancestor(
        of: find.text('白羊座').first,
        matching: find.byType(AnimatedContainer),
      ).first;

      final rect1 = tester.getRect(card1);
      final rect2 = tester.getRect(card2);
      expect(rect1.height, closeTo(rect2.height, 0.5));
      expect(rect1.height, lessThan(130.0));

      // 标题、简介、价格之间为紧凑间距，无大段空白
      final titleRect = tester.getRect(find.text('白羊座').first);
      final taglineRect = tester.getRect(find.text('性价比最高 · 稳定好用'));
      final priceRect = tester.getRect(
        find.descendant(of: card2, matching: find.byType(FittedBox)),
      );
      expect(taglineRect.top - titleRect.bottom, lessThanOrEqualTo(20.0));
      expect(priceRect.top - taglineRect.bottom, lessThanOrEqualTo(16.0));
    });
  });
}
