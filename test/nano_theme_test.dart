import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/theme.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/connection_stats_card.dart';
import 'package:phantom/view/nano/widgets/home_node_card.dart';
import 'package:phantom/view/nano/widgets/home_subscription_card.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/nano/widgets/nano_sidebar.dart';
import 'package:phantom/view/nano/widgets/vpn_power_button.dart';
import 'package:phantom/view/phantom/pages/my/settings/app/select_theme.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('ThemeModeController Tests', () {
    test('defaults to ThemeMode.system and persists changes', () async {
      final prefs = InMemoryPreferences();
      final controller = ThemeModeController(prefs);

      expect(controller.state, ThemeMode.system);

      await controller.setThemeMode(ThemeMode.dark);
      expect(controller.state, ThemeMode.dark);
      expect(prefs.read<String>(ThemeModeController.storageKey, ''), 'dark');

      await controller.setThemeMode(ThemeMode.light);
      expect(controller.state, ThemeMode.light);
      expect(prefs.read<String>(ThemeModeController.storageKey, ''), 'light');

      await controller.setThemeMode(ThemeMode.system);
      expect(controller.state, ThemeMode.system);
      expect(prefs.read<String>(ThemeModeController.storageKey, ''), 'system');
    });

    test('loads stored mode and falls back to system for unknown values', () {
      final prefs = InMemoryPreferences();
      prefs.write<String>(ThemeModeController.storageKey, 'dark');
      expect(ThemeModeController(prefs).state, ThemeMode.dark);

      prefs.write<String>(ThemeModeController.storageKey, 'light');
      expect(ThemeModeController(prefs).state, ThemeMode.light);

      prefs.write<String>(ThemeModeController.storageKey, 'unknown-mode');
      expect(ThemeModeController(prefs).state, ThemeMode.system);
    });
  });

  group('NanoTheme & NanoPalette Tests', () {
    test('light and dark ThemeData expose matching brightness and NanoPalette', () {
      final lightTheme = NanoTheme.light();
      final darkTheme = NanoTheme.dark();

      expect(lightTheme.brightness, Brightness.light);
      expect(darkTheme.brightness, Brightness.dark);

      final lightExt = lightTheme.extension<NanoPalette>();
      final darkExt = darkTheme.extension<NanoPalette>();
      expect(lightExt, isNotNull);
      expect(darkExt, isNotNull);
      expect(lightExt!.isDark, isFalse);
      expect(darkExt!.isDark, isTrue);

      final copied = darkExt.copyWith(bgCanvas: const Color(0xFF100C20));
      expect(copied.bgCanvas, const Color(0xFF100C20));
      expect(copied.isDark, isTrue);

      final lerped = darkExt.lerp(lightExt, 0.5);
      expect(lerped.isDark, isFalse);
    });

    testWidgets('NanoPalette.of falls back cleanly when extension absent', (tester) async {
      NanoPalette? captured;
      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          home: Builder(
            builder: (context) {
              captured = NanoPalette.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(captured, isNotNull);
      expect(captured!.isDark, isTrue);
      expect(captured!.bgCanvas, NanoPalette.dark.bgCanvas);
    });
  });

  group('NanoBottomNav Navigation Tests', () {
    testWidgets('NanoBottomNav does not render More tab on mobile navigation', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              bottomNavigationBar: NanoBottomNav(selectedIndex: 0),
            ),
          ),
        ),
      );

      // Verify Store, Connect, My tabs exist
      expect(find.text(t.menu.store), findsOneWidget);
      expect(find.text(t.menu.connect), findsOneWidget);
      expect(find.text(t.menu.my), findsOneWidget);

      // Verify More tab does NOT exist
      expect(find.text(t.menu.more.title), findsNothing);
    });
  });

  group('Nano Dark Mode Widget Smoke Tests', () {
    testWidgets('Home widgets and NanoBottomNav render cleanly in ThemeMode.dark', (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      NanoPalette? observedPalette;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore(isLogin: true)),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: NanoTheme.light(),
              darkTheme: NanoTheme.dark(),
              themeMode: ThemeMode.dark,
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    observedPalette = NanoPalette.of(context);
                    return SingleChildScrollView(
                      child: Column(
                        children: [
                          const VpnStateButton(
                            isRunning: true,
                            isTransitioning: false,
                            size: 120,
                          ),
                          const ConnectionStatsBar(
                            duration: Duration(seconds: 75),
                            uploadSpeed: '1.2 MB/s',
                            downloadSpeed: '6.8 MB/s',
                            isVisible: true,
                          ),
                          HomeNodeCard(
                            selectedNode: 'Hong Kong 01',
                            nodeDelay: 42,
                            isRunning: true,
                            onTap: () {},
                          ),
                          const HomeSubscriptionCard(),
                        ],
                      ),
                    );
                  },
                ),
                bottomNavigationBar: const NanoBottomNav(selectedIndex: 0),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(observedPalette?.isDark, isTrue);
      expect(find.byType(VpnStateButton), findsOneWidget);
      expect(find.byType(ConnectionStatsBar), findsOneWidget);
      expect(find.byType(HomeNodeCard), findsOneWidget);
      expect(find.byType(HomeSubscriptionCard), findsOneWidget);
      expect(find.byType(NanoBottomNav), findsOneWidget);
      expect(find.text('Hong Kong 01'), findsOneWidget);
    });

    testWidgets('NanoSidebar renders cleanly in ThemeMode.dark', (tester) async {
      tester.view.physicalSize = const Size(900, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore(isLogin: true)),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: NanoTheme.light(),
              darkTheme: NanoTheme.dark(),
              themeMode: ThemeMode.dark,
              home: const Scaffold(
                body: Row(
                  children: [
                    NanoSidebar(selectedIndex: 0),
                    Expanded(child: SizedBox()),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(NanoSidebar), findsOneWidget);
      expect(find.text(t.menu.home), findsOneWidget);
      expect(find.text(t.menu.settings), findsOneWidget);
    });

    testWidgets('Phantom SelectThemeDialog updates themeModeControllerProvider', (tester) async {
      final prefs = InMemoryPreferences();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(prefs),
          ],
          child: TranslationProvider(
            child: Consumer(
              builder: (context, ref, _) {
                final mode = ref.watch(
                  themeModeControllerProvider.select((c) => c.state),
                );
                return MaterialApp(
                  themeMode: mode,
                  theme: ThemeData.light(),
                  darkTheme: ThemeData.dark(),
                  home: Scaffold(
                    body: Builder(
                      builder: (innerCtx) => ElevatedButton(
                        onPressed: () => SelectThemeDialog.show(innerCtx),
                        child: const Text('open-theme-dialog'),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open-theme-dialog'));
      await tester.pumpAndSettle();
      expect(find.text(t.settings.general.theme.dialogTitle), findsOneWidget);

      await tester.tap(find.text(t.settings.general.theme.mode.dark.name));
      await tester.pumpAndSettle();

      expect(prefs.read<String>(ThemeModeController.storageKey, ''), 'dark');
    });
  });
}
