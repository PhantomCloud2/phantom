import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/pages/splash.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/nano/widgets/nano_update_pill.dart';

class _FakeBootstrapController extends StateController<BootstrapState>
    implements BootstrapController {
  final bool canOffline;
  final Object? offlineError;

  _FakeBootstrapController({this.canOffline = true, this.offlineError})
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
  void enterOfflineMode() {
    if (offlineError != null) {
      throw offlineError!;
    }
  }

  @override
  Future<void> finishOnboarding() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockGlobalStore extends ChangeNotifier implements GlobalStore {
  final String _chatUrl;

  _MockGlobalStore({String chatUrl = ''}) : _chatUrl = chatUrl;

  @override
  String get chatUrl => _chatUrl;

  @override
  Uri get customerServiceUri => Uri.parse('https://example.com');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeI18nManager extends ChangeNotifier implements I18nManager {
  @override
  String get currentLanguageCode => 'zh_CN';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  testWidgets('NanoSplashPage displays localized network error and equal-sized buttons', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith((ref) => _FakeBootstrapController(canOffline: true)),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: const MaterialApp(
          home: NanoSplashPage(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    // Verify error text
    expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);

    // Verify buttons
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('离线模式'), findsOneWidget);

    // Verify equal size of both buttons
    final retryFinder = find.ancestor(
      of: find.text('重试'),
      matching: find.byType(Container),
    ).first;
    final offlineFinder = find.ancestor(
      of: find.text('离线模式'),
      matching: find.byType(Container),
    ).first;

    final retrySize = tester.getSize(retryFinder);
    final offlineSize = tester.getSize(offlineFinder);

    expect(retrySize.width, equals(136.0));
    expect(retrySize.height, equals(44.0));
    expect(offlineSize.width, equals(136.0));
    expect(offlineSize.height, equals(44.0));
  });

  testWidgets('NanoSplashPage displays single centered retry button when offline mode is disabled', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith((ref) => _FakeBootstrapController(canOffline: false)),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: const MaterialApp(
          home: NanoSplashPage(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('离线模式'), findsNothing);

    final retryFinder = find.ancestor(
      of: find.text('重试'),
      matching: find.byType(Container),
    ).first;

    final retrySize = tester.getSize(retryFinder);
    expect(retrySize.width, equals(144.0));
    expect(retrySize.height, equals(44.0));
  });

  testWidgets('NanoSplashPage configures transparent dark-icon status bar, full-bleed background, and light purple support FAB', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith((ref) => _FakeBootstrapController(canOffline: true)),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore(chatUrl: 'https://support.example.com')),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 47, bottom: 34),
            ),
            child: NanoSplashPage(),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    // Verify SystemUiOverlayStyle on AnnotatedRegion
    final annotatedFinder = find.descendant(
      of: find.byType(NanoSplashPage),
      matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    expect(annotatedFinder, findsOneWidget);
    final annotated = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(annotatedFinder);
    expect(annotated.value.statusBarColor, equals(Colors.transparent));
    expect(annotated.value.statusBarIconBrightness, equals(Brightness.dark));
    expect(annotated.value.statusBarBrightness, equals(Brightness.light));

    // Verify no AppBar clips the background Stack and help button respects top SafeArea
    expect(find.byType(AppBar), findsNothing);
    final helpButtonFinder = find.byIcon(Icons.help_outline_rounded);
    expect(helpButtonFinder, findsOneWidget);
    expect(tester.getTopLeft(helpButtonFinder).dy, greaterThanOrEqualTo(47.0));

    // Verify customer service FAB uses the lighter NanoColors.storeBtn1 purple
    final fabFinder = find.byType(FloatingActionButton);
    expect(fabFinder, findsOneWidget);
    final fab = tester.widget<FloatingActionButton>(fabFinder);
    expect(fab.backgroundColor, equals(NanoColors.storeBtn1));
  });

  testWidgets('NanoSplashPage offline mode failure shows unified NanoStatusAlertDialog', (tester) async {
    final prevBrand = BrandConfig.current;
    BrandConfig.current = BrandConfig.nano;
    addTearDown(() => BrandConfig.current = prevBrand);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith(
            (ref) => _FakeBootstrapController(
              canOffline: true,
              offlineError: const OperationException(
                FailureKind.offlineConfigMissing,
              ),
            ),
          ),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: MaterialApp(
          theme: NanoTheme.light(),
          home: const NanoSplashPage(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    await tester.tap(find.text(t.splash.offlineMode));
    await tester.pumpAndSettle();

    expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
    expect(find.byType(NanoHaloIcon), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(t.general.error), findsOneWidget);
    expect(find.text(t.proxies.offlineConfigEmpty), findsOneWidget);

    await tester.tap(find.text(t.general.confirm));
    await tester.pumpAndSettle();

    expect(find.byType(NanoStatusAlertDialog), findsNothing);
  });

  group('NanoSplashPage fallback version detection & top update pill', () {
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
      dio1.httpClientAdapter = _MockHttpAdapter((options) {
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
      dio2.httpClientAdapter = _MockHttpAdapter((options) {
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

    testWidgets('NanoSplashPage shows top-centered NanoUpdatePill on failure when update is available and opens NanoUpdateDialog on tap', (tester) async {
      addTearDown(() => tester.view.resetPhysicalSize());

      for (final size in const [
        Size(320, 600),
        Size(375, 600),
        Size(390, 844),
        Size(1200, 800),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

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

        await tester.pumpWidget(
          KeyedSubtree(
            key: ValueKey('splash_update_${size.width}x${size.height}'),
            child: ProviderScope(
              overrides: [
                bootstrapControllerProvider.overrideWith(
                  (ref) => _FakeBootstrapController(canOffline: true),
                ),
                globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
                i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
                splashUpdateControllerProvider.overrideWith(
                  (ref) => splashUpdateController,
                ),
              ],
              child: const MaterialApp(
                home: NanoSplashPage(),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(refreshCount, 1);
        expect(find.byType(NanoUpdatePill), findsOneWidget);
        expect(find.text('v2.5.0'), findsOneWidget);

        final pillRect = tester.getRect(find.byType(NanoUpdatePill));
        final helpRect = tester.getRect(find.byIcon(Icons.help_outline_rounded));
        expect(pillRect.right, lessThanOrEqualTo(helpRect.left));
        expect((pillRect.center.dx - size.width / 2).abs(), lessThan(4.0));

        await tester.tap(find.byType(NanoUpdatePill));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(find.text('v1.0.0'), findsOneWidget);
        expect(find.text('v2.5.0'), findsWidgets);

        await tester.tap(find.text(t.general.cancel));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NanoUpdateDialog), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('NanoSplashPage opens non-dismissible NanoUpdateDialog on forceUpdate', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final splashUpdateController = ResourceController<UpdateInfo>(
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

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bootstrapControllerProvider.overrideWith(
              (ref) => _FakeBootstrapController(canOffline: true),
            ),
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
            splashUpdateControllerProvider.overrideWith(
              (ref) => splashUpdateController,
            ),
          ],
          child: const MaterialApp(
            home: NanoSplashPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(NanoUpdatePill), findsOneWidget);
      expect(find.byType(NanoUpdateDialog), findsOneWidget);
      expect(find.text(t.settings.support.update.forceUpdateTitle), findsOneWidget);
      expect(find.text(t.general.cancel), findsNothing);

      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(NanoUpdateDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NanoSplashPage hides NanoUpdatePill when no update is available', (tester) async {
      final splashUpdateController = ResourceController<UpdateInfo>(
        () async => const UpdateInfo(
          currentVersion: '2.5.0',
          newVersion: '2.5.0',
          hasUpdate: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bootstrapControllerProvider.overrideWith(
              (ref) => _FakeBootstrapController(canOffline: true),
            ),
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
            splashUpdateControllerProvider.overrideWith(
              (ref) => splashUpdateController,
            ),
          ],
          child: const MaterialApp(
            home: NanoSplashPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);
      expect(find.byType(NanoUpdatePill), findsNothing);
      expect(find.byType(NanoUpdateDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NanoUpdateDialog renders long version strings and English labels without overflow on compact 320x420 viewport', (tester) async {
      tester.view.physicalSize = const Size(320, 420);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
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
  });
}

class _MockHttpAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) handler;
  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}
