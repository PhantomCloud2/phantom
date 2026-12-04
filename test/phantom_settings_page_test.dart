import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/settings.dart';
import 'package:phantom/view/phantom/pages/my/settings/index.dart'
    as phantom_settings;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget createSubject({required String operatingSystem}) {
    final fakeStore = FakeGlobalStore(
      isLogin: true,
      curPackage: const AppDeviceInfo(version: '2.0.0', os: 'macos'),
    );
    final prefs = InMemoryPreferences();
    final controller = SettingsController(
      prefs,
      restart: () async {},
      tunSupported: true,
    );

    return ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        globalStoreProvider.overrideWith((ref) => fakeStore),
        singboxStateProvider.overrideWith((ref) => FakeConnectionController()),
        settingsControllerProvider.overrideWith((ref) => controller),
        i18nManagerProvider.overrideWith((ref) => FakeI18nManager()),
        sessionControllerProvider.overrideWith((ref) => FakeSessionController()),
        operatingSystemProvider.overrideWithValue(operatingSystem),
        deviceInfoProvider.overrideWithValue(() async => fakeStore.curPackage!),
      ],
      child: const MaterialApp(
        home: phantom_settings.SettingsPage(),
      ),
    );
  }

  group('Phantom SettingsPage Tests', () {
    testWidgets(
      'shows proxyMode on both macOS and Windows',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          TranslationProvider(
            child: createSubject(operatingSystem: 'macos'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(t.settings.connection.proxyMode.listTitle),
          findsOneWidget,
        );
        expect(find.text(t.settings.connection.localPort), findsOneWidget);

        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('phantom_windows'),
            child: TranslationProvider(
              child: createSubject(operatingSystem: 'windows'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(t.settings.connection.proxyMode.listTitle),
          findsOneWidget,
        );
        expect(find.text(t.settings.connection.localPort), findsOneWidget);
      },
    );
  });
}
