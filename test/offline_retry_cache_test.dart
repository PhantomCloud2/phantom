import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/services/apis/index.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/services/pow_service.dart';
import 'package:phantom/state/account.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/configuration.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/session.dart';
import 'package:phantom/view/nano/pages/splash.dart';
import 'package:phantom/view/nano/widgets/offline_banner.dart';
import 'package:phantom/view/phantom/pages/home/widget/offline_banner.dart';
import 'package:phantom/view/phantom/pages/splash.dart';

class _InMemoryPreferences implements Preferences {
  final Map<String, dynamic> _data = {};

  @override
  T read<T>(String key, T fallback) => _data[key] as T? ?? fallback;

  @override
  Future<void> write<T>(String key, T value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }
}

class _MockHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(dynamic data, {int statusCode = 200}) {
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(jsonEncode(data))),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ResponseBody _plainResponse(String body, {int statusCode = 200}) {
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(body)),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.textPlainContentType],
    },
  );
}

String _encryptSubConfig(Map<String, dynamic> config) {
  final key = encrypt.Key.fromUtf8(AppCrypto.aesKey);
  final iv = encrypt.IV.fromUtf8(AppCrypto.aesIv);
  final encrypter = encrypt.Encrypter(
    encrypt.AES(key, mode: encrypt.AESMode.cbc),
  );
  return encrypter.encrypt(jsonEncode(config), iv: iv).base64;
}

Map<String, dynamic> _userInfoJson() => {
  'email': 'test@example.com',
  'transfer_enable': 10737418240,
  'last_login_at': 1700000000,
  'created_at': 1700000000,
  'banned': 0,
  'remind_expire': 1,
  'remind_traffic': 1,
  'expired_at': null,
  'balance': 0,
  'commission_balance': 0,
  'plan_id': 1,
  'discount': null,
  'commission_rate': null,
  'commission_type': 0,
  'reset_traffic_times': 0,
  'telegram_id': null,
  'uuid': 'uuid-1',
  'avatar_url': '',
};

Map<String, dynamic> _userCommonConfigJson() => {
  'is_telegram': 0,
  'telegram_discuss_link': null,
  'stripe_pk': null,
  'withdraw_methods': <String>[],
  'withdraw_close': 1,
  'currency': 'CNY',
  'currency_symbol': '¥',
  'commission_distribution_enable': 0,
  'commission_distribution_l1': null,
  'commission_distribution_l2': null,
  'commission_distribution_l3': null,
};

Map<String, dynamic> _commonConfigJson() => {
  'app_description': 'desc',
  'app_url': 'https://example.com',
  'email_whitelist_suffix': 0,
  'is_email_verify': 0,
  'is_invite_force': 0,
  'is_recaptcha': 0,
  'is_pow': 0,
  'pow_difficulty': 4,
  'logo': null,
  'tos_url': null,
  'device_limit_enable': 0,
  'device_heartbeat_interval': 900,
};

Map<String, dynamic> _subscribeJson({
  int? expiredAt,
  int transferEnable = 10737418240,
  int u = 1024,
  int d = 2048,
  String subscribeUrl = 'https://panel.example.com/api/v1/client/subscribe?token=sub-1',
}) => {
  'plan_id': 1,
  'token': 'sub-1',
  'expired_at': expiredAt,
  'u': u,
  'd': d,
  'transfer_enable': transferEnable,
  'email': 'test@example.com',
  'uuid': 'uuid-1',
  'plan': {
    'id': 1,
    'group_id': 1,
    'transfer_enable': transferEnable,
    'name': 'Pro Plan',
    'speed_limit': null,
    'show': 1,
    'sort': 1,
    'renew': 1,
    'content': 'pro',
    'reset_traffic_method': 0,
    'created_at': 1700000000,
    'updated_at': 1700000000,
  },
  'subscribe_url': subscribeUrl,
  'reset_day': 10,
};

class _TestHarness {
  final _InMemoryPreferences preferences = _InMemoryPreferences();
  late final HttpClient http;
  late final ConfigurationController configuration;
  late final AccountController account;
  late final SessionController session;

  _TestHarness(
    Future<ResponseBody> Function(RequestOptions) handler, {
    Future<void> Function(Map<String, dynamic> baseConfig)?
    reloadConnectionConfig,
  }) {
    final dio = Dio(BaseOptions(baseUrl: 'https://panel.example.com/api/v1'));
    dio.httpClientAdapter = _MockHttpAdapter(handler);
    http = HttpClient(dio: dio);
    configuration = ConfigurationController(
      http,
      CommonService(dio),
      () async => const AppDeviceInfo(version: '2.0.0', os: 'macos'),
    );
    account = AccountController(UserService(dio));
    session = SessionController(
      preferences: preferences,
      http: http,
      auth: AuthService(dio),
      pow: PoWService(dio),
      configuration: configuration,
      account: account,
      stopConnection: () async {},
      reloadConnectionConfig: reloadConnectionConfig,
      clearFeatureState: () {},
    );
  }
}

class _FakeI18nManager extends ChangeNotifier implements I18nManager {
  @override
  String get currentLanguageCode => 'zh';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHttpClient extends HttpClient {
  _TestHttpClient({required super.dio});

  @override
  Future<void> init() async {}
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('SessionController offline retry subscription cache refresh', () {
    test('updates OfflineSubscriptionCache on restore after enterOfflineMode -> exitOfflineMode', () async {
      final oldRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'old-node'},
        ],
      });
      final newRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'new-node'},
        ],
      });

      var subConfigRequests = 0;
      final harness = _TestHarness((options) async {
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
        }
        if (options.path.contains('/client/subscribe')) {
          subConfigRequests++;
          return _plainResponse(newRaw);
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      expect(harness.session.state.isOfflineMode, isTrue);

      harness.session.exitOfflineMode();
      expect(harness.session.state.isOfflineMode, isFalse);

      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(harness.session.state.isOfflineMode, isFalse);
      expect(subConfigRequests, 1);
      expect(
        OfflineSubscriptionCache(harness.preferences).read('auth-token-1'),
        newRaw,
      );
    });

    test('still updates OfflineSubscriptionCache if first retry restore fails and subsequent restore succeeds', () async {
      final oldRaw = _encryptSubConfig({'version': 1});
      final newRaw = _encryptSubConfig({'version': 2});

      var failAccount = true;
      final harness = _TestHarness((options) async {
        if (failAccount) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
        }
        if (options.path.contains('/client/subscribe')) {
          return _plainResponse(newRaw);
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      await expectLater(harness.session.restore(), throwsException);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), oldRaw);

      failAccount = false;
      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), newRaw);
    });

    test('does not fetch subscription config on normal cold restore without offline mode', () async {
      final existingRaw = _encryptSubConfig({'version': 1});
      var subConfigRequests = 0;

      final harness = _TestHarness((options) async {
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
        }
        if (options.path.contains('/client/subscribe')) {
          subConfigRequests++;
          return _plainResponse(_encryptSubConfig({'version': 2}));
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(existingRaw, 'auth-token-1');

      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(subConfigRequests, 0);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), existingRaw);
    });

    test('preserves existing cache and completes restore when subscription config fetch fails', () async {
      final oldRaw = _encryptSubConfig({'version': 1});

      final harness = _TestHarness((options) async {
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
        }
        if (options.path.contains('/client/subscribe')) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          );
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(harness.session.state.isOfflineMode, isFalse);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), oldRaw);
    });

    test('skips cache write when logout occurs while subscription config fetch is in-flight', () async {
      final oldRaw = _encryptSubConfig({'version': 1});
      final newRaw = _encryptSubConfig({'version': 2});
      final subFetchStarted = Completer<void>();
      final subFetchFinish = Completer<void>();

      final harness = _TestHarness((options) async {
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
        }
        if (options.path.contains('/client/subscribe')) {
          subFetchStarted.complete();
          await subFetchFinish.future;
          return _plainResponse(newRaw);
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      final restoreFuture = harness.session.restore();
      await subFetchStarted.future;

      await harness.session.logout();
      subFetchFinish.complete();
      await restoreFuture;

      expect(harness.session.state.isLogin, isFalse);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), isNull);
    });

    test('skips subscription config fetch when subscription is expired or traffic is exhausted', () async {
      final oldRaw = _encryptSubConfig({'version': 1});
      var subConfigRequests = 0;

      final harness = _TestHarness((options) async {
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({
            'status': 'success',
            'message': '',
            'data': _subscribeJson(u: 10737418240, d: 0),
          });
        }
        if (options.path.contains('/client/subscribe')) {
          subConfigRequests++;
          return _plainResponse(_encryptSubConfig({'version': 2}));
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(subConfigRequests, 0);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), oldRaw);
    });

    test('calls reloadConnectionConfig with refreshed config when subscription changed', () async {
      final oldRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'old-node'},
        ],
      });
      final newRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'new-node'},
        ],
      });

      Map<String, dynamic>? reloadedConfig;
      final harness = _TestHarness(
        (options) async {
          if (options.path == '/user/info') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
          }
          if (options.path == '/user/comm/config') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
          }
          if (options.path == '/user/getSubscribe') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
          }
          if (options.path.contains('/client/subscribe')) {
            return _plainResponse(newRaw);
          }
          throw StateError('Unexpected path: ${options.path}');
        },
        reloadConnectionConfig: (config) async {
          reloadedConfig = config;
        },
      );

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      await harness.session.restore();

      expect(reloadedConfig, isNotNull);
      expect(reloadedConfig!['outbounds'], [
        {'tag': 'new-node'},
      ]);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), newRaw);
    });

    test('skips reloadConnectionConfig when refreshed subscription matches existing cache', () async {
      final sameRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'same-node'},
        ],
      });

      var reloadCalls = 0;
      final harness = _TestHarness(
        (options) async {
          if (options.path == '/user/info') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
          }
          if (options.path == '/user/comm/config') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
          }
          if (options.path == '/user/getSubscribe') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
          }
          if (options.path.contains('/client/subscribe')) {
            return _plainResponse(sameRaw);
          }
          throw StateError('Unexpected path: ${options.path}');
        },
        reloadConnectionConfig: (_) async {
          reloadCalls++;
        },
      );

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(sameRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(reloadCalls, 0);
    });

    test('completes restore and preserves updated cache even when reloadConnectionConfig throws', () async {
      final oldRaw = _encryptSubConfig({'version': 1});
      final newRaw = _encryptSubConfig({'version': 2});

      final harness = _TestHarness(
        (options) async {
          if (options.path == '/user/info') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
          }
          if (options.path == '/user/comm/config') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
          }
          if (options.path == '/user/getSubscribe') {
            return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
          }
          if (options.path.contains('/client/subscribe')) {
            return _plainResponse(newRaw);
          }
          throw StateError('Unexpected path: ${options.path}');
        },
        reloadConnectionConfig: (_) async => throw StateError('reload failed'),
      );

      await harness.preferences.write('token', 'auth-token-1');
      await OfflineSubscriptionCache(harness.preferences).save(oldRaw, 'auth-token-1');

      harness.session.enterOfflineMode();
      harness.session.exitOfflineMode();

      await harness.session.restore();

      expect(harness.session.state.isLogin, isTrue);
      expect(harness.session.state.isOfflineMode, isFalse);
      expect(OfflineSubscriptionCache(harness.preferences).read('auth-token-1'), newRaw);
    });
  });

  group('Offline banner retry end-to-end flow', () {
    Future<void> verifyBannerRetryFlow(
      WidgetTester tester, {
      required Widget banner,
      required Widget splash,
    }) async {
      final oldRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'cached-old'},
        ],
      });
      final newRaw = _encryptSubConfig({
        'outbounds': [
          {'tag': 'fresh-new'},
        ],
      });

      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        if (options.path == '/guest/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _commonConfigJson()});
        }
        if (options.path == '/user/info') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userInfoJson()});
        }
        if (options.path == '/user/comm/config') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _userCommonConfigJson()});
        }
        if (options.path == '/user/getSubscribe') {
          return _jsonResponse({'status': 'success', 'message': '', 'data': _subscribeJson()});
        }
        if (options.path.contains('/client/subscribe')) {
          return _plainResponse(newRaw);
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      final prefs = _InMemoryPreferences();
      await prefs.write('token', 'auth-token-1');
      await prefs.write('isFirstLaunch', false);
      await OfflineSubscriptionCache(prefs).save(oldRaw, 'auth-token-1');

      final httpClient = _TestHttpClient(dio: dio);
      final userService = UserService(dio);
      final configCtrl = ConfigurationController(
        httpClient,
        CommonService(dio),
        () async => const AppDeviceInfo(version: '2.0.0', os: 'macos'),
      );
      final accountCtrl = AccountController(userService);
      final sessionCtrl = SessionController(
        preferences: prefs,
        http: httpClient,
        auth: AuthService(dio),
        pow: PoWService(dio),
        configuration: configCtrl,
        account: accountCtrl,
        stopConnection: () async {},
        clearFeatureState: () {},
      );
      final bootstrapCtrl = BootstrapController(
        configCtrl,
        sessionCtrl,
        prefs,
        (_) async => {
          'url': 'https://panel.example.com/api/v1',
          'chatUrl': '',
          'owUrl': 'https://example.com',
        },
      );

      sessionCtrl.enterOfflineMode();
      expect(sessionCtrl.state.isOfflineMode, isTrue);

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => splash,
          ),
          GoRoute(
            path: '/home',
            builder: (context, state) => Scaffold(body: Center(child: banner)),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(prefs),
            httpClientProvider.overrideWithValue(httpClient),
            userServiceProvider.overrideWithValue(userService),
            configurationControllerProvider.overrideWith((ref) => configCtrl),
            accountControllerProvider.overrideWith((ref) => accountCtrl),
            sessionControllerProvider.overrideWith((ref) => sessionCtrl),
            bootstrapControllerProvider.overrideWith((ref) => bootstrapCtrl),
            i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.home.offlineRetry));
      await tester.pumpAndSettle();

      expect(sessionCtrl.state.isOfflineMode, isFalse);
      expect(sessionCtrl.state.isLogin, isTrue);
      expect(OfflineSubscriptionCache(prefs).read('auth-token-1'), newRaw);
    }

    testWidgets('NanoOfflineBanner retry updates subscription cache on online success', (tester) async {
      await verifyBannerRetryFlow(
        tester,
        banner: const NanoOfflineBanner(),
        splash: const NanoSplashPage(),
      );
    });

    testWidgets('OfflineBanner retry updates subscription cache on online success', (tester) async {
      await verifyBannerRetryFlow(
        tester,
        banner: const OfflineBanner(),
        splash: const SplashPage(),
      );
    });
  });
}
