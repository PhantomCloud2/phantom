import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';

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

class _FakeSingboxService implements SingboxService {
  final StreamController<SingboxStatus> statusController =
      StreamController<SingboxStatus>.broadcast();
  final Completer<void>? startGate;
  int startCalls = 0;
  final List<String> restartedConfigs = [];

  _FakeSingboxService({this.startGate});

  @override
  Future<void> init() async {}

  @override
  Stream<SingboxStatus> watchStatus() => statusController.stream;

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() => const Stream.empty();

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() =>
      const Stream.empty();

  @override
  Stream<SingboxStats> watchStats() => const Stream.empty();

  @override
  Stream<List<String>> watchLogs(String path) => const Stream.empty();

  @override
  TaskEither<String, Unit> clearLogs() => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> resetTunnel() => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  ) => TaskEither(() async {
    restartedConfigs.add(config);
    return right(unit);
  });

  @override
  TaskEither<String, Unit> selectOutbound(
    String groupTag,
    String outboundTag,
  ) => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> setup(bool debug) => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) => TaskEither(() async {
    startCalls++;
    if (startGate != null) {
      await startGate!.future;
    }
    return right(unit);
  });

  @override
  TaskEither<String, Unit> stop() => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> urlTest(String groupTag) => TaskEither.of(unit);
}

String _encryptValidOfflineConfig() {
  final key = encrypt.Key.fromUtf8(AppCrypto.aesKey);
  final iv = encrypt.IV.fromUtf8(AppCrypto.aesIv);
  final encrypter = encrypt.Encrypter(
    encrypt.AES(key, mode: encrypt.AESMode.cbc),
  );
  final payload = {
    'experimental': {'clash_api': {}},
    'inbounds': <dynamic>[],
    'route': {'rules': <dynamic>[]},
    'dns': {'servers': <dynamic>[]},
    'outbounds': [
      {'tag': 'SG-Node'},
    ],
  };
  return encrypter.encrypt(jsonEncode(payload), iv: iv).base64;
}

void main() {
  group('HttpClient.formatMixedProxy', () {
    test('returns DIRECT when port is null or invalid', () {
      final remote = Uri.parse('https://panel.example.com/api/v1/user/info');
      expect(HttpClient.formatMixedProxy(remote, null), 'DIRECT');
      expect(HttpClient.formatMixedProxy(remote, 0), 'DIRECT');
      expect(HttpClient.formatMixedProxy(remote, 70000), 'DIRECT');
    });

    test('returns DIRECT for loopback hosts even when mixed port is active', () {
      expect(
        HttpClient.formatMixedProxy(Uri.parse('http://127.0.0.1:8080/a'), 7890),
        'DIRECT',
      );
      expect(
        HttpClient.formatMixedProxy(Uri.parse('http://localhost:8080/a'), 7890),
        'DIRECT',
      );
      expect(
        HttpClient.formatMixedProxy(Uri.parse('http://[::1]:8080/a'), 7890),
        'DIRECT',
      );
    });

    test('returns PROXY with DIRECT fallback for remote URLs', () {
      expect(
        HttpClient.formatMixedProxy(
          Uri.parse('https://panel.example.com/api/v1/user/info'),
          17890,
        ),
        'PROXY 127.0.0.1:17890; DIRECT',
      );
    });
  });

  group('ConnectionController.activeMixedProxyPort & HttpClient integration', () {
    Future<ConnectionController> createConnectedController({
      required String os,
      required String proxyMode,
      required int listenPort,
      Completer<void>? startGate,
    }) async {
      final prefs = _InMemoryPreferences();
      await prefs.write('token', 'tok-1');
      await prefs.write('proxyMode', proxyMode);
      await prefs.write('listenPort', listenPort);
      await OfflineSubscriptionCache(
        prefs,
      ).save(_encryptValidOfflineConfig(), 'tok-1');

      final service = _FakeSingboxService(startGate: startGate);
      final controller = ConnectionController(
        service: service,
        subscriptions: UserService(Dio()),
        preferences: prefs,
        os: os,
        portInUse: (_) async => false,
        access: () => const ConnectionAccess(
          loggedIn: false,
          offline: true,
          validSubscription: false,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
      );
      return controller;
    }

    test('exposes listenPort only while started in desktop mixed mode', () async {
      final gate = Completer<void>();
      final controller = await createConnectedController(
        os: 'macos',
        proxyMode: 'tun', // macOS 强制走 mixed
        listenPort: 17890,
        startGate: gate,
      );
      addTearDown(controller.dispose);

      expect(controller.activeMixedProxyPort, isNull);

      final connectFuture = controller.connect();
      await pumpEventQueue();
      // 启动中尚未监听端口，不应走代理
      expect(controller.activeMixedProxyPort, isNull);

      gate.complete();
      await connectFuture;
      expect(controller.status, const SingboxStatus.started());
      expect(controller.activeMixedProxyPort, 17890);

      await controller.stop();
      expect(controller.status, const SingboxStatus.stopped());
      expect(controller.activeMixedProxyPort, isNull);
    });

    test('returns null in Windows tun mode and mobile platforms', () async {
      final winTun = await createConnectedController(
        os: 'windows',
        proxyMode: 'tun',
        listenPort: 17890,
      );
      addTearDown(winTun.dispose);
      await winTun.connect();
      expect(winTun.status, const SingboxStatus.started());
      expect(winTun.activeMixedProxyPort, isNull);

      final winMixed = await createConnectedController(
        os: 'windows',
        proxyMode: 'mixed',
        listenPort: 17891,
      );
      addTearDown(winMixed.dispose);
      await winMixed.connect();
      expect(winMixed.activeMixedProxyPort, 17891);

      final android = await createConnectedController(
        os: 'android',
        proxyMode: 'mixed',
        listenPort: 17892,
      );
      addTearDown(android.dispose);
      await android.connect();
      expect(android.activeMixedProxyPort, isNull);
    });

    test('httpClientProvider routes requests via active mixed proxy port without circular dependency', () async {
      final proxyServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(proxyServer.close);

      var proxiedUri = '';
      proxyServer.listen((request) async {
        proxiedUri = request.requestedUri.toString();
        request.response.statusCode = HttpStatus.ok;
        request.response.write('via-proxy');
        await request.response.close();
      });

      final prefs = _InMemoryPreferences();
      await prefs.write('token', 'tok-1');
      await prefs.write('proxyMode', 'mixed');
      await prefs.write('listenPort', proxyServer.port);
      await OfflineSubscriptionCache(
        prefs,
      ).save(_encryptValidOfflineConfig(), 'tok-1');

      final container = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          operatingSystemProvider.overrideWithValue('macos'),
          portProbeProvider.overrideWithValue((_) async => false),
          singboxServiceProvider.overrideWithValue(_FakeSingboxService()),
        ],
      );
      addTearDown(container.dispose);

      // 模拟离线模式进入后启动代理
      container.read(sessionControllerProvider).enterOfflineMode();
      final httpClient = container.read(httpClientProvider);
      await httpClient.init();

      final conn = container.read(singboxStateProvider);
      await conn.connect();
      expect(conn.activeMixedProxyPort, proxyServer.port);

      final resp = await httpClient.dio.get<String>(
        'http://remote.example.test/api/v1/ping',
      );
      expect(resp.data, 'via-proxy');
      expect(proxiedUri, startsWith('http://remote.example.test/api/v1/ping'));

      await conn.stop();
      expect(conn.activeMixedProxyPort, isNull);
    });

    test('reloadConfigIfRunning hot-reloads new baseConfig when running and is no-op when stopped', () async {
      final prefs = _InMemoryPreferences();
      await prefs.write('token', 'tok-1');
      await prefs.write('proxyMode', 'mixed');
      await prefs.write('listenPort', 17890);
      await OfflineSubscriptionCache(
        prefs,
      ).save(_encryptValidOfflineConfig(), 'tok-1');

      final service = _FakeSingboxService();
      final controller = ConnectionController(
        service: service,
        subscriptions: UserService(Dio()),
        preferences: prefs,
        os: 'macos',
        portInUse: (_) async => false,
        access: () => const ConnectionAccess(
          loggedIn: false,
          offline: true,
          validSubscription: false,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
      );
      addTearDown(controller.dispose);

      final updatedBaseConfig = {
        'experimental': {'clash_api': {}},
        'inbounds': <dynamic>[],
        'route': {'rules': <dynamic>[]},
        'dns': {'servers': <dynamic>[]},
        'outbounds': [
          {'tag': 'JP-Node'},
        ],
      };

      // 未连接时不触发热重载
      await controller.reloadConfigIfRunning(baseConfig: updatedBaseConfig);
      expect(service.restartedConfigs, isEmpty);

      // 离线连接后再热重载传入新订阅配置
      await controller.connect();
      expect(controller.status, const SingboxStatus.started());

      await controller.reloadConfigIfRunning(baseConfig: updatedBaseConfig);
      expect(service.restartedConfigs, hasLength(1));
      final firstRestart = jsonDecode(service.restartedConfigs.first) as Map<String, dynamic>;
      expect(firstRestart['outbounds'], [
        {'tag': 'JP-Node'},
      ]);

      // 后续修改路由模式再次热重载时，应继续沿用新的 _activeBaseConfig（JP-Node）
      await prefs.write('isGlobalMode', true);
      await controller.reloadConfigIfRunning();
      expect(service.restartedConfigs, hasLength(2));
      final secondRestart = jsonDecode(service.restartedConfigs[1]) as Map<String, dynamic>;
      expect(secondRestart['outbounds'], [
        {'tag': 'JP-Node'},
      ]);
      expect(secondRestart['experimental']['clash_api']['default_mode'], '全局代理');
    });
  });
}
