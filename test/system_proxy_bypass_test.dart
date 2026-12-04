import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/system_proxy_bypass.dart';
import 'package:phantom/state/connection.dart';

import 'support/fakes.dart';

class _FakeUserService extends UserService {
  final Map<String, dynamic> config;

  _FakeUserService(this.config) : super(Dio());

  @override
  Future<({String raw, Map<String, dynamic> config})> getSubConfigWithRaw(
    String subUrl,
  ) async => (raw: 'raw-sub', config: config);
}

class _FakeBypassService implements SystemProxyBypassService {
  int applyCalls = 0;
  int restoreCalls = 0;
  Completer<void>? restoreGate;
  bool restoreCompleted = false;

  @override
  Future<void> apply() async {
    applyCalls++;
  }

  @override
  Future<void> restore() async {
    restoreCalls++;
    if (restoreGate != null) {
      await restoreGate!.future;
    }
    restoreCompleted = true;
  }
}

Map<String, dynamic> _minimalBaseConfig() => {
  'experimental': {
    'clash_api': {'default_mode': '规则模式'},
  },
  'inbounds': <dynamic>[],
  'route': {'rules': <dynamic>[]},
  'dns': {'servers': <dynamic>[]},
};

ConnectionController _makeController({
  required String os,
  required InMemoryPreferences prefs,
  required FakeSingboxService service,
  required SystemProxyBypassService bypass,
}) => ConnectionController(
  service: service,
  subscriptions: _FakeUserService(_minimalBaseConfig()),
  preferences: prefs,
  os: os,
  portInUse: (_) async => false,
  systemProxyBypass: bypass,
  access: () => const ConnectionAccess(
    loggedIn: true,
    offline: false,
    validSubscription: true,
    trafficExhausted: false,
    subscriptionUrl: 'https://example.com/sub',
  ),
);

void main() {
  group('MacosSystemProxyBypassService', () {
    test('parseNetworkServices skips header and disabled (*) services', () {
      const stdout = '''
An asterisk (*) denotes that a network service is disabled.
Wi-Fi
*Bluetooth PAN
USB 10/100/1000 LAN
Thunderbolt Bridge
''';
      expect(
        MacosSystemProxyBypassService.parseNetworkServices(stdout),
        ['Wi-Fi', 'USB 10/100/1000 LAN', 'Thunderbolt Bridge'],
      );
    });

    test('parseBypassDomains handles empty notice and domain lines', () {
      expect(
        MacosSystemProxyBypassService.parseBypassDomains(
          "There aren't any bypass domains set on Wi-Fi.\n",
        ),
        isEmpty,
      );
      expect(
        MacosSystemProxyBypassService.parseBypassDomains(
          '*.corp.internal\n192.168.0.0/16\n\n',
        ),
        ['*.corp.internal', '192.168.0.0/16'],
      );
    });

    test('mergeBypassDomains preserves existing order and deduplicates case-insensitively', () {
      expect(
        MacosSystemProxyBypassService.mergeBypassDomains(
          ['*.corp.internal', 'LOCALHOST', '192.168.0.0/16'],
          ['localhost', '127.0.0.1', '192.168.0.0/16'],
        ),
        ['*.corp.internal', 'LOCALHOST', '192.168.0.0/16', '127.0.0.1'],
      );
    });

    test('apply caches per-service original domains, is idempotent, and restores accurately', () async {
      final bypassByService = <String, List<String>>{
        'Wi-Fi': [],
        'Ethernet': ['*.corp.local'],
      };
      final calls = <List<String>>[];

      final service = MacosSystemProxyBypassService(
        runProcess: (executable, arguments) async {
          expect(executable, 'networksetup');
          calls.add(arguments);
          final cmd = arguments.first;
          if (cmd == '-listallnetworkservices') {
            return ProcessResult(
              0,
              0,
              'An asterisk (*) denotes that a network service is disabled.\nWi-Fi\n*Disabled\nEthernet\n',
              '',
            );
          }
          if (cmd == '-getproxybypassdomains') {
            final svc = arguments[1];
            if (svc == 'Wi-Fi' && bypassByService['Wi-Fi']!.isEmpty) {
              return ProcessResult(
                0,
                0,
                "There aren't any bypass domains set on Wi-Fi.\n",
                '',
              );
            }
            return ProcessResult(
              0,
              0,
              bypassByService[svc]!.join('\n'),
              '',
            );
          }
          if (cmd == '-setproxybypassdomains') {
            final svc = arguments[1];
            final next = arguments.sublist(2);
            bypassByService[svc] =
                (next.length == 1 && next.first == 'Empty') ? [] : next;
            return ProcessResult(0, 0, '', '');
          }
          return ProcessResult(0, 1, '', 'unknown cmd');
        },
      );

      await service.apply();
      expect(
        bypassByService['Wi-Fi'],
        MacosSystemProxyBypassService.defaultBypassDomains,
      );
      expect(bypassByService['Ethernet'], [
        '*.corp.local',
        ...MacosSystemProxyBypassService.defaultBypassDomains,
      ]);

      // Second apply does not overwrite saved original state and skips redundant sets.
      final setCallsBeforeSecondApply =
          calls.where((c) => c.first == '-setproxybypassdomains').length;
      await service.apply();
      final setCallsAfterSecondApply =
          calls.where((c) => c.first == '-setproxybypassdomains').length;
      expect(setCallsAfterSecondApply, setCallsBeforeSecondApply);

      await service.restore();
      expect(bypassByService['Wi-Fi'], isEmpty);
      expect(bypassByService['Ethernet'], ['*.corp.local']);

      final lastWifiSet = calls.lastWhere(
        (c) => c.first == '-setproxybypassdomains' && c[1] == 'Wi-Fi',
      );
      expect(lastWifiSet, ['-setproxybypassdomains', 'Wi-Fi', 'Empty']);
    });

    test('apply and restore continue when one service returns an error', () async {
      final bypassByService = <String, List<String>>{'Ethernet': []};
      final service = MacosSystemProxyBypassService(
        runProcess: (_, arguments) async {
          final cmd = arguments.first;
          if (cmd == '-listallnetworkservices') {
            return ProcessResult(0, 0, 'Broken\nEthernet\n', '');
          }
          if (cmd == '-getproxybypassdomains' && arguments[1] == 'Broken') {
            return ProcessResult(0, 1, '', 'error');
          }
          if (cmd == '-getproxybypassdomains') {
            return ProcessResult(
              0,
              0,
              "There aren't any bypass domains set on Ethernet.\n",
              '',
            );
          }
          if (cmd == '-setproxybypassdomains') {
            bypassByService[arguments[1]] = arguments.sublist(2);
            return ProcessResult(0, 0, '', '');
          }
          return ProcessResult(0, 1, '', '');
        },
      );

      await service.apply();
      expect(
        bypassByService['Ethernet'],
        MacosSystemProxyBypassService.defaultBypassDomains,
      );
      await service.restore();
      expect(bypassByService['Ethernet'], ['Empty']);
    });

    test('skips unmodified service on both apply and restore', () async {
      final calls = <List<String>>[];
      final service = MacosSystemProxyBypassService(
        runProcess: (_, arguments) async {
          calls.add(arguments);
          final cmd = arguments.first;
          if (cmd == '-listallnetworkservices') {
            return ProcessResult(0, 0, 'Wi-Fi\n', '');
          }
          if (cmd == '-getproxybypassdomains') {
            return ProcessResult(
              0,
              0,
              MacosSystemProxyBypassService.defaultBypassDomains.join('\n'),
              '',
            );
          }
          return ProcessResult(0, 0, '', '');
        },
      );

      await service.apply();
      await service.restore();
      expect(
        calls.where((c) => c.first == '-setproxybypassdomains'),
        isEmpty,
      );
    });

    test('failed -setproxybypassdomains is not recorded or restored', () async {
      final calls = <List<String>>[];
      final service = MacosSystemProxyBypassService(
        runProcess: (_, arguments) async {
          calls.add(arguments);
          final cmd = arguments.first;
          if (cmd == '-listallnetworkservices') {
            return ProcessResult(0, 0, 'Wi-Fi\n', '');
          }
          if (cmd == '-getproxybypassdomains') {
            return ProcessResult(
              0,
              0,
              "There aren't any bypass domains set on Wi-Fi.\n",
              '',
            );
          }
          if (cmd == '-setproxybypassdomains') {
            return ProcessResult(0, 1, '', 'permission denied');
          }
          return ProcessResult(0, 1, '', '');
        },
      );

      await service.apply();
      expect(
        calls.where((c) => c.first == '-setproxybypassdomains'),
        hasLength(1),
      );

      await service.restore();
      expect(
        calls.where((c) => c.first == '-setproxybypassdomains'),
        hasLength(1),
      );
    });

    test('queries services concurrently via Future.wait', () async {
      final wifiGetStarted = Completer<void>();
      final wifiGetGate = Completer<void>();
      var ethernetGetStartedBeforeWifiCompleted = false;

      final service = MacosSystemProxyBypassService(
        runProcess: (_, arguments) async {
          final cmd = arguments.first;
          if (cmd == '-listallnetworkservices') {
            return ProcessResult(0, 0, 'Wi-Fi\nEthernet\n', '');
          }
          if (cmd == '-getproxybypassdomains' && arguments[1] == 'Wi-Fi') {
            wifiGetStarted.complete();
            await wifiGetGate.future;
            return ProcessResult(
              0,
              0,
              MacosSystemProxyBypassService.defaultBypassDomains.join('\n'),
              '',
            );
          }
          if (cmd == '-getproxybypassdomains' && arguments[1] == 'Ethernet') {
            if (wifiGetStarted.isCompleted && !wifiGetGate.isCompleted) {
              ethernetGetStartedBeforeWifiCompleted = true;
            }
            return ProcessResult(
              0,
              0,
              MacosSystemProxyBypassService.defaultBypassDomains.join('\n'),
              '',
            );
          }
          return ProcessResult(0, 0, '', '');
        },
      );

      final applyFuture = service.apply();
      await wifiGetStarted.future;
      await Future<void>.delayed(Duration.zero);
      expect(ethernetGetStartedBeforeWifiCompleted, isTrue);
      wifiGetGate.complete();
      await applyFuture;
    });

    test('concurrent apply followed immediately by restore cancels remaining writes and restores cleanly', () async {
      final wifiGetGate = Completer<void>();
      final wifiGetStarted = Completer<void>();
      final setCalls = <List<String>>[];

      final service = MacosSystemProxyBypassService(
        runProcess: (_, arguments) async {
          final cmd = arguments.first;
          if (cmd == '-listallnetworkservices') {
            return ProcessResult(0, 0, 'Wi-Fi\n', '');
          }
          if (cmd == '-getproxybypassdomains') {
            wifiGetStarted.complete();
            await wifiGetGate.future;
            return ProcessResult(
              0,
              0,
              "There aren't any bypass domains set on Wi-Fi.\n",
              '',
            );
          }
          if (cmd == '-setproxybypassdomains') {
            setCalls.add(arguments);
            return ProcessResult(0, 0, '', '');
          }
          return ProcessResult(0, 1, '', '');
        },
      );

      final applyFuture = service.apply();
      await wifiGetStarted.future;

      final restoreFuture = service.restore();
      wifiGetGate.complete();

      await Future.wait([applyFuture, restoreFuture]);
      expect(setCalls, isEmpty);
    });
  });

  group('WindowsSystemProxyBypassService', () {
    test('mergeWindowsBypass preserves existing, dedupes, and keeps <local> last', () {
      expect(
        WindowsSystemProxyBypassService.mergeWindowsBypass(
          '*.corp.local;<local>;192.168.*',
          ['localhost', '192.168.*', '<local>'],
        ),
        '*.corp.local;192.168.*;localhost;<local>',
      );
    });

    test('apply and restore round-trip ProxyOverride cleanly', () async {
      var store = '*.intranet;<local>';
      final service = WindowsSystemProxyBypassService(
        readOverride: () => store,
        writeOverride: (value) => store = value,
      );

      await service.apply();
      expect(store, contains('*.intranet'));
      expect(store, contains('192.168.*'));
      expect(store, contains('172.16.*'));
      expect(store, endsWith('<local>'));

      await service.restore();
      expect(store, '*.intranet;<local>');
    });

    test('readOverride returning null skips write and leaves restore as a no-op', () async {
      var writeCalls = 0;
      final service = WindowsSystemProxyBypassService(
        readOverride: () => null,
        writeOverride: (_) => writeCalls++,
      );

      await service.apply();
      await service.restore();
      expect(writeCalls, 0);
    });

    test('readOverride returning empty string applies defaults and restores empty string', () async {
      var store = '';
      final writes = <String>[];
      final service = WindowsSystemProxyBypassService(
        readOverride: () => store,
        writeOverride: (value) {
          writes.add(value);
          store = value;
        },
      );

      await service.apply();
      expect(store, contains('192.168.*'));
      expect(store, endsWith('<local>'));

      await service.restore();
      expect(store, '');
      expect(writes, hasLength(2));
    });

    test('already-complete ProxyOverride skips write and leaves restore as a no-op', () async {
      final complete =
          WindowsSystemProxyBypassService.defaultBypassEntries.join(';');
      var writeCalls = 0;
      final service = WindowsSystemProxyBypassService(
        readOverride: () => complete,
        writeOverride: (_) => writeCalls++,
      );

      await service.apply();
      await service.restore();
      expect(writeCalls, 0);
    });

    test('writeOverride throwing during apply leaves restore as a no-op', () async {
      var writeCalls = 0;
      final service = WindowsSystemProxyBypassService(
        readOverride: () => '*.corp.local',
        writeOverride: (_) {
          writeCalls++;
          throw StateError('wininet write failed');
        },
      );

      await service.apply();
      await service.restore();
      expect(writeCalls, 1);
    });
  });

  group('ConnectionController system proxy bypass lifecycle', () {
    test('explicit stop awaits restore completion and invokes restore only once', () async {
      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'mixed');
      final fakeService = FakeSingboxService();
      final bypass = _FakeBypassService();
      final controller = _makeController(
        os: 'macos',
        prefs: prefs,
        service: fakeService,
        bypass: bypass,
      );
      await controller.initService();
      addTearDown(() async {
        controller.dispose();
        await fakeService.dispose();
      });

      await controller.connect();
      expect(bypass.applyCalls, 1);

      final gate = Completer<void>();
      bypass.restoreGate = gate;

      var stopFinished = false;
      final stopFuture = controller.stop().whenComplete(() {
        stopFinished = true;
      });
      await Future<void>.delayed(Duration.zero);

      expect(stopFinished, isFalse);
      expect(bypass.restoreCalls, 1);

      gate.complete();
      await stopFuture;
      expect(stopFinished, isTrue);
      expect(bypass.restoreCompleted, isTrue);
      expect(bypass.restoreCalls, 1);
    });

    test('unexpected external SingboxStopped still triggers restore', () async {
      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'mixed');
      final fakeService = FakeSingboxService();
      final bypass = _FakeBypassService();
      final controller = _makeController(
        os: 'macos',
        prefs: prefs,
        service: fakeService,
        bypass: bypass,
      );
      await controller.initService();
      addTearDown(() async {
        controller.dispose();
        await fakeService.dispose();
      });

      await controller.connect();
      expect(bypass.applyCalls, 1);
      expect(bypass.restoreCalls, 0);

      fakeService.statusController.add(const SingboxStopped());
      await Future<void>.delayed(Duration.zero);
      expect(bypass.restoreCalls, 1);
    });

    test('does not apply on desktop tun or mobile platforms', () async {
      for (final scenario in [
        (os: 'macos', mode: 'tun'),
        (os: 'android', mode: 'mixed'),
        (os: 'ios', mode: 'mixed'),
      ]) {
        final prefs = InMemoryPreferences();
        await prefs.write('proxyMode', scenario.mode);
        final fakeService = FakeSingboxService();
        final bypass = _FakeBypassService();
        final controller = _makeController(
          os: scenario.os,
          prefs: prefs,
          service: fakeService,
          bypass: bypass,
        );

        await controller.connect();
        expect(bypass.applyCalls, 0, reason: '${scenario.os}/${scenario.mode}');

        controller.dispose();
        await fakeService.dispose();
      }
    });

    test('restores bypass when reloading from mixed into tun mode', () async {
      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'mixed');
      final fakeService = FakeSingboxService();
      final bypass = _FakeBypassService();
      final controller = _makeController(
        os: 'windows',
        prefs: prefs,
        service: fakeService,
        bypass: bypass,
      );
      addTearDown(() async {
        controller.dispose();
        await fakeService.dispose();
      });

      await controller.connect();
      expect(bypass.applyCalls, 1);

      await prefs.write('proxyMode', 'tun');
      await controller.reloadConfigIfRunning();
      expect(bypass.restoreCalls, 1);
    });
  });
}
