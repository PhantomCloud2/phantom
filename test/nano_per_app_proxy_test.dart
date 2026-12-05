import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/per_app_proxy_service.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/settings.dart';
import 'package:phantom/view/nano/pages/my/settings.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_per_app_proxy_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

class _FakePerAppProxyService implements PerAppProxyService {
  PerAppProxyConfig storedConfig;
  List<InstalledAppInfo> installedApps;
  List<String> scanResult;
  Completer<List<InstalledAppInfo>>? packagesCompleter;
  Completer<void>? saveCompleter;
  Completer<bool>? permissionCompleter;
  List<InstalledAppInfo> Function()? onGetPackages;
  bool failNextGetPackages = false;
  bool permissionGrantResult = false;
  bool openSettingsResult = true;
  int getPackagesCalls = 0;
  int requestPermissionCalls = 0;
  int openAppSettingsCalls = 0;
  int reloadCalls = 0;
  int saveCalls = 0;
  int scanCalls = 0;
  final StreamController<PerAppScanProgress> progressController =
      StreamController<PerAppScanProgress>.broadcast();

  _FakePerAppProxyService({
    PerAppProxyConfig? initialConfig,
    List<InstalledAppInfo>? apps,
    List<String>? scanResult,
    this.packagesCompleter,
    this.saveCompleter,
    this.failNextGetPackages = false,
  }) : storedConfig = initialConfig ?? const PerAppProxyConfig(),
       installedApps = apps ?? const [],
       scanResult = scanResult ?? const [];

  @override
  Future<PerAppProxyConfig> getConfig() async => storedConfig;

  @override
  Future<void> saveConfig(PerAppProxyConfig config) async {
    final completer = saveCompleter;
    if (completer != null && !completer.isCompleted) {
      await completer.future;
    }
    saveCalls++;
    storedConfig = config;
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledPackages() async {
    getPackagesCalls++;
    if (failNextGetPackages) {
      failNextGetPackages = false;
      throw Exception('Failed to query packages');
    }
    final completer = packagesCompleter;
    if (completer != null) {
      return completer.future;
    }
    final customPackages = onGetPackages;
    if (customPackages != null) {
      return customPackages();
    }
    return installedApps;
  }

  @override
  Future<Uint8List?> getPackageIcon(String packageName, {int size = 72}) async =>
      null;

  @override
  Stream<PerAppScanProgress> watchScanProgress() => progressController.stream;

  @override
  Future<List<String>> scanChinaApps({
    List<String>? packages,
    bool saveToManaged = false,
  }) async {
    scanCalls++;
    progressController.add(
      PerAppScanProgress(
        current: packages?.length ?? installedApps.length,
        total: packages?.length ?? installedApps.length,
      ),
    );
    if (saveToManaged) {
      storedConfig = storedConfig.copyWith(
        managedMode: true,
        managedPackages: scanResult.toSet(),
      );
    }
    return scanResult;
  }

  @override
  Future<bool> reloadVpn() async {
    reloadCalls++;
    return true;
  }

  @override
  Future<bool> requestInstalledAppsPermission() async {
    requestPermissionCalls++;
    final completer = permissionCompleter;
    if (completer != null) {
      return completer.future;
    }
    return permissionGrantResult;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls++;
    return openSettingsResult;
  }

  void dispose() {
    progressController.close();
  }
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PerAppProxyConfig & filterAndSortApps unit tests', () {
    test('effectiveMode, effectivePackages, and hasEffectiveDifference', () {
      const disabledA = PerAppProxyConfig(
        enabled: false,
        mode: PerAppProxyMode.include,
        selectedPackages: {'a'},
      );
      const disabledB = PerAppProxyConfig(
        enabled: false,
        mode: PerAppProxyMode.exclude,
        selectedPackages: {'b'},
      );
      expect(disabledA.hasEffectiveDifference(disabledB), isFalse);

      const managed = PerAppProxyConfig(
        enabled: true,
        mode: PerAppProxyMode.include,
        selectedPackages: {'a'},
        managedMode: true,
        managedPackages: {'com.tencent.mm'},
      );
      expect(managed.effectiveMode, PerAppProxyMode.exclude);
      expect(managed.effectivePackages, {'com.tencent.mm'});
      expect(managed.hasEffectiveDifference(disabledA), isTrue);

      const managedSame = PerAppProxyConfig(
        enabled: true,
        mode: PerAppProxyMode.exclude,
        selectedPackages: {'other'},
        managedMode: true,
        managedPackages: {'com.tencent.mm'},
      );
      expect(managed.hasEffectiveDifference(managedSame), isFalse);

      final withOverride = managed.copyWith(
        managedPackages: {'com.tencent.mm', 'com.bybit.app'},
        managedOverrides: {'com.bybit.app'},
      );
      expect(withOverride.effectivePackages, {'com.tencent.mm'});
      expect(withOverride.hasEffectiveDifference(managed), isFalse);

      final roundTrip = PerAppProxyConfig.fromMap(withOverride.toMap());
      expect(roundTrip.managedOverrides, {'com.bybit.app'});
      expect(roundTrip.effectivePackages, {'com.tencent.mm'});
    });

    test('filterAndSortApps filters, searches, sorts, and pins snapshot', () {
      const apps = [
        InstalledAppInfo(
          packageName: 'com.tencent.mm',
          name: 'WeChat',
          uid: 10100,
          installTime: 200,
          updateTime: 300,
        ),
        InstalledAppInfo(
          packageName: 'com.android.chrome',
          name: 'Chrome',
          uid: 10050,
          installTime: 100,
          updateTime: 500,
        ),
        InstalledAppInfo(
          packageName: 'com.sys.service',
          name: 'SystemSvc',
          uid: 1000,
          isSystemApp: true,
        ),
        InstalledAppInfo(
          packageName: 'com.offline.calc',
          name: 'Calc',
          uid: 10020,
          isOffline: true,
        ),
        InstalledAppInfo(
          packageName: 'com.disabled.app',
          name: 'Disabled',
          uid: 10030,
          isDisabled: true,
        ),
      ];

      final defaultFiltered = filterAndSortApps(apps);
      expect(
        defaultFiltered.map((e) => e.packageName),
        ['com.android.chrome', 'com.sys.service', 'com.tencent.mm'],
      );

      final hideSystem = filterAndSortApps(apps, hideSystemApps: true);
      expect(
        hideSystem.map((e) => e.packageName),
        ['com.android.chrome', 'com.tencent.mm'],
      );

      final pinned = filterAndSortApps(
        apps,
        hideSystemApps: true,
        pinnedPackages: {'com.tencent.mm'},
      );
      expect(pinned.first.packageName, 'com.tencent.mm');

      final byUid = filterAndSortApps(
        apps,
        hideSystemApps: true,
        query: '10100',
        sortMode: PerAppSortMode.uid,
      );
      expect(byUid.map((e) => e.packageName), ['com.tencent.mm']);
    });

    test('parseInstalledAppsPayload parses wire lists and handles empty/null', () {
      expect(parseInstalledAppsPayload(null), isEmpty);
      expect(parseInstalledAppsPayload(const []), isEmpty);

      final parsed = parseInstalledAppsPayload([
        ['com.tencent.mm', 'WeChat', 10100, false, false, false, 100, 200],
        ['incomplete'],
      ]);
      expect(parsed, hasLength(1));
      expect(parsed.first.packageName, 'com.tencent.mm');
      expect(parsed.first.name, 'WeChat');
      expect(parsed.first.uid, 10100);
      expect(parsed.first.installTime, 100);
      expect(parsed.first.updateTime, 200);
    });
  });

  group('Nano Settings & PerAppProxyPage widget tests', () {
    Widget wrap({
      required String os,
      required PerAppProxyService service,
      SingboxStatus vpnStatus = const SingboxStatus.stopped(),
      Widget? home,
    }) {
      final prefs = InMemoryPreferences();
      final settingsCtrl = SettingsController(
        prefs,
        restart: () async {},
        tunSupported: true,
      );
      return ProviderScope(
        overrides: [
          operatingSystemProvider.overrideWithValue(os),
          perAppProxyServiceProvider.overrideWithValue(service),
          preferencesProvider.overrideWithValue(prefs),
          globalStoreProvider.overrideWith(
            (ref) => FakeGlobalStore(
              isLogin: false,
              curPackage: const AppDeviceInfo(version: '2.0.0', os: 'android'),
            ),
          ),
          i18nManagerProvider.overrideWith((ref) => FakeI18nManager()),
          settingsControllerProvider.overrideWith((ref) => settingsCtrl),
          singboxStateProvider.overrideWith(
            (ref) => FakeConnectionController(status: vpnStatus),
          ),
          sessionControllerProvider.overrideWith(
            (ref) => FakeSessionController(),
          ),
          deviceInfoProvider.overrideWithValue(
            () async => const AppDeviceInfo(version: '2.0.0', os: 'android'),
          ),
        ],
        child: MaterialApp(home: home ?? const NanoSettingsPage()),
      );
    }

    testWidgets(
      'NanoSettingsPage shows Per-App Proxy entry only on Android',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(
            enabled: true,
            mode: PerAppProxyMode.exclude,
            selectedPackages: {'com.tencent.mm'},
          ),
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(wrap(os: 'android', service: service));
        await tester.pumpAndSettle();

        expect(find.text(t.settings.connection.perAppProxy.title), findsOneWidget);
        expect(
          find.text(t.settings.connection.perAppProxy.excludeSummary(count: 1)),
          findsOneWidget,
        );

        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('ios_case'),
            child: wrap(os: 'ios', service: service),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.settings.connection.perAppProxy.title), findsNothing);
      },
    );

    testWidgets(
      'NanoPerAppProxyPage toggles, scans China apps, and reloads VPN once on exit',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: false),
          apps: const [
            InstalledAppInfo(
              packageName: 'com.tencent.mm',
              name: 'WeChat',
              uid: 10100,
            ),
            InstalledAppInfo(
              packageName: 'com.android.chrome',
              name: 'Chrome',
              uid: 10050,
            ),
          ],
          scanResult: const ['com.tencent.mm'],
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            vpnStatus: const SingboxStatus.started(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NanoPerAppProxyPage(),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> pumpFrames([int ms = 300]) async {
          await tester.pump();
          await tester.pump(Duration(milliseconds: ms ~/ 2));
          await tester.pump(Duration(milliseconds: ms ~/ 2));
          await tester.pump();
        }

        await tester.tap(find.text('Open'));
        await pumpFrames();

        // Enable per-app proxy (pending reload banner has repeating NanoPulsingDot)
        final pp = t.settings.connection.perAppProxy;
        await tester.tap(find.text(pp.enableTitle));
        await pumpFrames();

        expect(service.storedConfig.enabled, isTrue);
        expect(find.text('WeChat'), findsOneWidget);
        expect(find.text('Chrome'), findsOneWidget);
        expect(find.text(pp.pendingReloadBanner), findsOneWidget);

        // Scan China apps -> select matched app
        await tester.tap(find.text(pp.scanChinaApps));
        await pumpFrames();
        expect(tester.takeException(), isNull);
        expect(service.scanCalls, 1);
        expect(find.text(pp.scanResultTitle), findsOneWidget);
        expect(find.text('WeChat (com.tencent.mm)'), findsOneWidget);

        await tester.tap(find.text(pp.actionSelect));
        await pumpFrames();
        expect(service.storedConfig.selectedPackages, {'com.tencent.mm'});

        // Search in manual mode -> hides WeChat and leaves Chrome
        await tester.enterText(find.byType(TextField), 'Chrome');
        await pumpFrames();
        expect(find.text('com.android.chrome'), findsOneWidget);
        expect(find.text('WeChat'), findsNothing);

        // Switch to managed mode -> auto-scans and shows managed app without stale search filter
        await tester.tap(find.text(pp.managedTitle));
        await pumpFrames();
        expect(service.storedConfig.managedMode, isTrue);
        expect(find.text(pp.managedBanner(count: 1)), findsOneWidget);
        expect(find.text(pp.managedChip), findsOneWidget);
        expect(find.text('WeChat'), findsOneWidget);

        // Tap excluded app in managed mode -> overrides it to proxied and keeps override across rescan
        await tester.tap(find.text('WeChat'));
        await pumpFrames();
        expect(service.storedConfig.managedOverrides, {'com.tencent.mm'});
        expect(service.storedConfig.effectivePackages, isEmpty);
        expect(find.text(pp.managedBanner(count: 0)), findsOneWidget);
        expect(find.text(pp.managedProxyChip), findsOneWidget);

        await tester.tap(find.text(pp.rescan));
        await pumpFrames();
        expect(service.storedConfig.managedOverrides, {'com.tencent.mm'});
        expect(service.storedConfig.effectivePackages, isEmpty);
        expect(find.text(pp.managedProxyChip), findsOneWidget);

        // Toggle back to excluded
        await tester.tap(find.text('WeChat'));
        await pumpFrames();
        expect(service.storedConfig.managedOverrides, isEmpty);
        expect(service.storedConfig.effectivePackages, {'com.tencent.mm'});
        expect(find.text(pp.managedChip), findsOneWidget);

        // Pop page -> triggers single VPN reload
        expect(service.reloadCalls, 0);
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();
        expect(service.reloadCalls, 1);
      },
    );

    testWidgets(
      'Lazy-loads packages on enable and survives slow load without reverting switch',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final completer = Completer<List<InstalledAppInfo>>();
        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: false),
          packagesCompleter: completer,
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pumpAndSettle();

        final pp = t.settings.connection.perAppProxy;
        // Opening while disabled must NOT scan installed packages eagerly.
        expect(service.getPackagesCalls, 0);

        // Tap Enable -> starts package loading immediately.
        await tester.tap(find.text(pp.enableTitle));
        await tester.pump();

        expect(service.getPackagesCalls, 1);
        expect(service.storedConfig.enabled, isTrue);
        expect(find.text(pp.loadingApps), findsOneWidget);

        // Complete slow load -> switch remains ON and apps render.
        completer.complete(const [
          InstalledAppInfo(
            packageName: 'com.tencent.mm',
            name: 'WeChat',
            uid: 10100,
          ),
        ]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text(pp.loadingApps), findsNothing);
        expect(find.text('WeChat'), findsOneWidget);
        expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
      },
    );

    testWidgets(
      'Shows retry on package load failure and refreshes via overflow menu',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [
            InstalledAppInfo(
              packageName: 'com.tencent.mm',
              name: 'WeChat',
              uid: 10100,
            ),
          ],
          failNextGetPackages: true,
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final pp = t.settings.connection.perAppProxy;
        expect(service.getPackagesCalls, 1);
        expect(find.text(pp.loadAppsFailed), findsOneWidget);
        expect(find.text(t.general.retry), findsOneWidget);

        // Retry -> succeeds and renders app list.
        await tester.tap(find.text(t.general.retry));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(service.getPackagesCalls, 2);
        expect(find.text('WeChat'), findsOneWidget);

        // Manual refresh via overflow menu -> re-queries packages.
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text(pp.refreshApps));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(service.getPackagesCalls, 3);
        expect(find.text('WeChat'), findsOneWidget);
      },
    );

    testWidgets(
      'reloadVpn on exit waits for pending saveConfig to finish',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final saveCompleter = Completer<void>();
        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [
            InstalledAppInfo(
              packageName: 'com.tencent.mm',
              name: 'WeChat',
              uid: 10100,
            ),
          ],
          saveCompleter: saveCompleter,
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            vpnStatus: const SingboxStatus.started(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NanoPerAppProxyPage(),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Toggle app while saveConfig is blocked on saveCompleter, then immediately pop.
        await tester.tap(find.text('WeChat'));
        await tester.pump();
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        expect(service.saveCalls, 0);
        expect(service.reloadCalls, 0);

        // Complete save -> reloadVpn now fires after persistence completes.
        saveCompleter.complete();
        await tester.pumpAndSettle();

        expect(service.saveCalls, 1);
        expect(service.storedConfig.selectedPackages, {'com.tencent.mm'});
        expect(service.reloadCalls, 1);
      },
    );

    testWidgets(
      'Managed rescan refreshes installed apps cache when new package is found',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(
            enabled: true,
            managedMode: true,
            managedPackages: {'com.tencent.mm'},
          ),
          apps: const [
            InstalledAppInfo(
              packageName: 'com.tencent.mm',
              name: 'WeChat',
              uid: 10100,
            ),
          ],
          scanResult: const ['com.tencent.mm'],
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final pp = t.settings.connection.perAppProxy;
        expect(service.getPackagesCalls, 1);
        expect(find.text('WeChat'), findsOneWidget);

        // Simulate user installing a new China app and tapping Rescan.
        service.installedApps = const [
          InstalledAppInfo(
            packageName: 'com.tencent.mm',
            name: 'WeChat',
            uid: 10100,
          ),
          InstalledAppInfo(
            packageName: 'com.eg.android.AlipayGphone',
            name: 'Alipay',
            uid: 10101,
          ),
        ];
        service.scanResult = const [
          'com.tencent.mm',
          'com.eg.android.AlipayGphone',
        ];

        await tester.tap(find.text(pp.rescan));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(service.getPackagesCalls, 2);
        expect(find.text('WeChat'), findsOneWidget);
        expect(find.text('Alipay'), findsOneWidget);
      },
    );

    testWidgets(
      'Overflow menu displays collapsed sections, switches accordion groups, and executes actions',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [
            InstalledAppInfo(
              packageName: 'com.tencent.mm',
              name: 'WeChat',
              uid: 10100,
            ),
            InstalledAppInfo(
              packageName: 'com.disabled.app',
              name: 'DisabledApp',
              uid: 10101,
              isDisabled: true,
            ),
          ],
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final pp = t.settings.connection.perAppProxy;
        expect(find.text('DisabledApp'), findsNothing);

        // Open overflow menu -> headers visible, nested items collapsed.
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();

        expect(find.text(pp.menuSort), findsOneWidget);
        expect(find.text(pp.menuFilter), findsOneWidget);
        expect(find.text(pp.menuSelect), findsOneWidget);
        expect(find.text(pp.menuBackup), findsOneWidget);
        expect(find.text(pp.refreshApps), findsOneWidget);
        expect(find.text(pp.sortPackage), findsNothing);
        expect(find.text(pp.hideDisabledApps), findsNothing);
        expect(find.text(pp.selectAll), findsNothing);

        // Expand Sort section -> shows sort options.
        await tester.tap(find.text(pp.menuSort));
        await tester.pumpAndSettle();
        expect(find.text(pp.sortPackage), findsOneWidget);
        expect(find.text(pp.sortReverse), findsOneWidget);

        // Expand Filter section -> collapses Sort, shows Filter, and stays open on toggle.
        await tester.tap(find.text(pp.menuFilter));
        await tester.pumpAndSettle();
        expect(find.text(pp.sortPackage), findsNothing);
        expect(find.text(pp.hideDisabledApps), findsOneWidget);

        await tester.tap(find.text(pp.hideDisabledApps));
        await tester.pump();
        expect(find.text(pp.hideDisabledApps), findsOneWidget);
        expect(find.text('DisabledApp'), findsOneWidget);

        // Expand Select section and tap Select All -> closes menu and selects visible apps.
        await tester.tap(find.text(pp.menuSelect));
        await tester.pumpAndSettle();
        expect(find.text(pp.selectAll), findsOneWidget);

        await tester.tap(find.text(pp.selectAll));
        await tester.pumpAndSettle();
        expect(find.text(pp.menuSelect), findsNothing);
        expect(
          service.storedConfig.selectedPackages,
          {'com.tencent.mm', 'com.disabled.app'},
        );
      },
    );

    testWidgets(
      'Overflow menu clamps cleanly on short split-screen viewport without errors',
      (tester) async {
        tester.view.physicalSize = const Size(360, 200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [
            InstalledAppInfo(
              packageName: 'com.tencent.mm',
              name: 'WeChat',
              uid: 10100,
            ),
          ],
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text(t.settings.connection.perAppProxy.menuSort),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Empty installed apps triggers permission prompt and recovers when granted',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        var firstFetch = true;
        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [],
        )
          ..permissionGrantResult = true
          ..onGetPackages = () {
            if (firstFetch) {
              firstFetch = false;
              return const [];
            }
            return const [
              InstalledAppInfo(
                packageName: 'com.tencent.mm',
                name: 'WeChat',
                uid: 10100,
              ),
            ];
          };
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(service.requestPermissionCalls, 1);
        expect(service.getPackagesCalls, 2);
        expect(find.text('WeChat'), findsOneWidget);
      },
    );

    testWidgets(
      'Empty installed apps shows guidance card and recovers on Grant & Retry or resume',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [],
        )..permissionGrantResult = false;
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final pp = t.settings.connection.perAppProxy;
        expect(service.getPackagesCalls, 1);
        expect(service.requestPermissionCalls, 1);
        expect(find.text(pp.noInstalledAppsTitle), findsOneWidget);
        expect(find.text(pp.grantAndRetry), findsOneWidget);
        expect(find.text(pp.openAppSettings), findsOneWidget);

        // Tapping Open App Settings delegates to platform handler.
        await tester.tap(find.text(pp.openAppSettings));
        await tester.pump();
        expect(service.openAppSettingsCalls, 1);

        // Grant permission in system settings and return (AppLifecycleState.resumed).
        service.installedApps = const [
          InstalledAppInfo(
            packageName: 'com.tencent.mm',
            name: 'WeChat',
            uid: 10100,
          ),
        ];
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(service.getPackagesCalls, 2);
        expect(find.text('WeChat'), findsOneWidget);
        expect(find.text(pp.noInstalledAppsTitle), findsNothing);
      },
    );

    testWidgets(
      'Grant & Retry ignores duplicate taps and lifecycle resume while permission dialog is active',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakePerAppProxyService(
          initialConfig: const PerAppProxyConfig(enabled: true),
          apps: const [],
        )..permissionGrantResult = false;
        addTearDown(service.dispose);

        await tester.pumpWidget(
          wrap(
            os: 'android',
            service: service,
            home: const NanoPerAppProxyPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final pp = t.settings.connection.perAppProxy;
        expect(service.getPackagesCalls, 1);
        expect(service.requestPermissionCalls, 1);
        expect(find.text(pp.grantAndRetry), findsOneWidget);

        final completer = Completer<bool>();
        service.permissionCompleter = completer;

        // First tap opens permission prompt; second tap and lifecycle resume are ignored while active.
        await tester.tap(find.text(pp.grantAndRetry));
        await tester.pump();
        await tester.tap(find.text(pp.grantAndRetry));
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();

        expect(service.requestPermissionCalls, 2);
        expect(service.getPackagesCalls, 1);

        // Complete permission prompt and verify single reload populates apps.
        service.installedApps = const [
          InstalledAppInfo(
            packageName: 'com.tencent.mm',
            name: 'WeChat',
            uid: 10100,
          ),
        ];
        completer.complete(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(service.getPackagesCalls, 2);
        expect(find.text('WeChat'), findsOneWidget);
      },
    );
  });
}
