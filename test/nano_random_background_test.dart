import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/auto_start_service.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/theme.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/view/nano/app.dart';
import 'package:phantom/view/nano/pages/my/index.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/shared/presentation/hero_backgrounds.dart';
import 'package:phantom/view/shared/widgets/custom_title_bar.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async => call.method == 'isMaximized' ? false : null,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('window_manager'), null);
  });

  group('RandomBackgroundController', () {
    test('defaults to false, persists updates, and refreshes imageUrl on enable', () async {
      final prefs = InMemoryPreferences();
      final controller = RandomBackgroundController(prefs, random: Random(1));

      expect(controller.state, isFalse);
      expect(myHeroBackgroundUrls, contains(controller.imageUrl));

      await controller.setEnabled(true);
      expect(controller.state, isTrue);
      expect(prefs.read<bool>(RandomBackgroundController.storageKey, false), isTrue);
      expect(myHeroBackgroundUrls, contains(controller.imageUrl));

      await controller.setEnabled(false);
      expect(controller.state, isFalse);
      expect(prefs.read<bool>(RandomBackgroundController.storageKey, true), isFalse);
    });
  });

  group('NanoApp desktop window random background', () {
    final validPng = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);

    Future<ProviderContainer> pumpNanoApp(
      WidgetTester tester, {
      required bool randomBgEnabled,
      required ThemeMode themeMode,
      required String operatingSystem,
      ImageProvider? imageOverride,
    }) async {
      tester.view.physicalSize = const Size(1024, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final prefs = InMemoryPreferences();
      await prefs.write<bool>(
        RandomBackgroundController.storageKey,
        randomBgEnabled,
      );
      await prefs.write<String>(
        ThemeModeController.storageKey,
        ThemeModeController.serialize(themeMode),
      );

      final fakeStore = FakeGlobalStore(isLogin: false);
      final container = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          operatingSystemProvider.overrideWithValue(operatingSystem),
          globalStoreProvider.overrideWith((ref) => fakeStore),
          singboxStateProvider.overrideWith((ref) => _FakeNanoAppConnectionController()),
          i18nManagerProvider.overrideWith((ref) => _TestI18nManager()),
          sessionControllerProvider.overrideWith((ref) => FakeSessionController()),
          autoStartServiceProvider.overrideWithValue(_FakeAutoStartService()),
          deviceInfoProvider.overrideWithValue(
            () async => const AppDeviceInfo(version: '2.0.0', os: 'macos'),
          ),
          updateControllerProvider.overrideWith(
            (ref) => ResourceController<UpdateInfo>(
              () async => const UpdateInfo(hasUpdate: false),
            ),
          ),
          bootstrapControllerProvider.overrideWith(
            (ref) => _IdleBootstrapController(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: NanoApp(
            key: ValueKey('$operatingSystem-$themeMode-$randomBgEnabled'),
            desktopBackgroundImageOverride: imageOverride,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      return container;
    }

    testWidgets(
      'shows translucent desktop window background only in light desktop mode when enabled',
      (tester) async {
        final memoryProvider = MemoryImage(validPng);

        // 1. Desktop + Light + Enabled -> renders NanoDesktopWindowBackground with high transparency
        await pumpNanoApp(
          tester,
          randomBgEnabled: true,
          themeMode: ThemeMode.light,
          operatingSystem: 'macos',
          imageOverride: memoryProvider,
        );
        await tester.runAsync(() async {
          await precacheImage(
            memoryProvider,
            tester.element(find.byType(NanoApp)),
          );
        });
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(NanoDesktopWindowBackground), findsOneWidget);
        final imageWidget = tester.widget<Image>(
          find.descendant(
            of: find.byType(NanoDesktopWindowBackground),
            matching: find.byType(Image),
          ),
        );
        expect(imageWidget.opacity?.value, NanoDesktopWindowBackground.imageOpacity);
        expect(imageWidget.opacity?.value, lessThanOrEqualTo(0.3));

        final scope = tester.widget<NanoDesktopBackgroundScope>(
          find.byType(NanoDesktopBackgroundScope),
        );
        expect(scope.isActive, isTrue);

        // 2. Desktop + Light + Disabled -> hidden
        await pumpNanoApp(
          tester,
          randomBgEnabled: false,
          themeMode: ThemeMode.light,
          operatingSystem: 'macos',
          imageOverride: memoryProvider,
        );
        expect(find.byType(NanoDesktopWindowBackground), findsNothing);
        expect(
          tester
              .widget<NanoDesktopBackgroundScope>(
                find.byType(NanoDesktopBackgroundScope),
              )
              .isActive,
          isFalse,
        );

        // 3. Desktop + Dark + Enabled -> hidden
        await pumpNanoApp(
          tester,
          randomBgEnabled: true,
          themeMode: ThemeMode.dark,
          operatingSystem: 'macos',
          imageOverride: memoryProvider,
        );
        expect(find.byType(NanoDesktopWindowBackground), findsNothing);
        expect(
          tester
              .widget<NanoDesktopBackgroundScope>(
                find.byType(NanoDesktopBackgroundScope),
              )
              .isActive,
          isFalse,
        );

        // 4. Mobile (Android) + Light + Enabled -> no desktop window background
        await pumpNanoApp(
          tester,
          randomBgEnabled: true,
          themeMode: ThemeMode.light,
          operatingSystem: 'android',
          imageOverride: memoryProvider,
        );
        expect(find.byType(NanoDesktopWindowBackground), findsNothing);
      },
    );

    testWidgets(
      'toggling random background on desktop keeps CustomTitleBar and Navigator mounted',
      (tester) async {
        final memoryProvider = MemoryImage(validPng);
        final container = await pumpNanoApp(
          tester,
          randomBgEnabled: false,
          themeMode: ThemeMode.light,
          operatingSystem: 'macos',
          imageOverride: memoryProvider,
        );

        final titleBarStateBefore = tester.state(find.byType(CustomTitleBar));
        final navigatorStateBefore = tester.state(find.byType(Navigator).first);
        expect(find.byType(NanoDesktopWindowBackground), findsNothing);

        await container.read(randomBackgroundControllerProvider).setEnabled(true);
        await tester.pump();
        await tester.runAsync(() async {
          await precacheImage(
            memoryProvider,
            tester.element(find.byType(NanoApp)),
          );
        });
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(NanoDesktopWindowBackground), findsOneWidget);
        expect(tester.state(find.byType(CustomTitleBar)), same(titleBarStateBefore));
        expect(tester.state(find.byType(Navigator).first), same(navigatorStateBefore));

        await container.read(randomBackgroundControllerProvider).setEnabled(false);
        await tester.pump();

        expect(find.byType(NanoDesktopWindowBackground), findsNothing);
        expect(tester.state(find.byType(CustomTitleBar)), same(titleBarStateBefore));
        expect(tester.state(find.byType(Navigator).first), same(navigatorStateBefore));
      },
    );

    testWidgets(
      'narrow desktop window inside active NanoDesktopBackgroundScope skips mobile hero overlay',
      (tester) async {
        tester.view.physicalSize = const Size(420, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = InMemoryPreferences();
        await prefs.write<bool>(RandomBackgroundController.storageKey, true);
        final memoryProvider = MemoryImage(validPng);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(prefs),
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: false),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: NanoTheme.light(),
                home: NanoDesktopBackgroundScope(
                  isActive: true,
                  child: NanoMyInfoPage(
                    heroBackgroundImageOverride: memoryProvider,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byWidgetPredicate((w) => w is Image && w.image == memoryProvider),
          findsNothing,
        );
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
        expect(scaffold.backgroundColor, Colors.transparent);
      },
    );
  });
}

class _IdleBootstrapController extends StateController<BootstrapState>
    implements BootstrapController {
  _IdleBootstrapController() : super(const BootstrapState(loading: true));

  @override
  Future<BootstrapDestination> start(String language, {bool retry = false}) =>
      Completer<BootstrapDestination>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAutoStartService implements AutoStartService {
  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<void> setEnabled(bool value) async {}

  @override
  Future<void> syncIfEnabled() async {}
}

class _FakeNanoAppConnectionController extends FakeConnectionController {
  @override
  Future<void> initService() async {}
}

class _TestI18nManager extends FakeI18nManager {
  @override
  Locale get flutterLocale => currentLocale.flutterLocale;
}
