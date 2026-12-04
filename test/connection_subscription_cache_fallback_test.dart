import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/services/apis/device.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

String _encryptConfig(Map<String, dynamic> payload) {
  final key = encrypt.Key.fromUtf8(AppCrypto.aesKey);
  final iv = encrypt.IV.fromUtf8(AppCrypto.aesIv);
  final encrypter = encrypt.Encrypter(
    encrypt.AES(key, mode: encrypt.AESMode.cbc),
  );
  return encrypter.encrypt(jsonEncode(payload), iv: iv).base64;
}

Map<String, dynamic> _sampleBaseConfig({required String nodeTag}) => {
  'experimental': {
    'clash_api': {'default_mode': '规则模式'},
  },
  'inbounds': <dynamic>[],
  'route': {'rules': <dynamic>[]},
  'dns': {'servers': <dynamic>[]},
  'outbounds': [
    {'tag': nodeTag},
  ],
};

class _ConfigurableUserService extends UserService {
  int fetchCalls = 0;
  Future<({String raw, Map<String, dynamic> config})> Function(String subUrl)
  handler;

  _ConfigurableUserService(this.handler) : super(Dio());

  @override
  Future<({String raw, Map<String, dynamic> config})> getSubConfigWithRaw(
    String subUrl,
  ) {
    fetchCalls++;
    return handler(subUrl);
  }
}

class _FakeDeviceService extends DeviceService {
  int connectCalls = 0;
  int disconnectCalls = 0;
  Future<void> Function(String machineId)? onConnect;

  _FakeDeviceService({this.onConnect}) : super(Dio());

  @override
  Future<void> connect(String machineId, {int maxRetries = 1}) async {
    connectCalls++;
    if (onConnect != null) {
      await onConnect!(machineId);
    }
  }

  @override
  Future<void> disconnect(String machineId, {String? token}) async {
    disconnectCalls++;
  }
}

CommonConfig _deviceLimitCommonConfig() => CommonConfig(
  appDescription: 'desc',
  appUrl: 'https://example.com',
  emailWhitelistSuffix: 0,
  isEmailVerify: 0,
  isInviteForce: 0,
  isRecaptcha: 0,
  logo: null,
  tosUrl: null,
  deviceLimitEnable: 1,
  deviceHeartbeatInterval: 900,
);

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group('ConnectionController cached subscription fallback', () {
    late FakeSingboxService service;
    late InMemoryPreferences preferences;
    late _FakeDeviceService deviceService;

    ConnectionController buildController({
      required _ConfigurableUserService userService,
      String os = 'android',
      String subscriptionUrl = 'https://example.com/sub',
      CommonConfig? Function()? getCommonConfig,
      DeviceService? deviceApi,
    }) {
      return ConnectionController(
        service: service,
        subscriptions: userService,
        preferences: preferences,
        os: os,
        portInUse: (_) async => false,
        deviceService: deviceApi,
        getCommonConfig: getCommonConfig,
        getBackendUrl: () => 'https://example.com/api/v1',
        access: () => ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: subscriptionUrl,
        ),
      );
    }

    setUp(() {
      service = FakeSingboxService(emitStatusOnStartStop: true);
      preferences = InMemoryPreferences();
      deviceService = _FakeDeviceService();
    });

    tearDown(() async {
      await service.dispose();
    });

    test(
      'falls back to cached subscription on network, timeout, and invalidConfig failures and preserves cache and hot reload',
      () async {
        final cachedConfig = _sampleBaseConfig(nodeTag: 'cached-node');
        final cachedRaw = _encryptConfig(cachedConfig);

        for (final kind in [
          FailureKind.network,
          FailureKind.timeout,
          FailureKind.invalidConfig,
        ]) {
          final testService = FakeSingboxService(emitStatusOnStartStop: true);
          final testPrefs = InMemoryPreferences();
          await testPrefs.write('token', 'tok-1');
          await OfflineSubscriptionCache(testPrefs).save(cachedRaw, 'tok-1');

          final userService = _ConfigurableUserService((_) async {
            throw OperationException(kind);
          });
          final controller = ConnectionController(
            service: testService,
            subscriptions: userService,
            preferences: testPrefs,
            os: 'android',
            portInUse: (_) async => false,
            access: () => const ConnectionAccess(
              loggedIn: true,
              offline: false,
              validSubscription: true,
              trafficExhausted: false,
              subscriptionUrl: 'https://example.com/sub',
            ),
          );

          await controller.connect();
          await Future<void>.delayed(Duration.zero);

          expect(controller.status, const SingboxStarted(), reason: 'Failed for $kind');
          expect(controller.state.failure, isNull);
          expect(testService.startCalls, 1);
          expect(userService.fetchCalls, 1);
          final started =
              jsonDecode(testService.lastStartConfig!) as Map<String, dynamic>;
          expect(started['outbounds'], [
            {'tag': 'cached-node'},
          ]);
          expect(OfflineSubscriptionCache(testPrefs).read('tok-1'), cachedRaw);

          // _activeBaseConfig should also be populated so hot-reload works without refetch.
          await testPrefs.write('isGlobalMode', true);
          await controller.reloadConfigIfRunning();
          expect(testService.restartCalls, 1);
          expect(userService.fetchCalls, 1);
          expect(
            jsonDecode(
              testService.lastRestartConfig!,
            )['experimental']['clash_api']['default_mode'],
            '全局代理',
          );

          controller.dispose();
          await testService.dispose();
        }
      },
    );

    test(
      'falls back to cached subscription when remote config fails patchConnectionConfig and does not overwrite cache',
      () async {
        await preferences.write('token', 'tok-1');
        await preferences.write('proxyMode', 'mixed');
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        await OfflineSubscriptionCache(preferences).save(cachedRaw, 'tok-1');

        // Missing 'route.rules' fails patchConnectionConfig in desktop mixed mode.
        final brokenRemote = <String, dynamic>{
          'experimental': {
            'clash_api': {'default_mode': '规则模式'},
          },
          'inbounds': <dynamic>[],
          'dns': {'servers': <dynamic>[]},
          'outbounds': [
            {'tag': 'broken-remote-node'},
          ],
        };
        final userService = _ConfigurableUserService(
          (_) async => (raw: 'broken-remote-raw', config: brokenRemote),
        );
        final controller = buildController(userService: userService, os: 'macos');
        addTearDown(controller.dispose);

        await controller.connect();
        await Future<void>.delayed(Duration.zero);

        expect(controller.status, const SingboxStarted());
        expect(service.startCalls, 1);
        final started =
            jsonDecode(service.lastStartConfig!) as Map<String, dynamic>;
        expect(started['outbounds'], [
          {'tag': 'cached-node'},
        ]);
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), cachedRaw);
      },
    );

    test(
      'falls back to cached subscription when subscriptionUrl is empty',
      () async {
        await preferences.write('token', 'tok-1');
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        await OfflineSubscriptionCache(preferences).save(cachedRaw, 'tok-1');

        final userService = _ConfigurableUserService(
          (_) async => throw StateError('should not fetch when url empty'),
        );
        final controller = buildController(
          userService: userService,
          subscriptionUrl: '   ',
        );
        addTearDown(controller.dispose);

        await controller.connect();
        await Future<void>.delayed(Duration.zero);

        expect(controller.status, const SingboxStarted());
        expect(userService.fetchCalls, 0);
        expect(service.startCalls, 1);
        final started =
            jsonDecode(service.lastStartConfig!) as Map<String, dynamic>;
        expect(started['outbounds'], [
          {'tag': 'cached-node'},
        ]);
      },
    );

    test(
      'rethrows original error and releases device lease when no cache exists or cache belongs to another token',
      () async {
        await preferences.write('token', 'tok-current');
        await OfflineSubscriptionCache(preferences).save(
          _encryptConfig(_sampleBaseConfig(nodeTag: 'other-user-node')),
          'tok-other',
        );

        final userService = _ConfigurableUserService((_) async {
          throw const OperationException(FailureKind.timeout);
        });
        final controller = buildController(
          userService: userService,
          deviceApi: deviceService,
          getCommonConfig: _deviceLimitCommonConfig,
        );
        addTearDown(controller.dispose);

        await controller.connect();

        expect(controller.status, const SingboxStopped());
        expect(service.startCalls, 0);
        expect(controller.state.failure, isA<OperationException>());
        expect(controller.state.failure!.kind, FailureKind.timeout);
        expect(deviceService.connectCalls, 1);
        expect(deviceService.disconnectCalls, 1);
      },
    );

    test(
      'clears corrupted cache and rethrows original fetch error instead of offlineConfigBroken',
      () async {
        await preferences.write('token', 'tok-1');
        await preferences.write(
          'offline_encrypted_sub',
          jsonEncode({'token': 'tok-1', 'raw': 'not-valid-base64-cipher'}),
        );

        final userService = _ConfigurableUserService((_) async {
          throw const OperationException(FailureKind.network);
        });
        final controller = buildController(userService: userService);
        addTearDown(controller.dispose);

        await controller.connect();

        expect(controller.status, const SingboxStopped());
        expect(service.startCalls, 0);
        expect(controller.state.failure!.kind, FailureKind.network);
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), isNull);

        // Also verify unpatchable cached config is cleared and original error rethrown.
        await preferences.write('proxyMode', 'mixed');
        await OfflineSubscriptionCache(preferences).save(
          _encryptConfig({
            'experimental': {'clash_api': {}},
            // missing route.rules -> fails patchConnectionConfig on macos mixed
          }),
          'tok-1',
        );

        final desktopCtrl = buildController(userService: userService, os: 'macos');
        addTearDown(desktopCtrl.dispose);

        await desktopCtrl.connect();

        expect(desktopCtrl.status, const SingboxStopped());
        expect(service.startCalls, 0);
        expect(desktopCtrl.state.failure!.kind, FailureKind.network);
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), isNull);
      },
    );

    test(
      'does not fall back on AuthExpiredException or cancelled OperationException',
      () async {
        for (final error in <Object>[
          const AuthExpiredException('expired', code: 401),
          const OperationException(FailureKind.cancelled),
        ]) {
          final testService = FakeSingboxService(emitStatusOnStartStop: true);
          final testPrefs = InMemoryPreferences();
          final testDevice = _FakeDeviceService();
          await testPrefs.write('token', 'tok-1');
          final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
          await OfflineSubscriptionCache(testPrefs).save(cachedRaw, 'tok-1');

          final userService = _ConfigurableUserService((_) async {
            throw error;
          });
          final controller = ConnectionController(
            service: testService,
            subscriptions: userService,
            preferences: testPrefs,
            os: 'android',
            portInUse: (_) async => false,
            deviceService: testDevice,
            getCommonConfig: _deviceLimitCommonConfig,
            access: () => const ConnectionAccess(
              loggedIn: true,
              offline: false,
              validSubscription: true,
              trafficExhausted: false,
              subscriptionUrl: 'https://example.com/sub',
            ),
          );

          await controller.connect();

          expect(controller.status, const SingboxStopped());
          expect(testService.startCalls, 0);
          expect(testDevice.connectCalls, 1);
          expect(testDevice.disconnectCalls, 1);
          expect(OfflineSubscriptionCache(testPrefs).read('tok-1'), cachedRaw);
          if (error is AuthExpiredException) {
            expect(controller.state.failure!.originalError, error);
          } else {
            expect(controller.state.failure!.kind, FailureKind.cancelled);
          }

          controller.dispose();
          await testService.dispose();
        }
      },
    );

    test(
      'does not fall back or start sing-box if stop() is called while fetch is in-flight and later fails',
      () async {
        await preferences.write('token', 'tok-1');
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        await OfflineSubscriptionCache(preferences).save(cachedRaw, 'tok-1');

        final fetchStarted = Completer<void>();
        final fetchReject = Completer<({String raw, Map<String, dynamic> config})>();
        final userService = _ConfigurableUserService((_) {
          fetchStarted.complete();
          return fetchReject.future;
        });

        final controller = buildController(userService: userService);
        addTearDown(controller.dispose);

        final connectFuture = controller.connect();
        await fetchStarted.future;

        final stopFuture = controller.stop();
        fetchReject.completeError(const OperationException(FailureKind.network));

        await Future.wait([connectFuture, stopFuture]);

        expect(service.startCalls, 0);
        expect(controller.status, const SingboxStopped());
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), cachedRaw);
      },
    );

    test(
      'keeps device lease active on fallback connect, releases on stop, and refreshes cache on later online connect',
      () async {
        await preferences.write('token', 'tok-1');
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        final freshConfig = _sampleBaseConfig(nodeTag: 'fresh-node');
        final freshRaw = _encryptConfig(freshConfig);
        await OfflineSubscriptionCache(preferences).save(cachedRaw, 'tok-1');

        var failFetch = true;
        final userService = _ConfigurableUserService((_) async {
          if (failFetch) {
            throw const OperationException(FailureKind.network);
          }
          return (raw: freshRaw, config: freshConfig);
        });

        final controller = buildController(
          userService: userService,
          deviceApi: deviceService,
          getCommonConfig: _deviceLimitCommonConfig,
        );
        addTearDown(controller.dispose);

        await controller.connect();
        await Future<void>.delayed(Duration.zero);

        expect(controller.status, const SingboxStarted());
        expect(deviceService.connectCalls, 1);
        expect(deviceService.disconnectCalls, 0);
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), cachedRaw);

        await controller.stop();
        expect(controller.status, const SingboxStopped());
        expect(deviceService.disconnectCalls, 1);

        failFetch = false;
        await controller.connect();
        await Future<void>.delayed(Duration.zero);

        expect(controller.status, const SingboxStarted());
        expect(deviceService.connectCalls, 2);
        final started =
            jsonDecode(service.lastStartConfig!) as Map<String, dynamic>;
        expect(started['outbounds'], [
          {'tag': 'fresh-node'},
        ]);
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), freshRaw);
      },
    );

    test(
      'falls back to cached subscription when deviceLimitEnable is 1 and deviceService.connect fails with network, timeout, or 502',
      () async {
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        final reqOpts = RequestOptions(path: '/user/device/connect');
        final errors = <Object>[
          const OperationException(FailureKind.network),
          const OperationException(FailureKind.timeout),
          OperationException(
            FailureKind.request,
            originalError: DioException(
              requestOptions: reqOpts,
              response: Response(requestOptions: reqOpts, statusCode: 502),
              type: DioExceptionType.badResponse,
            ),
          ),
        ];

        for (final error in errors) {
          final testService = FakeSingboxService(emitStatusOnStartStop: true);
          final testPrefs = InMemoryPreferences();
          await testPrefs.write('token', 'tok-1');
          await OfflineSubscriptionCache(testPrefs).save(cachedRaw, 'tok-1');

          final testDevice = _FakeDeviceService(
            onConnect: (_) async => throw error,
          );
          final userService = _ConfigurableUserService(
            (_) async => throw StateError('should not fetch when device connect already fell back'),
          );
          final controller = ConnectionController(
            service: testService,
            subscriptions: userService,
            preferences: testPrefs,
            os: 'android',
            portInUse: (_) async => false,
            deviceService: testDevice,
            getCommonConfig: _deviceLimitCommonConfig,
            getBackendUrl: () => 'https://example.com/api/v1',
            access: () => const ConnectionAccess(
              loggedIn: true,
              offline: false,
              validSubscription: true,
              trafficExhausted: false,
              subscriptionUrl: 'https://example.com/sub',
            ),
          );

          await controller.connect();
          await Future<void>.delayed(Duration.zero);

          expect(controller.status, const SingboxStarted());
          expect(controller.state.failure, isNull);
          expect(testDevice.connectCalls, 1);
          expect(userService.fetchCalls, 0);
          expect(testService.startCalls, 1);
          final started =
              jsonDecode(testService.lastStartConfig!) as Map<String, dynamic>;
          expect(started['outbounds'], [
            {'tag': 'cached-node'},
          ]);
          expect(OfflineSubscriptionCache(testPrefs).read('tok-1'), cachedRaw);

          await testPrefs.write('isGlobalMode', true);
          await controller.reloadConfigIfRunning();
          expect(testService.restartCalls, 1);
          expect(
            jsonDecode(
              testService.lastRestartConfig!,
            )['experimental']['clash_api']['default_mode'],
            '全局代理',
          );

          await controller.stop();
          expect(controller.status, const SingboxStopped());
          expect(testDevice.disconnectCalls, 0);

          controller.dispose();
          await testService.dispose();
        }
      },
    );

    test(
      'does not fall back when deviceLimitEnable is 1 and deviceService.connect fails with 400 device limit or 401 auth expired',
      () async {
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        final reqOpts = RequestOptions(path: '/user/device/connect');
        final errors = <Object>[
          OperationException(
            FailureKind.request,
            message: '设备数量已达上限',
            originalError: DioException(
              requestOptions: reqOpts,
              response: Response(
                requestOptions: reqOpts,
                statusCode: 400,
                data: {'message': '设备数量已达上限'},
              ),
              type: DioExceptionType.badResponse,
            ),
          ),
          const AuthExpiredException('登录已过期', code: 401),
        ];

        for (final error in errors) {
          final testService = FakeSingboxService(emitStatusOnStartStop: true);
          final testPrefs = InMemoryPreferences();
          await testPrefs.write('token', 'tok-1');
          await OfflineSubscriptionCache(testPrefs).save(cachedRaw, 'tok-1');

          final testDevice = _FakeDeviceService(
            onConnect: (_) async => throw error,
          );
          final userService = _ConfigurableUserService(
            (_) async => throw StateError('should not fetch'),
          );
          final controller = ConnectionController(
            service: testService,
            subscriptions: userService,
            preferences: testPrefs,
            os: 'android',
            portInUse: (_) async => false,
            deviceService: testDevice,
            getCommonConfig: _deviceLimitCommonConfig,
            access: () => const ConnectionAccess(
              loggedIn: true,
              offline: false,
              validSubscription: true,
              trafficExhausted: false,
              subscriptionUrl: 'https://example.com/sub',
            ),
          );

          await controller.connect();

          expect(controller.status, const SingboxStopped());
          expect(controller.state.failure, isNotNull);
          expect(testService.startCalls, 0);
          expect(userService.fetchCalls, 0);
          expect(testDevice.connectCalls, 1);
          expect(testDevice.disconnectCalls, 0);
          expect(OfflineSubscriptionCache(testPrefs).read('tok-1'), cachedRaw);

          controller.dispose();
          await testService.dispose();
        }
      },
    );

    test(
      'clears corrupted cache and rethrows original network error when deviceService.connect fails and cache is missing or corrupted',
      () async {
        // Case 1: no cache at all
        await preferences.write('token', 'tok-1');
        final noCacheDevice = _FakeDeviceService(
          onConnect: (_) async => throw const OperationException(FailureKind.network),
        );
        final userService = _ConfigurableUserService(
          (_) async => throw StateError('should not fetch'),
        );
        final noCacheCtrl = buildController(
          userService: userService,
          deviceApi: noCacheDevice,
          getCommonConfig: _deviceLimitCommonConfig,
        );
        addTearDown(noCacheCtrl.dispose);

        await noCacheCtrl.connect();

        expect(noCacheCtrl.status, const SingboxStopped());
        expect(noCacheCtrl.state.failure!.kind, FailureKind.network);
        expect(service.startCalls, 0);
        expect(userService.fetchCalls, 0);

        // Case 2: corrupted cache
        await preferences.write(
          'offline_encrypted_sub',
          jsonEncode({'token': 'tok-1', 'raw': 'corrupted-cipher'}),
        );
        final corruptedCtrl = buildController(
          userService: userService,
          deviceApi: noCacheDevice,
          getCommonConfig: _deviceLimitCommonConfig,
        );
        addTearDown(corruptedCtrl.dispose);

        await corruptedCtrl.connect();

        expect(corruptedCtrl.status, const SingboxStopped());
        expect(corruptedCtrl.state.failure!.kind, FailureKind.network);
        expect(service.startCalls, 0);
        expect(userService.fetchCalls, 0);
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), isNull);
      },
    );

    test(
      'does not fall back or start sing-box if stop() aborts an in-flight deviceService.connect that later fails',
      () async {
        await preferences.write('token', 'tok-1');
        final cachedRaw = _encryptConfig(_sampleBaseConfig(nodeTag: 'cached-node'));
        await OfflineSubscriptionCache(preferences).save(cachedRaw, 'tok-1');

        final connectStarted = Completer<void>();
        final connectReject = Completer<void>();
        final testDevice = _FakeDeviceService(
          onConnect: (_) {
            connectStarted.complete();
            return connectReject.future;
          },
        );
        final userService = _ConfigurableUserService(
          (_) async => throw StateError('should not fetch'),
        );
        final controller = buildController(
          userService: userService,
          deviceApi: testDevice,
          getCommonConfig: _deviceLimitCommonConfig,
        );
        addTearDown(controller.dispose);

        final connectFuture = controller.connect();
        await connectStarted.future;

        final stopFuture = controller.stop();
        connectReject.completeError(const OperationException(FailureKind.network));

        await Future.wait([connectFuture, stopFuture]);

        expect(service.startCalls, 0);
        expect(userService.fetchCalls, 0);
        expect(controller.status, const SingboxStopped());
        expect(OfflineSubscriptionCache(preferences).read('tok-1'), cachedRaw);
      },
    );
  });
}
