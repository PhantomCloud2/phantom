import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/auth/login.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/pages/home/index.dart';
import 'package:phantom/view/nano/pages/home/nodes.dart';
import 'package:phantom/view/nano/pages/my/index.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/home_node_card.dart';
import 'package:phantom/view/nano/widgets/logo_with_orbits.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/nano/widgets/nano_sidebar.dart';
import 'package:phantom/view/nano/widgets/vpn_power_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

class _TestHomeController extends HomeController {
  @override
  HomeState build() => const HomeState();

  @override
  Future<void> initHomeData() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('NanoFocusable & NanoScaleTap TV Focus Tests', () {
    testWidgets(
      'paints focus ring only in traditional highlight mode and activates on select',
      (tester) async {
        var tapCount = 0;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: NanoTheme.light(),
            home: Scaffold(
              body: Center(
                child: NanoFocusable(
                  focusNode: focusNode,
                  focusBorderRadius: BorderRadius.circular(16),
                  onTap: () => tapCount++,
                  child: const SizedBox(
                    width: 120,
                    height: 48,
                    child: Center(child: Text('Focusable Item')),
                  ),
                ),
              ),
            ),
          ),
        );

        // 触屏模式下即使获得焦点也不应绘制焦点边框
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTouch;
        focusNode.requestFocus();
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);

        DecoratedBox findDecoratedBox() => tester.widget<DecoratedBox>(
              find.descendant(
                of: find.byType(NanoFocusable),
                matching: find.byType(DecoratedBox),
              ),
            );

        expect(
          (findDecoratedBox().decoration as BoxDecoration).border,
          isNull,
        );

        // 切换为遥控器/键盘传统模式后绘制清晰焦点边框
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        await tester.pump();
        final traditionalBorder =
            (findDecoratedBox().decoration as BoxDecoration).border as Border?;
        expect(traditionalBorder, isNotNull);
        expect(traditionalBorder!.top.color, NanoPalette.light.brandPrimary);

        // 遥控器 OK 确认键 (LogicalKeyboardKey.select) 可直接触发 onTap
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(tapCount, 1);

        // 禁用态 (onTap == null) 不可获焦
        await tester.pumpWidget(
          MaterialApp(
            theme: NanoTheme.light(),
            home: const Scaffold(
              body: Center(
                child: NanoScaleTap(
                  onTap: null,
                  child: SizedBox(width: 120, height: 48),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final focusWidget = tester.widget<FocusableActionDetector>(
          find.descendant(
            of: find.byType(NanoScaleTap),
            matching: find.byType(FocusableActionDetector),
          ),
        );
        expect(focusWidget.enabled, isFalse);
      },
    );
  });

  group('Nano TV Remote Navigation Tests', () {
    testWidgets(
      'NanoBottomNav unauthenticated login tab is focusable and navigates on select',
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;

        final router = GoRouter(
          initialLocation: '/home',
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('Home')),
                bottomNavigationBar: NanoBottomNav(selectedIndex: 1),
              ),
            ),
            GoRoute(
              path: '/login',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('Login Route')),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(InMemoryPreferences()),
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: false),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp.router(
                theme: NanoTheme.light(),
                routerConfig: router,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Move focus directly to the login tab's primary Focus node
        final loginChildCtx = tester.element(find.text(t.auth.login.pageTitle));
        Focus.of(loginChildCtx).requestFocus();
        await tester.pump();
        expect(Focus.of(loginChildCtx).hasPrimaryFocus, isTrue);

        // Verify NanoBottomNav exposes 3 focusable tabs
        final focusables = tester.widgetList<NanoFocusable>(
          find.descendant(
            of: find.byType(NanoBottomNav),
            matching: find.byType(NanoFocusable),
          ),
        );
        expect(focusables.length, 3);

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(find.text('Login Route'), findsOneWidget);
      },
    );

    testWidgets(
      'VpnStateButton and HomeNodeCard activate via LogicalKeyboardKey.select',
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;

        var powerTapped = 0;
        var nodeTapped = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: NanoTheme.light(),
            home: Scaffold(
              body: Column(
                children: [
                  VpnStateButton(
                    isRunning: false,
                    isTransitioning: false,
                    size: 120,
                    onTap: () => powerTapped++,
                  ),
                  HomeNodeCard(
                    selectedNode: 'Hong Kong 01',
                    nodeDelay: 35,
                    isRunning: true,
                    onTap: () => nodeTapped++,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final powerFocus = Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(VpnStateButton),
              matching: find.byType(GestureDetector),
            ),
          ),
        );
        powerFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(powerTapped, 1);

        final nodeFocus = Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(HomeNodeCard),
              matching: find.byType(GestureDetector),
            ),
          ),
        );
        nodeFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(nodeTapped, 1);
      },
    );

    testWidgets(
      'NanoLoginPage hides LogoWithOrbits on TV landscape viewports (960x540 & 640x360) and login button activates on select',
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;

        for (final size in const [Size(960, 540), Size(640, 360)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                globalStoreProvider.overrideWith(
                  (ref) => FakeGlobalStore(isLogin: false),
                ),
              ],
              child: TranslationProvider(
                child: MaterialApp(
                  theme: NanoTheme.light(),
                  home: const NanoLoginPage(),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(find.byType(LogoWithOrbits), findsNothing);
          expect(find.byType(NanoGradientArrowButton), findsOneWidget);

          // Focus login button and trigger select -> triggers form validation errors
          final loginBtnCtx = tester.element(
            find.descendant(
              of: find.byType(NanoGradientArrowButton),
              matching: find.text(t.auth.login.loginButton),
            ),
          );
          Focus.of(loginBtnCtx).requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await tester.pump();

          expect(find.text(t.auth.validation.emailRequired), findsOneWidget);
          expect(find.text(t.auth.validation.passwordRequired), findsOneWidget);
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'NanoAuthScaffold still keeps default 800x600 LogoWithOrbits behavior',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(InMemoryPreferences()),
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: false),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: const NanoLoginPage(),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byType(LogoWithOrbits),
          PlatformUtils.isDesktop ? findsNothing : findsOneWidget,
        );
      },
    );

    testWidgets(
      'NanoLatencyTestButton, NanoBackButton, and unauthenticated NanoMyInfoPage login pill activate on select',
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;

        var latencyTapped = 0;
        var backTapped = 0;
        var loginPushed = false;

        final router = GoRouter(
          initialLocation: '/account',
          routes: [
            GoRoute(
              path: '/account',
              builder: (_, _) => Scaffold(
                body: Column(
                  children: [
                    NanoBackButton(onTap: () => backTapped++),
                    NanoLatencyTestButton(
                      isTesting: false,
                      onTap: () => latencyTapped++,
                    ),
                    const Expanded(child: NanoMyInfoPage()),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/auth/login',
              builder: (_, _) {
                loginPushed = true;
                return const Scaffold(body: Center(child: Text('Auth Login')));
              },
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(InMemoryPreferences()),
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: false),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp.router(
                theme: NanoTheme.light(),
                routerConfig: router,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // 1. Back button
        Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(NanoBackButton),
              matching: find.byType(GestureDetector),
            ),
          ),
        ).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(backTapped, 1);

        // 2. Latency button
        Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(NanoLatencyTestButton),
              matching: find.byType(GestureDetector),
            ),
          ),
        ).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(latencyTapped, 1);

        // 3. Unauthenticated NanoMyInfoPage login pill
        final loginPillText = find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains(t.auth.login.pageTitle),
        );
        Focus.of(
          tester.element(
            find.descendant(
              of: find.ancestor(
                of: loginPillText,
                matching: find.byType(NanoFocusable),
              ).first,
              matching: find.byType(GestureDetector),
            ),
          ),
        ).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(loginPushed, isTrue);
      },
    );

    testWidgets(
      'Narrow TV (640x360) D-Pad arrowDown/arrowRight traverses from NanoHomeView into NanoBottomNav login tab and activates on select',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final router = GoRouter(
          initialLocation: '/home',
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, _) => const Scaffold(
                body: NanoHomeView(),
                bottomNavigationBar: NanoBottomNav(selectedIndex: 1),
              ),
            ),
            GoRoute(
              path: '/login',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('Login Route')),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: false),
              ),
              singboxStateProvider.overrideWith(
                (ref) => FakeConnectionController(),
              ),
              homeControllerProvider.overrideWith(() => _TestHomeController()),
            ],
            child: TranslationProvider(
              child: MaterialApp.router(
                theme: NanoTheme.light(),
                routerConfig: router,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Focus VpnStateButton first, then traverse down with D-Pad arrowDown
        Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(VpnStateButton),
              matching: find.byType(GestureDetector),
            ),
          ),
        ).requestFocus();
        await tester.pump();

        final connectTabNode = Focus.of(
          tester.element(find.text(t.menu.connect)),
        );
        final loginTabNode = Focus.of(
          tester.element(find.text(t.auth.login.pageTitle)),
        );
        final registerTabNode = Focus.of(
          tester.element(find.text(t.auth.register.pageTitle)),
        );

        var reachedBottomNav = false;
        for (var i = 0; i < 8; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
          final primary = FocusManager.instance.primaryFocus;
          if (primary == connectTabNode ||
              primary == loginTabNode ||
              primary == registerTabNode) {
            reachedBottomNav = true;
            break;
          }
        }
        expect(reachedBottomNav, isTrue);

        // Move right within NanoBottomNav if not already on the login tab
        for (var i = 0; i < 3 && !loginTabNode.hasPrimaryFocus; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
        }
        expect(loginTabNode.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(find.text('Login Route'), findsOneWidget);
      },
    );

    testWidgets(
      'Wide TV (960x540) D-Pad arrowRight moves from NanoSidebar into NanoLoginPage and arrowDown reaches inputs and submit button',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        tester.view.physicalSize = const Size(960, 540);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(InMemoryPreferences()),
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: false),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: const Scaffold(
                  body: Row(
                    children: [
                      NanoSidebar(selectedIndex: 3),
                      Expanded(child: NanoLoginPage()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Focus login item inside NanoSidebar
        final sidebarLoginFocus = Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(NanoSidebar),
              matching: find.text(t.auth.login.pageTitle),
            ),
          ),
        );
        sidebarLoginFocus.requestFocus();
        await tester.pump();
        expect(sidebarLoginFocus.hasPrimaryFocus, isTrue);

        // Move right into NanoLoginPage
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();

        final primaryAfterRight = FocusManager.instance.primaryFocus;
        expect(
          primaryAfterRight != null &&
              primaryAfterRight.context != null &&
              find.ancestor(
                of: find.byWidget(primaryAfterRight.context!.widget),
                matching: find.byType(NanoLoginPage),
              ).evaluate().isNotEmpty,
          isTrue,
        );

        // Traverse down through inputs to reach NanoGradientArrowButton
        final textFields = find.descendant(
          of: find.byType(NanoLoginPage),
          matching: find.byType(TextField),
        );
        expect(textFields, findsNWidgets(2));
        final emailFieldNode = tester.widget<TextField>(textFields.at(0)).focusNode!;
        final passwordFieldNode =
            tester.widget<TextField>(textFields.at(1)).focusNode!;
        final submitButtonNode = Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(NanoGradientArrowButton),
              matching: find.text(t.auth.login.loginButton),
            ),
          ),
        );

        // Start from back button or email field if arrowRight landed on back button,
        // and verify arrowDown visits email, password, and submit button.
        var sawEmail = emailFieldNode.hasPrimaryFocus;
        var sawPassword = passwordFieldNode.hasPrimaryFocus;
        var sawSubmit = submitButtonNode.hasPrimaryFocus;
        for (var i = 0; i < 6; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
          sawEmail = sawEmail || emailFieldNode.hasPrimaryFocus;
          sawPassword = sawPassword || passwordFieldNode.hasPrimaryFocus;
          sawSubmit = sawSubmit || submitButtonNode.hasPrimaryFocus;
          if (sawSubmit) break;
        }

        expect(sawEmail, isTrue);
        expect(sawPassword, isTrue);
        expect(sawSubmit, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(find.text(t.auth.validation.emailRequired), findsOneWidget);
      },
    );
  });
}
