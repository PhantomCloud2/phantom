import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/view/nano/pages/home/index.dart';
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

Map<String, dynamic> _sampleBaseConfig() => {
  'experimental': {
    'clash_api': {'default_mode': '规则模式'},
  },
  'inbounds': <dynamic>[],
  'route': {'rules': <dynamic>[]},
  'dns': {'servers': <dynamic>[]},
  'outbounds': [
    {'tag': 'Node-1'},
  ],
};

class _FakeUserService extends UserService {
  _FakeUserService() : super(Dio());

  @override
  Future<({String raw, Map<String, dynamic> config})> getSubConfigWithRaw(
    String subUrl,
  ) async {
    final config = _sampleBaseConfig();
    return (raw: _encryptConfig(config), config: config);
  }
}

class _SpyConnectionController extends FakeConnectionController {
  int restoreCalls = 0;

  @override
  Future<void> restoreDesktopConnectionIfNeeded() async {
    restoreCalls++;
  }
}

class _ConfigurableStartSingboxService extends FakeSingboxService {
  final FutureOr<Either<String, Unit>> Function(int callIndex)? onStart;

  _ConfigurableStartSingboxService({this.onStart});

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) => TaskEither(() async {
    startCalls++;
    lastStartConfig = config;
    if (onStart != null) {
      return await onStart!(startCalls);
    }
    return right(unit);
  });
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Desktop auto-reconnect persistence & restore', () {
    ConnectionController createController({
      required FakeSingboxService service,
      required InMemoryPreferences preferences,
      String os = 'windows',
      bool loggedIn = true,
      bool offline = false,
      bool validSubscription = true,
      bool trafficExhausted = false,
      List<Duration> windowsTunRetryDelays =
          ConnectionController.defaultWindowsTunRetryDelays,
    }) {
      return ConnectionController(
        service: service,
        subscriptions: _FakeUserService(),
        preferences: preferences,
        os: os,
        portInUse: (_) async => false,
        windowsTunRetryDelays: windowsTunRetryDelays,
        access: () => ConnectionAccess(
          loggedIn: loggedIn,
          offline: offline,
          validSubscription: validSubscription,
          trafficExhausted: trafficExhausted,
          subscriptionUrl: 'https://example.com/sub',
        ),
      );
    }

    test('connect sets flag, manual stop clears it, tray exit preserves it', () async {
      final service = FakeSingboxService();
      final prefs = InMemoryPreferences();
      final controller = createController(service: service, preferences: prefs);
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.connect();
      expect(controller.status, const SingboxStatus.started());
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, false), isTrue);

      // Tray exit / restart preserves auto-connect flag
      await controller.stop(preserveAutoConnect: true);
      expect(controller.status, const SingboxStatus.stopped());
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, false), isTrue);

      // Next session: restoreDesktopConnectionIfNeeded reconnects once
      final nextService = FakeSingboxService();
      final nextController = createController(
        service: nextService,
        preferences: prefs,
      );
      addTearDown(() async {
        nextController.dispose();
        await nextService.dispose();
      });

      await nextController.restoreDesktopConnectionIfNeeded();
      expect(nextService.startCalls, 1);
      expect(nextController.status, const SingboxStatus.started());

      // Manual disconnect clears flag -> subsequent launch stays disconnected
      await nextController.stop();
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, true), isFalse);

      final thirdService = FakeSingboxService();
      final thirdController = createController(
        service: thirdService,
        preferences: prefs,
      );
      addTearDown(() async {
        thirdController.dispose();
        await thirdService.dispose();
      });

      await thirdController.restoreDesktopConnectionIfNeeded();
      expect(thirdService.startCalls, 0);
      expect(thirdController.status, const SingboxStatus.stopped());
    });

    test('late SingboxStarted event during stop does not re-enable auto-connect', () async {
      final service = FakeSingboxService();
      final prefs = InMemoryPreferences();
      final controller = createController(service: service, preferences: prefs);
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.connect();
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, false), isTrue);

      final stopping = controller.stop();
      service.statusController.add(const SingboxStarted());
      await stopping;

      expect(prefs.read(ConnectionController.desktopAutoConnectKey, true), isFalse);
    });

    test('explicit stop during in-flight preserveAutoConnect stop still clears flag', () async {
      final service = FakeSingboxService();
      final prefs = InMemoryPreferences();
      final controller = createController(service: service, preferences: prefs);
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.connect();
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, false), isTrue);

      final preserveStop = controller.stop(preserveAutoConnect: true);
      final explicitStop = controller.stop();
      await Future.wait([preserveStop, explicitStop]);

      expect(prefs.read(ConnectionController.desktopAutoConnectKey, true), isFalse);
    });

    test('restoreDesktopConnectionIfNeeded runs once per lifecycle and skips mobile', () async {
      final prefs = InMemoryPreferences();
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);

      // Mobile skips restore
      final mobileService = FakeSingboxService();
      final mobileCtrl = createController(
        service: mobileService,
        preferences: prefs,
        os: 'android',
      );
      await mobileCtrl.restoreDesktopConnectionIfNeeded();
      expect(mobileService.startCalls, 0);
      mobileCtrl.dispose();
      await mobileService.dispose();

      // Desktop runs once even if invoked multiple times
      final macService = FakeSingboxService();
      final macCtrl = createController(
        service: macService,
        preferences: prefs,
        os: 'macos',
      );
      await macCtrl.restoreDesktopConnectionIfNeeded();
      await macCtrl.stop();
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);
      await macCtrl.restoreDesktopConnectionIfNeeded();
      expect(macService.startCalls, 1);
      macCtrl.dispose();
      await macService.dispose();
    });

    test('clears stale flag when user is logged out or subscription is invalid', () async {
      final prefs = InMemoryPreferences();
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);

      final service = FakeSingboxService();
      final controller = createController(
        service: service,
        preferences: prefs,
        loggedIn: false,
        validSubscription: false,
      );
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.restoreDesktopConnectionIfNeeded();
      expect(service.startCalls, 0);
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, true), isFalse);
    });

    test('restores in offline mode when cached subscription exists', () async {
      final prefs = InMemoryPreferences();
      await prefs.write('token', 'tok-123');
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);
      await OfflineSubscriptionCache(
        prefs,
      ).save(_encryptConfig(_sampleBaseConfig()), 'tok-123');

      final service = FakeSingboxService();
      final controller = createController(
        service: service,
        preferences: prefs,
        loggedIn: false,
        offline: true,
      );
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.restoreDesktopConnectionIfNeeded();
      expect(service.startCalls, 1);
      expect(controller.status, const SingboxStatus.started());
    });

    test('Windows TUN auto-reconnect retries transient WinTUN error and succeeds', () async {
      const winTunError =
          'start or reload service: start inbound: start inbound/tun[tun-in]: '
          'configure tun interface: (create adapter: Cannot create a file '
          'when that file already exists. | open existing adapter: Element not found.)';

      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'tun');
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);

      final service = _ConfigurableStartSingboxService(
        onStart: (callIndex) {
          if (callIndex <= 2) return left(winTunError);
          return right(unit);
        },
      );
      final controller = createController(
        service: service,
        preferences: prefs,
        windowsTunRetryDelays: const [Duration.zero, Duration.zero],
      );
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.restoreDesktopConnectionIfNeeded();
      expect(service.startCalls, 3);
      expect(controller.status, const SingboxStatus.started());
      expect(controller.state.failure, isNull);
    });

    test('non-transient error or non-TUN mode does not retry', () async {
      const winTunError =
          'configure tun interface: (create adapter: Cannot create a file '
          'when that file already exists. | open existing adapter: Element not found.)';

      // Non-TUN mode ('mixed') does not retry even on matching text
      final mixedPrefs = InMemoryPreferences();
      await mixedPrefs.write('proxyMode', 'mixed');
      await mixedPrefs.write(ConnectionController.desktopAutoConnectKey, true);
      final mixedService = _ConfigurableStartSingboxService(
        onStart: (_) => left(winTunError),
      );
      final mixedController = createController(
        service: mixedService,
        preferences: mixedPrefs,
        windowsTunRetryDelays: const [Duration.zero, Duration.zero],
      );
      await mixedController.restoreDesktopConnectionIfNeeded();
      expect(mixedService.startCalls, 1);
      expect(mixedController.status, const SingboxStatus.stopped());
      expect(mixedController.state.failure, isNotNull);
      mixedController.dispose();
      await mixedService.dispose();

      // TUN mode with unrelated error does not retry
      final tunPrefs = InMemoryPreferences();
      await tunPrefs.write('proxyMode', 'tun');
      await tunPrefs.write(ConnectionController.desktopAutoConnectKey, true);
      final tunService = _ConfigurableStartSingboxService(
        onStart: (_) => left('listen tcp :65532: bind: permission denied'),
      );
      final tunController = createController(
        service: tunService,
        preferences: tunPrefs,
        windowsTunRetryDelays: const [Duration.zero, Duration.zero],
      );
      await tunController.restoreDesktopConnectionIfNeeded();
      expect(tunService.startCalls, 1);
      expect(tunController.status, const SingboxStatus.stopped());
      expect(tunController.state.failure, isNotNull);
      tunController.dispose();
      await tunService.dispose();
    });

    test('calling stop() during Windows TUN retry wait cancels immediately', () async {
      const winTunError =
          'configure tun interface: (create adapter: Cannot create a file '
          'when that file already exists. | open existing adapter: Element not found.)';

      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'tun');
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);

      final firstStartAttempted = Completer<void>();
      final service = _ConfigurableStartSingboxService(
        onStart: (_) {
          if (!firstStartAttempted.isCompleted) {
            firstStartAttempted.complete();
          }
          return left(winTunError);
        },
      );
      final controller = createController(
        service: service,
        preferences: prefs,
        windowsTunRetryDelays: const [Duration(seconds: 30)],
      );
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      final restoreFuture = controller.restoreDesktopConnectionIfNeeded();
      await firstStartAttempted.future;
      await Future<void>.delayed(Duration.zero);

      final stopwatch = Stopwatch()..start();
      await controller.stop();
      await restoreFuture;
      stopwatch.stop();

      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(service.startCalls, 1);
      expect(controller.status, const SingboxStatus.stopped());
      expect(prefs.read(ConnectionController.desktopAutoConnectKey, true), isFalse);
    });

    test('exhausting all Windows TUN retries surfaces failure', () async {
      const winTunError =
          'start or reload service: start inbound: start inbound/tun[tun-in]: '
          'configure tun interface: (create adapter: Cannot create a file '
          'when that file already exists. | open existing adapter: Element not found.)';

      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'tun');
      await prefs.write(ConnectionController.desktopAutoConnectKey, true);

      final service = _ConfigurableStartSingboxService(
        onStart: (_) => left(winTunError),
      );
      final controller = createController(
        service: service,
        preferences: prefs,
        windowsTunRetryDelays: const [Duration.zero, Duration.zero],
      );
      addTearDown(() async {
        controller.dispose();
        await service.dispose();
      });

      await controller.restoreDesktopConnectionIfNeeded();
      expect(service.startCalls, 3);
      expect(controller.status, const SingboxStatus.stopped());
      expect(controller.state.failure, isNotNull);
    });

    testWidgets('NanoHomeView invokes restoreDesktopConnectionIfNeeded on mount', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final spy = _SpyConnectionController();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(InMemoryPreferences()),
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore()),
            singboxStateProvider.overrideWith((ref) => spy),
            i18nManagerProvider.overrideWith((ref) => FakeI18nManager()),
            sessionControllerProvider.overrideWith(
              (ref) => FakeSessionController(),
            ),
            updateControllerProvider.overrideWith(
              (ref) => ResourceController<UpdateInfo>(
                () async => const UpdateInfo(hasUpdate: false),
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: NanoHomeView())),
        ),
      );
      await tester.pumpAndSettle();

      expect(spy.restoreCalls, 1);
    });
  });
}
