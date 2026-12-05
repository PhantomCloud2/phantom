import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/my_effects.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_sidebar.dart';
import 'package:phantom/view/shared/widgets/user_avatar.dart';

import 'support/fakes.dart';

Plan _makePlan({int id = 1, String name = '白羊座', int? deviceLimit = 5}) {
  return Plan(
    id: id,
    groupId: 1,
    transferEnable: 32,
    name: name,
    deviceLimit: deviceLimit,
    show: 1,
    sort: 1,
    renew: 1,
    content: '',
    resetTrafficMethod: 0,
    createdAt: 1600000000,
    updatedAt: 1600000000,
  );
}

Subscribe _makeSubscribe({
  required Plan plan,
  int? expiredAt,
  int? resetDay = 3,
}) {
  return Subscribe(
    planId: plan.id,
    token: 'sub-token-123',
    expiredAt: expiredAt,
    u: 0,
    d: 0,
    transferEnable: 31 * 1073741824,
    email: 'user@example.com',
    uuid: 'test-uuid',
    plan: plan,
    subscribeUrl: 'https://example.com/sub',
    resetDay: resetDay,
  );
}

/// `_SidebarAvatarHalo` runs a continuous `Ticker`; advance fixed frames
/// instead of `pumpAndSettle()` to settle async layout and GoRouter transitions.
Future<void> _pumpSidebarFrames(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Nano',
      packageName: 'com.nano.client',
      version: '1.0.9',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  group('NanoSidebar Tests', () {
    testWidgets(
      'Renders screenshot-aligned subscription card, no logo header, nav items, and version',
      (tester) async {
        tester.view.physicalSize = const Size(900, 630);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final futureExp =
            DateTime(2028, 10, 29, 12).millisecondsSinceEpoch ~/ 1000;
        final plan = _makePlan(name: '白羊座', deviceLimit: 5);
        final store = FakeGlobalStore(
          isLogin: true,
          subRemainingDays: 120,
          sub: _makeSubscribe(
            plan: plan,
            expiredAt: futureExp,
            resetDay: 3,
          ),
          flowData: const {
            'totalFlow': 31.5,
            'usedFlow': 8.5,
            'remainFlow': 23.0,
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [globalStoreProvider.overrideWith((ref) => store)],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: const Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: 1),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpSidebarFrames(tester);

        // Top logo header must be removed
        expect(find.text(BrandConfig.nano.appName), findsNothing);
        expect(find.byType(Image), findsNothing);

        // User avatar replaces plan constellation icon and uses My-page halo/pendant without crown
        expect(find.byType(UserAvatar), findsOneWidget);
        expect(find.byType(NanoPlanIconWidget), findsNothing);
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is AvatarHaloFxPainter,
          ),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is AvatarHaloPainter,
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
            (w) =>
                w is CustomPaint &&
                (w.painter is AvatarCrownPainter ||
                    w.painter is AvatarCrownFxPainter),
          ),
          findsNothing,
        );

        // Subscription card summary (left: remaining, middle: devices, right: days to expire)
        expect(find.text('白羊座'), findsOneWidget);
        expect(find.text('使用中'), findsOneWidget);
        expect(find.textContaining('2028-10-29'), findsOneWidget);
        expect(find.text('23.0'), findsOneWidget);
        expect(find.text('GB'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
        expect(find.text('台'), findsOneWidget);
        expect(find.text('120天'), findsOneWidget);

        expect(
          tester.widget<Text>(find.text('23.0')).style?.color,
          const Color(0xFF1D1D1F),
        );
        expect(
          tester.widget<Text>(find.text('GB')).style?.color,
          const Color(0xFF1D1D1F).withValues(alpha: 0.85),
        );
        expect(
          tester.widget<Text>(find.text('5')).style?.color,
          const Color(0xFF3B82F6),
        );
        expect(
          tester.widget<Text>(find.text('台')).style?.color,
          const Color(0xFF3B82F6).withValues(alpha: 0.85),
        );
        expect(
          tester.widget<Text>(find.text('120天')).style?.color,
          const Color(0xFFE5484D),
        );
        final expirySpan =
            tester.widget<Text>(find.textContaining('2028-10-29')).textSpan
                as TextSpan;
        expect(expirySpan.children?[1].style?.color, Colors.white);

        // Navigation items for logged-in state
        expect(find.text('首页'), findsOneWidget);
        expect(find.text('商城'), findsOneWidget);
        expect(find.text('邀请赚钱'), findsOneWidget);
        expect(find.text('每日签到'), findsOneWidget);
        expect(find.text('更多'), findsOneWidget);
        expect(find.text('设置'), findsOneWidget);

        // Version footer
        expect(find.text('版本号: v1.0.9'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Navigates to /account on subscription card tap and routes on menu tap',
      (tester) async {
        tester.view.physicalSize = const Size(900, 630);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final futureExp =
            DateTime(2028, 10, 29, 12).millisecondsSinceEpoch ~/ 1000;
        final plan = _makePlan(name: '白羊座');
        final store = FakeGlobalStore(
          isLogin: true,
          sub: _makeSubscribe(plan: plan, expiredAt: futureExp),
        );

        final router = GoRouter(
          initialLocation: '/home',
          routes: [
            ShellRoute(
              builder: (context, state, child) {
                final loc = state.uri.path;
                final idx = switch (loc) {
                  '/store' => 0,
                  '/account' => 2,
                  '/settings' => 8,
                  _ => 1,
                };
                return Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: idx),
                      Expanded(child: child),
                    ],
                  ),
                );
              },
              routes: [
                GoRoute(
                  path: '/home',
                  builder: (_, _) => const Text('HOME_ROUTE'),
                ),
                GoRoute(
                  path: '/store',
                  builder: (_, _) => const Text('STORE_ROUTE'),
                ),
                GoRoute(
                  path: '/account',
                  builder: (_, _) => const Text('ACCOUNT_ROUTE'),
                ),
                GoRoute(
                  path: '/settings',
                  builder: (_, _) => const Text('SETTINGS_ROUTE'),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [globalStoreProvider.overrideWith((ref) => store)],
            child: TranslationProvider(
              child: MaterialApp.router(
                theme: NanoTheme.light(),
                routerConfig: router,
              ),
            ),
          ),
        );
        await _pumpSidebarFrames(tester);

        expect(find.text('HOME_ROUTE'), findsOneWidget);

        await tester.tap(find.text('商城'));
        await _pumpSidebarFrames(tester);
        expect(find.text('STORE_ROUTE'), findsOneWidget);

        await tester.tap(find.text('白羊座'));
        await _pumpSidebarFrames(tester);
        expect(find.text('ACCOUNT_ROUTE'), findsOneWidget);

        await tester.tap(find.text('设置'));
        await _pumpSidebarFrames(tester);
        expect(find.text('SETTINGS_ROUTE'), findsOneWidget);
      },
    );

    testWidgets(
      'Handles logged-out, expired, offline, long plan name, and minimum window height (800x500) without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(800, 500);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        // 1. Logged-out state
        final loggedOutStore = FakeGlobalStore(
          isLogin: false,
          flowData: const {'totalFlow': 0.0, 'usedFlow': 0.0, 'remainFlow': 0.0},
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              globalStoreProvider.overrideWith((ref) => loggedOutStore),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: const Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: 1),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpSidebarFrames(tester);
        expect(find.text('未登录'), findsOneWidget);
        expect(find.text('请先登录 ~'), findsOneWidget);
        expect(find.text('登录'), findsOneWidget);
        expect(find.text('注册'), findsOneWidget);
        expect(find.text('--'), findsNWidgets(3));
        for (final widget in tester.widgetList<Text>(find.text('--'))) {
          expect(widget.style?.color, const Color(0xFF8E8EA9));
        }
        expect(tester.takeException(), isNull);

        // 2. Expired + very long plan name at minimum 800x500 window
        final longPlan = _makePlan(name: '超级无敌至尊全球加速超大流量不限速白羊座旗舰版');
        final expiredStore = FakeGlobalStore(
          isLogin: true,
          sub: _makeSubscribe(
            plan: longPlan,
            expiredAt: 1600000000,
            resetDay: null,
          ),
          subRemainingDays: -5,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              globalStoreProvider.overrideWith((ref) => expiredStore),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: const Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: 1),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpSidebarFrames(tester);
        expect(find.text('已过期'), findsNWidgets(2));
        final expiredDateSpan =
            tester.widget<Text>(find.textContaining('2020-09-13')).textSpan
                as TextSpan;
        expect(
          expiredDateSpan.children?[1].style?.color,
          Colors.white,
        );
        expect(tester.takeException(), isNull);

        // 3. Offline mode
        final offlineStore = FakeGlobalStore(
          isLogin: false,
          isOfflineMode: true,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              globalStoreProvider.overrideWith((ref) => offlineStore),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: const Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: 1),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpSidebarFrames(tester);
        expect(find.text('离线配置'), findsOneWidget);
        expect(find.text('离线模式'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Uses Scheme A dark gradient and shadow for subscription card header in dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(900, 630);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final futureExp =
            DateTime(2028, 10, 29, 12).millisecondsSinceEpoch ~/ 1000;
        final plan = _makePlan(name: '白羊座', deviceLimit: 5);
        final store = FakeGlobalStore(
          isLogin: true,
          subRemainingDays: 120,
          sub: _makeSubscribe(
            plan: plan,
            expiredAt: futureExp,
            resetDay: 3,
          ),
          flowData: const {
            'totalFlow': 31.5,
            'usedFlow': 8.5,
            'remainFlow': 23.0,
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith((ref) => store),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                darkTheme: NanoTheme.dark(),
                themeMode: ThemeMode.dark,
                home: const Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: 1),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpSidebarFrames(tester);

        final bannerBox = tester.widget<DecoratedBox>(
          find.byWidgetPredicate((w) {
            if (w is! DecoratedBox) return false;
            final dec = w.decoration;
            if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
              return false;
            }
            return (dec.gradient as LinearGradient).colors.contains(
              const Color(0xFF22164D),
            );
          }),
        );
        final dec = bannerBox.decoration as BoxDecoration;
        expect(
          (dec.gradient as LinearGradient).colors,
          const [
            Color(0xFF22164D),
            Color(0xFF2F1F6B),
            Color(0xFF3D2982),
          ],
        );
        expect(dec.boxShadow?.first.color, const Color(0x57000000));

        final expText = tester.widget<Text>(find.textContaining('2028-10-29'));
        final expSpan = expText.textSpan as TextSpan;
        expect(
          expSpan.children?.first.style?.color,
          const Color(0xFFD8CEFF),
        );

        final activeNavBox = tester.widget<AnimatedContainer>(
          find.byWidgetPredicate((w) {
            if (w is! AnimatedContainer) return false;
            final dec = w.decoration;
            if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
              return false;
            }
            return (dec.gradient as LinearGradient).colors.contains(
              const Color(0xFF321E70),
            );
          }),
        );
        final activeNavDec = activeNavBox.decoration as BoxDecoration;
        expect(
          (activeNavDec.gradient as LinearGradient).colors,
          const [
            Color(0xFF321E70),
            Color(0xFF452B94),
            Color(0xFF5638B5),
          ],
        );
        expect(activeNavDec.boxShadow?.first.color, const Color(0x47000000));
      },
    );
  });
}
