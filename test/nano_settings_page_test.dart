import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/auto_start_service.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/settings.dart';
import 'package:phantom/state/theme.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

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
    AutoStartService? autoStartService,
    FakeI18nManager? i18nManager,
    FakeSessionController? sessionController,
    ResourceController<UpdateInfo>? updateController,
    ThemeMode themeMode = ThemeMode.light,
    String? operatingSystem,
    Widget? home,
    RouterConfig<Object>? routerConfig,
  }) {
    final fakeStore = FakeGlobalStore(
      isLogin: isLogin,
      curPackage: curPackage ??
          const AppDeviceInfo(
            version: '2.0.0',
            os: 'macos',
          ),
    );

    final prefs = InMemoryPreferences();
    final controller = settingsController ??
        SettingsController(
          prefs,
          restart: () async {},
          tunSupported: true,
        );
    final i18n = i18nManager ?? FakeI18nManager();
    final session = sessionController ?? FakeSessionController();

    return ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        globalStoreProvider.overrideWith((ref) => fakeStore),
        singboxStateProvider.overrideWith((ref) => FakeConnectionController()),
        settingsControllerProvider.overrideWith((ref) => controller),
        autoStartServiceProvider.overrideWithValue(
          autoStartService ?? _FakeAutoStartService(),
        ),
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

      // General: Language, Theme, Auto-start (on desktop)
      expect(find.text(t.settings.general.lang.title), findsOneWidget);
      expect(find.text(t.settings.general.autoStart.title), findsOneWidget);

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

      // Verify Squircle tiles exist (Random background + Auto-start + Safe DNS switches on desktop)
      expect(find.byType(NanoSettingsTile), findsWidgets);
      expect(find.byType(NanoSettingsTileSwitch), findsNWidgets(3));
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

    testWidgets('Tapping Safe DNS row text and switch both toggle settings controller', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final prefs = InMemoryPreferences();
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

      final safeDnsTileFinder = find.ancestor(
        of: find.text(t.settings.connection.safeDns.title),
        matching: find.byType(NanoSettingsTileSwitch),
      );
      final switchFinder = find.descendant(
        of: safeDnsTileFinder,
        matching: find.byType(Switch),
      );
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

      // Light mode: verify ambient logo glow uses circular shape and unclipped radius (<= 0.5)
      final lightGlowContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(NanoAboutPage),
          matching: find.byType(Container),
        ),
      ).where((c) {
        final dec = c.decoration;
        return dec is BoxDecoration && dec.gradient is RadialGradient;
      }).toList();
      expect(lightGlowContainers, hasLength(1));
      final glowDec = lightGlowContainers.first.decoration! as BoxDecoration;
      expect(glowDec.shape, BoxShape.circle);
      expect((glowDec.gradient! as RadialGradient).radius, lessThanOrEqualTo(0.5));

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

      // Dark mode: ambient logo glow effect is disabled
      final darkGlowContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(NanoAboutPage),
          matching: find.byType(Container),
        ),
      ).where((c) {
        final dec = c.decoration;
        return dec is BoxDecoration && dec.gradient is RadialGradient;
      }).toList();
      expect(darkGlowContainers, isEmpty);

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
      'NanoRouteModeDialog lists Auto Mode first with recommended badge and saves selection',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = InMemoryPreferences();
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

        final prefs = InMemoryPreferences();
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

        final i18n = FakeI18nManager();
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

        final prefs = InMemoryPreferences();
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
        await tester.ensureVisible(find.text(t.terms.pageTitle));
        await tester.pumpAndSettle();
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
        await tester.ensureVisible(find.text(t.privacy.pageTitle));
        await tester.pumpAndSettle();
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

        final session = FakeSessionController();
        await tester.pumpWidget(
          createSubject(
            sessionController: session,
            home: const NanoChangePwdPage(),
          ),
        );
        await tester.pumpAndSettle();

        final pwdT = t.settings.account.resetPwd;
        final saveBtnRect = tester.getRect(find.byType(ElevatedButton));
        expect(saveBtnRect.width, closeTo(360.0, 0.5));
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
        final session = FakeSessionController();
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
      'NanoSettingsPage Appearance tile opens NanoThemeModeDialog and persists dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          TranslationProvider(
            child: createSubject(themeMode: ThemeMode.system),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.settings.general.theme.title), findsOneWidget);
        expect(find.text(t.settings.general.theme.mode.system.name), findsOneWidget);

        await tester.tap(find.text(t.settings.general.theme.title));
        await tester.pumpAndSettle();

        expect(find.text(t.settings.general.theme.dialogTitle), findsOneWidget);

        await tester.tap(find.text(t.settings.general.theme.mode.dark.name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(NanoSettingsPage));
        final container = ProviderScope.containerOf(ctx);
        expect(container.read(themeModeControllerProvider).state, ThemeMode.dark);
        expect(
          container.read(preferencesProvider).read<String>(ThemeModeController.storageKey, ''),
          'dark',
        );
      },
    );

    testWidgets(
      'NanoSettingsPage shows Launch at Startup switch only on desktop and toggles cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeAutoStart = _FakeAutoStartService(enabled: false);
        await tester.pumpWidget(
          createSubject(
            autoStartService: fakeAutoStart,
            operatingSystem: 'windows',
          ),
        );
        await tester.pumpAndSettle();

        final autoStartTile = find.ancestor(
          of: find.text(t.settings.general.autoStart.title),
          matching: find.byType(NanoSettingsTileSwitch),
        );
        final autoStartSwitch = find.descendant(
          of: autoStartTile,
          matching: find.byType(Switch),
        );

        expect(find.text(t.settings.general.autoStart.title), findsOneWidget);
        expect(find.text(t.settings.general.autoStart.desc), findsOneWidget);
        expect(tester.widget<Switch>(autoStartSwitch).value, isFalse);

        // Tap row text -> enables auto-start
        await tester.tap(find.text(t.settings.general.autoStart.title));
        await tester.pumpAndSettle();
        expect(fakeAutoStart.enabled, isTrue);
        expect(tester.widget<Switch>(autoStartSwitch).value, isTrue);

        // Tap switch directly -> disables auto-start
        await tester.tap(autoStartSwitch);
        await tester.pumpAndSettle();
        expect(fakeAutoStart.enabled, isFalse);
        expect(tester.widget<Switch>(autoStartSwitch).value, isFalse);

        // Error during toggle rolls back switch and opens error dialog
        fakeAutoStart.throwOnSet = true;
        await tester.tap(autoStartSwitch);
        await tester.pumpAndSettle();
        expect(fakeAutoStart.enabled, isFalse);
        expect(tester.widget<Switch>(autoStartSwitch).value, isFalse);
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text(t.general.confirm));
        await tester.pumpAndSettle();

        // Hidden on mobile OS (Android / iOS)
        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('autostart_android'),
            child: createSubject(
              autoStartService: fakeAutoStart,
              operatingSystem: 'android',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.settings.general.autoStart.title), findsNothing);

        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('autostart_ios'),
            child: createSubject(
              autoStartService: fakeAutoStart,
              operatingSystem: 'ios',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.settings.general.autoStart.title), findsNothing);
      },
    );

    testWidgets(
      'NanoSettingsPage Random Background switch toggles in light mode and turns grey disabled in dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = InMemoryPreferences();
        final fakeStore = FakeGlobalStore(
          isLogin: true,
          curPackage: const AppDeviceInfo(version: '2.0.0', os: 'macos'),
        );
        final controller = SettingsController(
          prefs,
          restart: () async {},
          tunSupported: true,
        );

        final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.light);
        addTearDown(themeModeNotifier.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(prefs),
              globalStoreProvider.overrideWith((ref) => fakeStore),
              singboxStateProvider.overrideWith((ref) => FakeConnectionController()),
              settingsControllerProvider.overrideWith((ref) => controller),
              autoStartServiceProvider.overrideWithValue(_FakeAutoStartService()),
              i18nManagerProvider.overrideWith((ref) => FakeI18nManager()),
              sessionControllerProvider.overrideWith((ref) => FakeSessionController()),
              deviceInfoProvider.overrideWithValue(() async => fakeStore.curPackage!),
            ],
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeModeNotifier,
              builder: (_, mode, _) => MaterialApp(
                themeMode: mode,
                theme: ThemeData.light(),
                darkTheme: ThemeData.dark(),
                home: const NanoSettingsPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rbTitleFinder = find.text(t.settings.general.randomBackground.title);
        final rbTileFinder = find.ancestor(
          of: rbTitleFinder,
          matching: find.byType(NanoSettingsTileSwitch),
        );
        final rbSwitchFinder = find.descendant(
          of: rbTileFinder,
          matching: find.byType(Switch),
        );

        expect(rbTitleFinder, findsOneWidget);
        expect(find.text(t.settings.general.randomBackground.desc), findsOneWidget);
        var rbSwitch = tester.widget<Switch>(rbSwitchFinder);
        expect(rbSwitch.value, isFalse);
        expect(rbSwitch.onChanged, isNotNull);

        // Toggle ON in light mode -> persists true
        await tester.tap(rbTitleFinder);
        await tester.pumpAndSettle();
        rbSwitch = tester.widget<Switch>(rbSwitchFinder);
        expect(rbSwitch.value, isTrue);
        expect(
          prefs.read<bool>(RandomBackgroundController.storageKey, false),
          isTrue,
        );

        // 2. Dark mode: switch turns grey & disabled, tapping does not alter persisted preference
        themeModeNotifier.value = ThemeMode.dark;
        await tester.pumpAndSettle();

        expect(
          find.text(t.settings.general.randomBackground.disabledDesc),
          findsOneWidget,
        );
        rbSwitch = tester.widget<Switch>(rbSwitchFinder);
        expect(rbSwitch.onChanged, isNull);
        expect(rbSwitch.value, isFalse);
        expect(rbSwitch.activeTrackColor, const Color(0xFF555562));
        expect(rbSwitch.inactiveTrackColor, const Color(0xFF42424E));
        expect(rbSwitch.inactiveThumbColor, const Color(0xFFA0A0AC));

        final tileOpacity = tester.widget<Opacity>(
          find.descendant(
            of: rbTileFinder,
            matching: find.byType(Opacity),
          ).first,
        );
        expect(tileOpacity.opacity, 0.45);

        await tester.tap(rbTitleFinder);
        await tester.pumpAndSettle();
        expect(
          prefs.read<bool>(RandomBackgroundController.storageKey, false),
          isTrue,
        );

        // 3. Switching back to light mode restores active toggle state
        themeModeNotifier.value = ThemeMode.light;
        await tester.pumpAndSettle();
        rbSwitch = tester.widget<Switch>(rbSwitchFinder);
        expect(rbSwitch.onChanged, isNotNull);
        expect(rbSwitch.value, isTrue);
      },
    );
  });
}

class _FakeAutoStartService implements AutoStartService {
  bool enabled;
  bool throwOnSet = false;

  _FakeAutoStartService({
    this.enabled = false,
  });

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool value) async {
    if (throwOnSet) {
      throw StateError('Simulated auto-start failure');
    }
    enabled = value;
  }

  @override
  Future<void> syncIfEnabled() async {}
}
