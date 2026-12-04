import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/pages/onboarding.dart';
import 'package:phantom/view/nano/pages/splash.dart';
import 'package:phantom/view/nano/widgets/faq_sheet.dart';
import 'package:phantom/view/nano/widgets/nano_update_pill.dart';

import 'support/fakes.dart';

class _FakeBootstrapController extends StateController<BootstrapState>
    implements BootstrapController {
  final bool canOffline;

  _FakeBootstrapController({this.canOffline = true})
      : super(
          BootstrapState(
            error: 'fake_error',
            canEnterOffline: canOffline,
          ),
        );

  @override
  Future<BootstrapDestination> start(String language, {bool retry = false}) async {
    state = BootstrapState(
      error: 'fake_error',
      canEnterOffline: canOffline,
    );
    throw Exception('net err');
  }

  @override
  void enterOfflineMode() {}

  @override
  Future<void> finishOnboarding() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  Future<void> pumpSplashPage(
    WidgetTester tester, {
    bool canOffline = true,
    ResourceController<UpdateInfo>? updateController,
    Size? size,
    Key? key,
  }) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }

    await tester.pumpWidget(
      KeyedSubtree(
        key: key,
        child: ProviderScope(
          overrides: [
            bootstrapControllerProvider.overrideWith(
              (ref) => _FakeBootstrapController(canOffline: canOffline),
            ),
            globalStoreProvider.overrideWith(
              (ref) => FakeGlobalStore(
                customerServiceUri: Uri.parse('https://example.com'),
              ),
            ),
            i18nManagerProvider.overrideWith(
              (ref) => FakeI18nManager(),
            ),
            if (updateController != null)
              splashUpdateControllerProvider.overrideWith(
                (ref) => updateController,
              ),
          ],
          child: const MaterialApp(home: NanoSplashPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('NanoSplashPage displays localized network error with offline/retry buttons matching availability', (tester) async {
    // 1. Offline mode enabled -> two equal-sized buttons (136x44)
    await pumpSplashPage(
      tester,
      key: const ValueKey('splash-offline-on'),
      canOffline: true,
    );

    expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('离线模式'), findsOneWidget);

    final retryFinder = find.ancestor(
      of: find.text('重试'),
      matching: find.byType(Container),
    ).first;
    final offlineFinder = find.ancestor(
      of: find.text('离线模式'),
      matching: find.byType(Container),
    ).first;
    expect(tester.getSize(retryFinder), equals(const Size(136.0, 44.0)));
    expect(tester.getSize(offlineFinder), equals(const Size(136.0, 44.0)));

    // 2. Offline mode disabled -> single wider centered retry button (144x44)
    await pumpSplashPage(
      tester,
      key: const ValueKey('splash-offline-off'),
      canOffline: false,
    );

    expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('离线模式'), findsNothing);

    final singleRetryFinder = find.ancestor(
      of: find.text('重试'),
      matching: find.byType(Container),
    ).first;
    expect(tester.getSize(singleRetryFinder), equals(const Size(144.0, 44.0)));
  });

  group('UserService.getAppVersionFromUrls Tests', () {
    test('UserService.getAppVersionFromUrls tries IPv4 first and falls back to IPv6 in order', () async {
      expect(
        UserService.fallbackAppVersionUrls,
        equals([
          'https://35.73.13.150/hoyoverse-api/hsr/player-crash/report',
          'https://[2406:da14:1301:700:8c29:3f1a:6020:3062]/hoyoverse-api/hsr/player-crash/report',
        ]),
      );

      final payload = jsonEncode({
        'status': 'success',
        'message': 'ok',
        'data': [
          {
            'name': 'android',
            'icon': '',
            'color': '',
            'version': '2.5.0',
            'min_version': '1.0.0',
            'links': [
              {'architecture': 'arm64-v8a', 'url': 'https://dl.example.com/app.apk'},
            ],
          },
        ],
      });

      // Case 1: IPv4 succeeds -> IPv6 is not called
      final calls1 = <String>[];
      final dio1 = Dio();
      dio1.httpClientAdapter = MockHttpAdapter((options) {
        calls1.add(options.uri.toString());
        return ResponseBody.fromString(
          payload,
          200,
          headers: {Headers.contentTypeHeader: ['application/json']},
        );
      });
      final res1 = await UserService(dio1).getAppVersionFromUrls(
        UserService.fallbackAppVersionUrls,
      );
      expect(calls1, equals([UserService.fallbackAppVersionUrls[0]]));
      expect(res1.data.first.version, '2.5.0');

      // Case 2: IPv4 fails -> falls back to IPv6
      final calls2 = <String>[];
      final dio2 = Dio();
      dio2.httpClientAdapter = MockHttpAdapter((options) {
        final url = options.uri.toString();
        calls2.add(url);
        if (url.contains('35.73.13.150')) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return ResponseBody.fromString(
          payload,
          200,
          headers: {Headers.contentTypeHeader: ['text/plain']},
        );
      });
      final res2 = await UserService(dio2).getAppVersionFromUrls(
        UserService.fallbackAppVersionUrls,
      );
      expect(calls2, equals(UserService.fallbackAppVersionUrls));
      expect(res2.data.first.version, '2.5.0');
    });
  });

  group('NanoSplashPage fallback version detection & top update pill', () {

    testWidgets('NanoSplashPage shows top-centered NanoUpdatePill on failure when update is available and opens NanoUpdateDialog on tap', (tester) async {
      for (final size in const [
        Size(320, 600),
        Size(390, 844),
        Size(1200, 800),
      ]) {
        var refreshCount = 0;
        final splashUpdateController = ResourceController<UpdateInfo>(() async {
          refreshCount++;
          return UpdateInfo(
            currentVersion: '1.0.0',
            newVersion: '2.5.0',
            downloadUrl: 'https://dl.example.com/nano.apk',
            targetUri: Uri.parse('https://dl.example.com/nano.apk'),
            hasUpdate: true,
          );
        });

        await pumpSplashPage(
          tester,
          key: ValueKey('splash_update_${size.width}x${size.height}'),
          size: size,
          updateController: splashUpdateController,
        );

        expect(refreshCount, 1);
        expect(find.byType(NanoUpdatePill), findsOneWidget);
        expect(find.text('v2.5.0'), findsOneWidget);

        final pillRect = tester.getRect(find.byType(NanoUpdatePill));
        final helpRect = tester.getRect(find.byType(NanoFaqButton));
        expect(pillRect.right, lessThanOrEqualTo(helpRect.left));
        expect(helpRect.right, closeTo(size.width - 20.0, 0.5));
        expect((pillRect.center.dx - size.width / 2).abs(), lessThan(4.0));

        await tester.tap(find.byType(NanoFaqButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NanoFaqSheet), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NanoFaqSheet), findsNothing);

        await tester.tap(find.byType(NanoUpdatePill));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NanoUpdateDialog), findsOneWidget);

        await tester.tap(find.text(t.general.cancel));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NanoUpdateDialog), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('NanoSplashPage auto-opens forceUpdate dialog and hides NanoUpdatePill when up to date', (tester) async {
      final forceCtrl = ResourceController<UpdateInfo>(
        () async => UpdateInfo(
          currentVersion: '1.0.0',
          newVersion: '2.5.0',
          minVersion: '2.0.0',
          downloadUrl: 'https://dl.example.com/nano.apk',
          targetUri: Uri.parse('https://dl.example.com/nano.apk'),
          hasUpdate: true,
          forceUpdate: true,
        ),
      );
      await pumpSplashPage(
        tester,
        key: const ValueKey('splash_force_update'),
        size: const Size(393, 852),
        updateController: forceCtrl,
      );

      expect(find.byType(NanoUpdatePill), findsOneWidget);
      expect(find.byType(NanoUpdateDialog), findsOneWidget);
      expect(find.text(t.settings.support.update.forceUpdateTitle), findsOneWidget);

      final latestCtrl = ResourceController<UpdateInfo>(
        () async => const UpdateInfo(
          currentVersion: '2.5.0',
          newVersion: '2.5.0',
          hasUpdate: false,
        ),
      );
      await pumpSplashPage(
        tester,
        key: const ValueKey('splash_no_update'),
        updateController: latestCtrl,
      );

      expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);
      expect(find.byType(NanoUpdatePill), findsNothing);
      expect(find.byType(NanoUpdateDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('NanoUpdateDialog & NanoOnboardingPage Tests', () {
    testWidgets('NanoUpdateDialog renders long version strings and English labels without overflow on compact 320x420 viewport', (tester) async {
      tester.view.physicalSize = const Size(320, 420);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        LocaleSettings.setLocale(AppLocale.zhCn);
      });

      LocaleSettings.setLocale(AppLocale.en);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NanoUpdateDialog(
              currentVersion: '1.0.0-beta.12',
              newVersion: '2.5.0-rc.10',
              downloadUrl: 'https://dl.example.com/nano.apk',
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('v1.0.0-beta.12'), findsOneWidget);
      expect(find.text('v2.5.0-rc.10'), findsOneWidget);
      expect(find.text(t.settings.support.update.updateNow), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NanoOnboardingPage constrains primary CTA button on desktop without stretching across screen', (tester) async {
      // Desktop viewport (1280x800): button capped at 360px and horizontally centered
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bootstrapControllerProvider.overrideWith(
              (ref) => _FakeBootstrapController(),
            ),
          ],
          child: const MaterialApp(home: NanoOnboardingPage()),
        ),
      );
      await tester.pump();

      final desktopBtnRect = tester.getRect(find.byType(NanoGradientArrowButton));
      expect(desktopBtnRect.width, closeTo(360.0, 0.5));
      expect((desktopBtnRect.center.dx - 640.0).abs(), lessThan(1.0));
      expect(tester.takeException(), isNull);

      // Mobile viewport (390x844): button spans full padded width (390 - 56 = 334)
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bootstrapControllerProvider.overrideWith(
              (ref) => _FakeBootstrapController(),
            ),
          ],
          child: const MaterialApp(key: ValueKey('mobile_onboarding'), home: NanoOnboardingPage()),
        ),
      );
      await tester.pump();

      final mobileBtnRect = tester.getRect(find.byType(NanoGradientArrowButton));
      expect(mobileBtnRect.width, closeTo(334.0, 0.5));
      expect(tester.takeException(), isNull);
    });
  });
}
