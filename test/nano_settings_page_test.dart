import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/connection_config.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/session.dart';
import 'package:phantom/state/settings.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/view/nano/pages/legal/privacy.dart';
import 'package:phantom/view/nano/pages/legal/terms.dart';
import 'package:phantom/view/nano/pages/my/change_pwd.dart';
import 'package:phantom/view/nano/pages/my/settings.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_about_page.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_art.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/pages/my/settings/settings_dialogs.dart';
import 'package:phantom/view/phantom/pages/my/settings/index.dart' as phantom_settings;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  final bool _isLogin;
  final AppDeviceInfo? _curPackage;

  _FakeGlobalStore({
    bool isLogin = true,
    AppDeviceInfo? curPackage,
  })  : _isLogin = isLogin,
        _curPackage = curPackage;

  @override
  bool get isLogin => _isLogin;

  @override
  AppDeviceInfo? get curPackage => _curPackage;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _TestI18nManager extends ChangeNotifier implements I18nManager {
  AppLocale _locale = AppLocale.zhCn;

  @override
  AppLocale get currentLocale => _locale;

  @override
  String get currentLanguageCode => _locale.languageCode;

  @override
  String get currentLanguageName => '中文 (中国)';

  @override
  List<AppLocale> get supportedLocales => [AppLocale.zhCn, AppLocale.en];

  @override
  String languageName(String a) =>
      a == 'zh' || a == 'zhCn' || a == 'zh_CN' ? '中文 (中国)' : 'English';

  @override
  Future<void> changeLanguage(AppLocale locale) async {
    _locale = locale;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakePreferences implements Preferences {
  final Map<String, Object> _store = {};

  @override
  Future<void> write<T>(String key, T value) async {
    if (value != null) {
      _store[key] = value as Object;
    }
  }

  @override
  Future<void> remove(String key) async {
    _store.remove(key);
  }

  @override
  T read<T>(String key, T fallback) => _store[key] as T? ?? fallback;
}

class _MockConnectionController extends ChangeNotifier
    implements ConnectionController {
  @override
  bool get isRestarting => false;

  @override
  SingboxStatus get status => const SingboxStatus.stopped();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeSessionController extends ChangeNotifier
    implements SessionController {
  int logoutCalls = 0;
  String? lastOldPwd;
  String? lastNewPwd;
  Object? changePwdError;

  @override
  Future<void> logout({AuthExpiredException? expiration}) async {
    logoutCalls++;
  }

  @override
  Future<void> changePassword(String oldPassword, String password) async {
    if (changePwdError != null) {
      throw changePwdError!;
    }
    lastOldPwd = oldPassword;
    lastNewPwd = password;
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

  Widget createSubject({
    bool isLogin = true,
    AppDeviceInfo? curPackage,
    SettingsController? settingsController,
    _TestI18nManager? i18nManager,
    _FakeSessionController? sessionController,
    ResourceController<UpdateInfo>? updateController,
    ThemeMode themeMode = ThemeMode.light,
    String? operatingSystem,
    Widget? home,
    RouterConfig<Object>? routerConfig,
  }) {
    final fakeStore = _FakeGlobalStore(
      isLogin: isLogin,
      curPackage: curPackage ??
          const AppDeviceInfo(
            version: '2.0.0',
            os: 'macos',
          ),
    );

    final prefs = _FakePreferences();
    final controller = settingsController ??
        SettingsController(
          prefs,
          restart: () async {},
          tunSupported: true,
        );
    final i18n = i18nManager ?? _TestI18nManager();
    final session = sessionController ?? _FakeSessionController();

    return ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        globalStoreProvider.overrideWith((ref) => fakeStore),
        singboxStateProvider.overrideWith((ref) => _MockConnectionController()),
        settingsControllerProvider.overrideWith((ref) => controller),
        i18nManagerProvider.overrideWith((ref) => i18n),
        sessionControllerProvider.overrideWith((ref) => session),
        if (operatingSystem != null)
          operatingSystemProvider.overrideWithValue(operatingSystem),
        if (updateController != null)
          updateControllerProvider.overrideWith((ref) => updateController),
        deviceInfoProvider.overrideWithValue(() async => fakeStore.curPackage!),
      ],
      child: routerConfig != null
          ? MaterialApp.router(
              themeMode: themeMode,
              theme: ThemeData.light(),
              darkTheme: ThemeData.dark(),
              routerConfig: routerConfig,
            )
          : MaterialApp(
              themeMode: themeMode,
              theme: ThemeData.light(),
              darkTheme: ThemeData.dark(),
              home: home ?? const NanoSettingsPage(),
            ),
    );
  }

  group('NanoSettingsPage Tests', () {
    testWidgets('renders all groups, iOS style squircle tiles and values', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      // Header title
      expect(find.text(t.settings.pageTitle), findsOneWidget);

      // Section labels
      expect(find.text(t.settings.general.sectionTitle), findsOneWidget);
      expect(find.text(t.settings.connection.sectionTitle), findsOneWidget);
      expect(find.text(t.settings.support.sectionTitle), findsOneWidget);
      expect(find.text(t.settings.account.sectionTitle), findsOneWidget);

      // General: Language
      expect(find.text(t.settings.general.lang.title), findsOneWidget);

      // Connection: Route mode, Safe DNS
      expect(find.text(t.settings.connection.routeMode.listTitle), findsOneWidget);
      expect(find.text(t.settings.connection.safeDns.title), findsOneWidget);

      // Support: Update, Terms, Privacy, About
      expect(find.text(t.settings.support.update.listTitle), findsOneWidget);
      expect(find.text(t.terms.pageTitle), findsOneWidget);
      expect(find.text(t.privacy.pageTitle), findsOneWidget);
      expect(find.text(t.settings.support.about.listTitle), findsOneWidget);

      // Account: Reset pwd, Logout
      expect(find.text(t.settings.account.resetPwd.listTitle), findsOneWidget);
      expect(find.text(t.settings.account.logout.listTitle), findsOneWidget);

      // Verify Squircle tiles exist
      expect(find.byType(NanoSettingsTile), findsWidgets);
      expect(find.byType(NanoSettingsTileSwitch), findsOneWidget);
      expect(find.byType(NanoSettingsGroup), findsNWidgets(4));
    });

    testWidgets('hides account section when user is not logged in', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(createSubject(isLogin: false));
      await tester.pumpAndSettle();

      expect(find.text(t.settings.account.sectionTitle), findsNothing);
      expect(find.text(t.settings.account.logout.listTitle), findsNothing);
      expect(find.byType(NanoSettingsGroup), findsNWidgets(3));
    });

    testWidgets('NanoPulsingDot is enclosed in RepaintBoundary for performance', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NanoPulsingDot(),
          ),
        ),
      );

      final dotFinder = find.byType(NanoPulsingDot);
      expect(dotFinder, findsOneWidget);

      final repaintFinder = find.descendant(
        of: dotFinder,
        matching: find.byType(RepaintBoundary),
      );
      expect(repaintFinder, findsOneWidget);
    });

    testWidgets('Tapping Safe DNS row text and switch both toggle settings controller', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final prefs = _FakePreferences();
      int restartCount = 0;
      final controller = SettingsController(
        prefs,
        restart: () async {
          restartCount++;
        },
        tunSupported: true,
      );

      await tester.pumpWidget(createSubject(settingsController: controller));
      await tester.pumpAndSettle();

      final switchFinder = find.byType(Switch);
      expect(switchFinder, findsOneWidget);
      expect(tester.widget<Switch>(switchFinder).value, isTrue);

      // Tapping row text toggles switch (HTML row parity)
      await tester.tap(find.text(t.settings.connection.safeDns.title));
      await tester.pumpAndSettle();
      expect(controller.state.connection.safeDns, isFalse);
      expect(restartCount, 1);

      // Tapping Switch directly toggles it back
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(controller.state.connection.safeDns, isTrue);
      expect(restartCount, 2);
    });

    testWidgets('Tapping About App navigates to NanoAboutPage with app details',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      final aboutTile = find.text(t.settings.support.about.listTitle);
      expect(aboutTile, findsOneWidget);

      await tester.tap(aboutTile);
      await tester.pumpAndSettle();

      expect(find.byType(NanoAboutPage), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(NanoGlassBackButton), findsOneWidget);
      expect(find.byType(NanoOrbitalLogo), findsOneWidget);
      final logoImageFinder = find.descendant(
        of: find.byType(NanoOrbitalLogo),
        matching: find.byType(Image),
      );
      expect(logoImageFinder, findsOneWidget);
      final imageWidget = tester.widget<Image>(logoImageFinder);
      expect(imageWidget.image, isA<AssetImage>());
      expect(
        (imageWidget.image as AssetImage).assetName,
        BrandUiConfig.nano.appLogo,
      );
      expect(find.text('v2.0.0'), findsOneWidget);
      expect(find.text(t.settings.support.about.thanks), findsOneWidget);
      expect(find.text(t.settings.support.about.featureFast), findsOneWidget);
      expect(find.text(t.settings.support.about.featureSmartRoute), findsOneWidget);
      expect(find.text(t.settings.support.about.featurePrivateDns), findsOneWidget);
      expect(find.byType(NanoAboutLinkItem), findsNWidgets(2));
      expect(find.text('https://nanocloudapk.github.io'), findsOneWidget);
      final websiteText = tester.widget<Text>(find.text('https://nanocloudapk.github.io'));
      expect(websiteText.textAlign, TextAlign.left);
      if (BrandConfig.nano.telegramChannelUrl.isNotEmpty) {
        final channelText = tester.widget<Text>(find.text(BrandConfig.nano.telegramChannelUrl));
        expect(channelText.textAlign, TextAlign.left);
      }

      // Navigate back via NanoGlassBackButton
      await tester.tap(find.byType(NanoGlassBackButton));
      await tester.pumpAndSettle();
      expect(find.byType(NanoAboutPage), findsNothing);
      expect(find.byType(NanoSettingsPage), findsOneWidget);

      // Dark mode verification
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('about_dark_case'),
          child: createSubject(themeMode: ThemeMode.dark),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.settings.support.about.listTitle));
      await tester.pumpAndSettle();
      expect(find.byType(NanoAboutPage), findsOneWidget);
      expect(find.text(NanoAboutPage.officialWebsiteUrl), findsOneWidget);

      // Desktop launch pane (680x590): entire page including footer fits cleanly inside viewport
      tester.view.physicalSize = const Size(680, 590);
      await tester.pumpAndSettle();
      final copyrightFinder = find.text(
        t.settings.support.about.copyright(appName: 'Nano'),
      );
      expect(copyrightFinder, findsOneWidget);
      expect(tester.getBottomLeft(copyrightFinder).dy, lessThanOrEqualTo(590));

      // Verify ambient logo glow uses circular shape and unclipped radius (<= 0.5)
      final glowContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(NanoAboutPage),
          matching: find.byType(Container),
        ),
      ).where((c) {
        final dec = c.decoration;
        return dec is BoxDecoration && dec.gradient is RadialGradient;
      }).toList();
      expect(glowContainers, hasLength(1));
      final glowDec = glowContainers.first.decoration! as BoxDecoration;
      expect(glowDec.shape, BoxShape.circle);
      expect((glowDec.gradient! as RadialGradient).radius, lessThanOrEqualTo(0.5));

      // Tall phone viewport (412x915): header stays at top while body shifts down cleanly
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();
      final headerBottom =
          tester.getBottomLeft(find.byType(NanoSubPageHeader)).dy;
      final logoTop = tester.getTopLeft(find.byType(NanoOrbitalLogo)).dy;
      expect(headerBottom, lessThan(90));
      expect(logoTop - headerBottom, greaterThan(40));
      expect(logoTop - headerBottom, lessThan(100));
      expect(copyrightFinder, findsOneWidget);
      expect(tester.getBottomLeft(copyrightFinder).dy, lessThanOrEqualTo(915));

      // Desktop minimum pane (580x460): scrolls cleanly without overflow
      tester.view.physicalSize = const Size(580, 460);
      await tester.pumpAndSettle();
      await tester.drag(
        find.descendant(
          of: find.byType(NanoAboutPage),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(copyrightFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Desktop settings page hides back button even when pushed and keeps planetary art',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          createSubject(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NanoSettingsPage(),
                      ),
                    );
                  },
                  child: const Text('Go Settings'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Go Settings'));
        await tester.pumpAndSettle();

        expect(find.byType(NanoGlassBackButton), findsNothing);
        expect(find.byType(NanoSettingsPlanetaryArt), findsOneWidget);

        final titleText = tester.widget<Text>(find.text(t.settings.pageTitle));
        expect(titleText.style?.fontSize, 18);
        expect(titleText.style?.fontWeight, FontWeight.w700);
      },
    );

    testWidgets(
      'NanoSettingsTopHeader shows back button when showBackButton is true',
      (tester) async {
        var popped = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NanoSettingsTopHeader(
                title: '应用设置',
                showBackButton: true,
                onBack: () => popped = true,
              ),
            ),
          ),
        );

        expect(find.byType(NanoGlassBackButton), findsOneWidget);
        expect(find.byType(NanoSettingsPlanetaryArt), findsOneWidget);

        await tester.tap(find.byType(NanoGlassBackButton));
        expect(popped, isTrue);
      },
    );

    testWidgets(
      'NanoRouteModeDialog lists Auto Mode first with recommended badge and saves selection',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = _FakePreferences();
        var restartCount = 0;
        final controller = SettingsController(
          prefs,
          restart: () async {
            restartCount++;
          },
          tunSupported: true,
        );

        await tester.pumpWidget(createSubject(settingsController: controller));
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.connection.routeMode.listTitle));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsDialogHeader), findsOneWidget);
        expect(find.text(t.settings.connection.routeMode.dialogTitle), findsOneWidget);

        final dialogFinder = find.byType(Dialog);
        final autoInDialog = find.descendant(
          of: dialogFinder,
          matching: find.text(t.settings.connection.routeMode.mode.auto.name),
        );
        final globalInDialog = find.descendant(
          of: dialogFinder,
          matching: find.text(t.settings.connection.routeMode.mode.global.name),
        );
        final badgeInDialog = find.descendant(
          of: dialogFinder,
          matching: find.text(t.settings.connection.recommended),
        );

        expect(autoInDialog, findsOneWidget);
        expect(globalInDialog, findsOneWidget);
        expect(badgeInDialog, findsOneWidget);
        expect(
          tester.getTopLeft(autoInDialog).dy,
          lessThan(tester.getTopLeft(globalInDialog).dy),
        );

        // Cancel preserves current mode
        await tester.tap(find.text(t.general.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsDialogHeader), findsNothing);
        expect(controller.state.connection.isGlobalMode, isFalse);

        // Reopen and confirm Global Mode
        await tester.tap(find.text(t.settings.connection.routeMode.listTitle));
        await tester.pumpAndSettle();
        await tester.tap(globalInDialog);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        expect(controller.state.connection.isGlobalMode, isTrue);
        expect(restartCount, 1);
      },
    );

    testWidgets(
      'NanoProxyModeDialog shows recommended badge and saves selected mode',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = _FakePreferences();
        var restartCount = 0;
        final controller = SettingsController(
          prefs,
          restart: () async {
            restartCount++;
          },
          tunSupported: true,
        );

        await tester.pumpWidget(
          createSubject(
            settingsController: controller,
            operatingSystem: 'windows',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.connection.proxyMode.listTitle));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsDialogHeader), findsOneWidget);
        expect(find.text(t.settings.connection.proxyMode.dialogTitle), findsOneWidget);

        final dialogFinder = find.byType(Dialog);
        expect(
          find.descendant(
            of: dialogFinder,
            matching: find.text(t.settings.connection.proxyMode.mode.mixed.name),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: dialogFinder,
            matching: find.text(t.settings.connection.recommended),
          ),
          findsOneWidget,
        );

        // Cancel dismisses cleanly
        await tester.tap(find.text(t.general.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsDialogHeader), findsNothing);

        // Reopen and confirm TUN mode
        await tester.tap(find.text(t.settings.connection.proxyMode.listTitle));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: dialogFinder,
            matching: find.text(t.settings.connection.proxyMode.mode.tun.name),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        expect(controller.state.connection.proxyMode, 'tun');
        expect(restartCount, 1);
      },
    );

    testWidgets(
      'NanoSelectLangDialog switches language on confirm',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final i18n = _TestI18nManager();
        await tester.pumpWidget(createSubject(i18nManager: i18n));
        await tester.pumpAndSettle();

        expect(i18n.currentLocale, AppLocale.zhCn);

        await tester.tap(find.text(t.settings.general.lang.title));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsDialogHeader), findsOneWidget);
        expect(find.byType(SettingsOptionCard), findsWidgets);
        expect(find.text(t.settings.general.lang.dialogTitle), findsOneWidget);

        await tester.tap(find.text(t.general.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsDialogHeader), findsNothing);
        expect(i18n.currentLocale, AppLocale.zhCn);

        await tester.tap(find.text(t.settings.general.lang.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        expect(i18n.currentLocale, AppLocale.en);
      },
    );

    testWidgets(
      'NanoPortEditDialog validates invalid port inline, saves valid port, and supports reset',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = _FakePreferences();
        final controller = SettingsController(
          prefs,
          restart: () async {},
          tunSupported: true,
        );

        await tester.pumpWidget(createSubject(settingsController: controller));
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.connection.localPort));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsDialogHeader), findsOneWidget);
        expect(find.text(t.general.reset), findsOneWidget);

        await tester.tap(find.text(t.general.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsDialogHeader), findsNothing);

        await tester.tap(find.text(t.settings.connection.localPort));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '99999');
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        // Inline error shown, dialog stays open
        expect(find.text(t.settings.connection.invalidPort), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);

        // Typing valid port clears error and saves
        await tester.enterText(find.byType(TextField), '7890');
        await tester.pumpAndSettle();
        expect(find.text(t.settings.connection.invalidPort), findsNothing);

        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNothing);
        expect(controller.state.connection.listenPort, 7890);

        // Reopen and reset
        await tester.tap(find.text(t.settings.connection.localPort));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.general.reset));
        await tester.pumpAndSettle();
        expect(
          controller.state.connection.listenPort,
          BrandConfig.defaultListenPort,
        );
      },
    );

    testWidgets(
      'Dark mode renders settings sheet dialogs cleanly without errors',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createSubject(themeMode: ThemeMode.dark));
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.connection.routeMode.listTitle));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsDialogHeader), findsOneWidget);
        expect(find.text(t.settings.connection.recommended), findsOneWidget);
      },
    );

    testWidgets(
      'Terms of Service and Privacy Policy pages render aligned glass cards and numbered sections',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createSubject(themeMode: ThemeMode.dark));
        await tester.pumpAndSettle();

        // Terms of Service
        await tester.tap(find.text(t.terms.pageTitle));
        await tester.pumpAndSettle();

        expect(find.byType(NanoTermsPage), findsOneWidget);
        expect(find.byType(NanoSettingsBackground), findsOneWidget);
        expect(find.byType(NanoGlassBackButton), findsOneWidget);
        expect(find.text(t.terms.headerSummary), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        await tester.tap(find.byType(NanoGlassBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(NanoTermsPage), findsNothing);

        // Privacy Policy
        await tester.tap(find.text(t.privacy.pageTitle));
        await tester.pumpAndSettle();

        expect(find.byType(NanoPrivacyPolicyPage), findsOneWidget);
        expect(find.byType(NanoGlassBackButton), findsOneWidget);
        expect(find.text(t.privacy.headerSummary), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
      },
    );

    testWidgets(
      'NanoChangePwdPage updates password strength, rules, validation, and submits successfully',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = _FakeSessionController();
        await tester.pumpWidget(
          createSubject(
            sessionController: session,
            home: const NanoChangePwdPage(),
          ),
        );
        await tester.pumpAndSettle();

        final pwdT = t.settings.account.resetPwd;
        expect(find.byType(NanoHaloIcon), findsOneWidget);
        expect(find.text(pwdT.securityNoteTitle), findsOneWidget);
        expect(find.text(pwdT.ruleMinLength), findsOneWidget);
        expect(find.text(pwdT.ruleAlphaNum), findsOneWidget);
        expect(find.text(pwdT.ruleSymbol), findsOneWidget);

        final fields = find.byType(TextField);
        expect(fields, findsNWidgets(3));

        // Submitting empty form shows oldPasswordRequired inline
        await tester.tap(find.text(pwdT.saveChanges));
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Text &&
                w.data == pwdT.oldPasswordRequired &&
                w.style?.fontSize == 12,
          ),
          findsOneWidget,
        );

        // Typing weak -> fair -> strong new password updates meter
        await tester.enterText(fields.at(0), 'OldPass123!');
        await tester.enterText(fields.at(1), 'abc');
        await tester.pumpAndSettle();
        expect(find.text(pwdT.strengthWeak), findsOneWidget);

        // Matching old password rejected
        await tester.enterText(fields.at(1), 'OldPass123!');
        await tester.tap(find.text(pwdT.saveChanges));
        await tester.pumpAndSettle();
        expect(find.text(pwdT.newPasswordSameAsOld), findsOneWidget);

        // Length 8 digits -> Fair
        await tester.enterText(fields.at(1), '12345678');
        await tester.pumpAndSettle();
        expect(find.text(pwdT.strengthFair), findsOneWidget);

        // Length >= 8 + alpha + digit + symbol -> Strong
        await tester.enterText(fields.at(1), 'NewPass123!');
        await tester.pumpAndSettle();
        expect(find.text(pwdT.strengthStrong), findsOneWidget);

        // Mismatch confirm rejected
        await tester.enterText(fields.at(2), 'Different123!');
        await tester.tap(find.text(pwdT.saveChanges));
        await tester.pumpAndSettle();
        expect(find.text(t.auth.validation.passwordMismatch), findsOneWidget);

        // Matching confirm shows check icon & submits successfully
        await tester.enterText(fields.at(2), 'NewPass123!');
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);

        await tester.tap(find.text(pwdT.saveChanges));
        await tester.pumpAndSettle();

        expect(session.lastOldPwd, 'OldPass123!');
        expect(session.lastNewPwd, 'NewPass123!');
        expect(find.text(pwdT.success), findsOneWidget);
        expect(find.text(pwdT.successMessage), findsOneWidget);

        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();
        expect(find.text(pwdT.success), findsNothing);
      },
    );

    testWidgets(
      'Update dialogs (already latest & new version) and Logout dialog render aligned UI in dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1) Already latest dialog
        final latestCtrl = ResourceController<UpdateInfo>(
          () async => const UpdateInfo(
            currentVersion: '2.0.0',
            hasUpdate: false,
          ),
        );
        await tester.pumpWidget(
          createSubject(
            updateController: latestCtrl,
            themeMode: ThemeMode.dark,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.support.update.listTitle));
        await tester.pumpAndSettle();

        expect(find.byType(NanoHaloIcon), findsOneWidget);
        expect(find.text(t.settings.support.update.alreadyLatest), findsOneWidget);
        expect(find.text(t.settings.support.update.gotIt), findsOneWidget);

        await tester.tap(find.text(t.settings.support.update.gotIt));
        await tester.pumpAndSettle();
        expect(find.text(t.settings.support.update.alreadyLatest), findsNothing);

        // 2) New version update dialog
        final newCtrl = ResourceController<UpdateInfo>(
          () async => const UpdateInfo(
            currentVersion: '2.0.0',
            newVersion: '1.0.11',
            downloadUrl: 'https://example.com',
            hasUpdate: true,
          ),
        );
        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('update_new_case'),
            child: createSubject(
              updateController: newCtrl,
              themeMode: ThemeMode.dark,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.support.update.listTitle));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(find.byType(NanoHaloIcon), findsOneWidget);
        expect(find.text('v1.0.11'), findsOneWidget);

        await tester.tap(find.text(t.general.cancel));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(NanoUpdateDialog), findsNothing);

        // 3) Logout dialog (cancel then confirm navigates to /home)
        final session = _FakeSessionController();
        final router = GoRouter(
          initialLocation: '/settings',
          routes: [
            GoRoute(
              path: '/settings',
              builder: (_, _) => const NanoSettingsPage(),
            ),
            GoRoute(
              path: '/home',
              builder: (_, _) => const Scaffold(body: Text('Home Screen')),
            ),
          ],
        );
        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('logout_case'),
            child: createSubject(
              sessionController: session,
              themeMode: ThemeMode.dark,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.settings.account.logout.listTitle));
        await tester.pumpAndSettle();
        expect(find.text(t.settings.account.logout.confirm), findsOneWidget);

        await tester.tap(find.text(t.general.cancel));
        await tester.pumpAndSettle();
        expect(session.logoutCalls, 0);

        await tester.tap(find.text(t.settings.account.logout.listTitle));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        expect(session.logoutCalls, 1);
        expect(find.text('Home Screen'), findsOneWidget);
      },
    );

    testWidgets(
      'hides proxyMode setting on macOS while keeping localPort and other connection tiles',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createSubject(operatingSystem: 'macos'));
        await tester.pumpAndSettle();

        expect(find.text(t.settings.connection.proxyMode.listTitle), findsNothing);
        expect(find.text(t.settings.connection.localPort), findsOneWidget);
        expect(find.text(t.settings.connection.routeMode.listTitle), findsOneWidget);
        expect(find.text(t.settings.connection.safeDns.title), findsOneWidget);
      },
    );

    test('macOS forces default mixed proxyMode even when tun was previously persisted', () async {
      final prefs = _FakePreferences();
      await prefs.write('proxyMode', 'tun');

      final controller = SettingsController(
        prefs,
        restart: () async {},
        tunSupported: false,
      );

      expect(controller.state.connection.proxyMode, 'mixed');
      await expectLater(
        () => controller.update(proxyMode: 'tun'),
        throwsA(
          isA<OperationException>().having(
            (e) => e.kind,
            'kind',
            FailureKind.unsupportedMode,
          ),
        ),
      );

      final patched = patchConnectionConfig(
        {
          'experimental': {'clash_api': {'default_mode': 'auto'}},
          'route': {
            'rules': [
              {'inbound': ['tun-in', 'mixed-in']},
            ],
          },
          'inbounds': [],
          'dns': {'servers': []},
        },
        const ConnectionSettings(proxyMode: 'tun', listenPort: 65532),
        'macos',
      );
      expect(patched, contains('"tag":"mixed-in"'));
      expect(patched, isNot(contains('"tag":"tun-in"')));
    });
    testWidgets(
      'Phantom SettingsPage hides proxyMode on macOS while showing it on Windows',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          TranslationProvider(
            child: createSubject(
              operatingSystem: 'macos',
              home: const phantom_settings.SettingsPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.settings.connection.proxyMode.listTitle), findsNothing);
        expect(find.text(t.settings.connection.localPort), findsOneWidget);

        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('phantom_windows'),
            child: TranslationProvider(
              child: createSubject(
                operatingSystem: 'windows',
                home: const phantom_settings.SettingsPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.settings.connection.proxyMode.listTitle), findsOneWidget);
        expect(find.text(t.settings.connection.localPort), findsOneWidget);
      },
    );
  });
}
