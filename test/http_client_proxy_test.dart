import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';

import 'support/fakes.dart';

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
      final prefs = InMemoryPreferences();
      await prefs.write('token', 'tok-1');
      await prefs.write('proxyMode', proxyMode);
      await prefs.write('listenPort', listenPort);
      await OfflineSubscriptionCache(
        prefs,
      ).save(_encryptValidOfflineConfig(), 'tok-1');

      final service = FakeSingboxService(startGate: startGate);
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
        proxyMode: 'mixed',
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

    test('returns null in macOS/Windows tun mode and mobile platforms', () async {
      final macTun = await createConnectedController(
        os: 'macos',
        proxyMode: 'tun',
        listenPort: 17890,
      );
      addTearDown(macTun.dispose);
      await macTun.connect();
      expect(macTun.status, const SingboxStatus.started());
      expect(macTun.activeMixedProxyPort, isNull);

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

      final prefs = InMemoryPreferences();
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
          singboxServiceProvider.overrideWithValue(FakeSingboxService()),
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
  });
}
