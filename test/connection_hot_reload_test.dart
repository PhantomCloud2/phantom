import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/services/apis/device.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/connection_config.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

class _FakeUserService extends UserService {
  int fetchCalls = 0;
  final Map<String, dynamic> config;

  _FakeUserService(this.config) : super(Dio());

  @override
  Future<({String raw, Map<String, dynamic> config})> getSubConfigWithRaw(
    String subUrl,
  ) async {
    fetchCalls++;
    return (raw: 'raw-sub', config: config);
  }
}

class _FakeDeviceService extends DeviceService {
  int connectCalls = 0;
  int disconnectCalls = 0;

  _FakeDeviceService() : super(Dio());

  @override
  Future<void> connect(String machineId, {int maxRetries = 1}) async {
    connectCalls++;
  }

  @override
  Future<void> disconnect(String machineId, {String? token}) async {
    disconnectCalls++;
  }
}

Map<String, dynamic> _sampleBaseConfig({String defaultMode = '规则模式'}) => {
  'experimental': {
    'clash_api': {'default_mode': defaultMode},
  },
  'inbounds': <dynamic>[],
  'route': {'rules': <dynamic>[]},
  'dns': {
    'servers': [
      {
        'tag': 'google_dns',
        'type': 'https',
        'server': '8.8.8.8',
        'detour': '节点选择',
      },
      {
        'tag': 'ali_dns',
        'type': 'https',
        'server': '223.5.5.5',
      },
      {
        'tag': 'fakeip',
        'type': 'fakeip',
        'inet4_range': '198.18.0.0/15',
        'inet6_range': 'fd00::/18',
      },
    ],
    'rules': [
      {'clash_mode': '全球直连', 'server': 'ali_dns'},
      {'clash_mode': '全局代理', 'server': 'google_dns'},
      {'rule_set': 'geosite-cn', 'server': 'ali_dns'},
      {
        'query_type': ['A', 'AAAA'],
        'server': 'fakeip',
      },
    ],
    'final': 'ali_dns',
  },
  'outbounds': [
    {'tag': 'SG-Node'},
  ],
};

String _encryptConfig(Map<String, dynamic> payload) {
  final key = encrypt.Key.fromUtf8(AppCrypto.aesKey);
  final iv = encrypt.IV.fromUtf8(AppCrypto.aesIv);
  final encrypter = encrypt.Encrypter(
    encrypt.AES(key, mode: encrypt.AESMode.cbc),
  );
  return encrypter.encrypt(jsonEncode(payload), iv: iv).base64;
}

List<SingboxOutboundGroup> _makeGroups({String selected = '新加坡-A(流量)'}) => [
  SingboxOutboundGroup(
    tag: 'proxy',
    type: ProxyType.selector,
    selected: selected,
    items: [
      SingboxOutboundGroupItem(
        tag: '自动选择',
        type: ProxyType.urltest,
        urlTestDelay: 50,
      ),
      SingboxOutboundGroupItem(
        tag: '新加坡-A(流量)',
        type: ProxyType.shadowsocks,
        urlTestDelay: 10,
      ),
    ],
  ),
];

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'app_device_machine_id': 'test-machine-1',
    });
  });

  group('ConnectionController Unified Hot Reload Tests', () {
    late FakeSingboxService service;
    late InMemoryPreferences preferences;
    late _FakeUserService userService;
    late _FakeDeviceService deviceService;

    ConnectionController buildController({String os = 'android'}) {
      return ConnectionController(
        service: service,
        subscriptions: userService,
        preferences: preferences,
        os: os,
        portInUse: (_) async => false,
        deviceService: deviceService,
        getCommonConfig: () => CommonConfig(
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
        ),
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: 'https://example.com/sub',
        ),
      );
    }

    Future<({FakeSingboxService service, ConnectionController controller})>
        createStartedOfflineController(String os) async {
      final testService = FakeSingboxService(emitStatusOnStartStop: true);
      final testPrefs = InMemoryPreferences();
      final ctrl = ConnectionController(
        service: testService,
        subscriptions: userService,
        preferences: testPrefs,
        os: os,
        portInUse: (_) async => false,
        deviceService: deviceService,
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: true,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
      );
      await testPrefs.write('token', 'tok-1');
      await OfflineSubscriptionCache(testPrefs).save(
        _encryptConfig(_sampleBaseConfig()),
        'tok-1',
      );
      return (service: testService, controller: ctrl);
    }

    setUp(() {
      service = FakeSingboxService(emitStatusOnStartStop: true);
      preferences = InMemoryPreferences();
      userService = _FakeUserService(_sampleBaseConfig());
      deviceService = _FakeDeviceService();
    });

    tearDown(() async {
      await service.dispose();
    });

    test(
      'Route mode toggle hot-reloads in-place without disconnect, refetch, or lease drop',
      () async {
        final controller = buildController(os: 'android');
        addTearDown(controller.dispose);

        await controller.connect();
        await Future<void>.delayed(Duration.zero);
        expect(controller.status, const SingboxStarted());
        expect(userService.fetchCalls, 1);

        await preferences.write('isGlobalMode', true);
        await controller.reloadConfigIfRunning();

        expect(service.restartCalls, 1);
        expect(service.stopCalls, 0);
        expect(service.startCalls, 1);
        expect(userService.fetchCalls, 1);
        expect(deviceService.connectCalls, 1);
        expect(deviceService.disconnectCalls, 0);
        expect(
          jsonDecode(service.lastRestartConfig!)['experimental']['clash_api']['default_mode'],
          '全局代理',
        );

        await preferences.write('isGlobalMode', false);
        await controller.reloadConfigIfRunning();

        expect(service.restartCalls, 2);
        expect(service.stopCalls, 0);
        expect(userService.fetchCalls, 1);
        expect(
          jsonDecode(service.lastRestartConfig!)['experimental']['clash_api']['default_mode'],
          '规则模式',
        );
      },
    );

    test(
      'Safe mode toggle hot-reloads cached base config without refetching subscription',
      () async {
        final controller = buildController(os: 'ios');
        addTearDown(controller.dispose);

        await controller.connect();
        await Future<void>.delayed(Duration.zero);

        await preferences.write('safeDns', false);
        await controller.reloadConfigIfRunning();

        expect(service.restartCalls, 1);
        expect(service.stopCalls, 0);
        expect(service.startCalls, 1);
        expect(userService.fetchCalls, 1);
        final patched = jsonDecode(service.lastRestartConfig!) as Map<String, dynamic>;
        expect(patched['dns']['servers'], [
          {'tag': 'google_dns', 'type': 'udp', 'server': '223.5.5.5'},
          {'tag': 'ali_dns', 'type': 'udp', 'server': '223.6.6.6'},
          {
            'tag': 'fakeip',
            'type': 'fakeip',
            'inet4_range': '198.18.0.0/15',
            'inet6_range': 'fd00::/18',
          },
        ]);
        expect(patched['dns']['rules'][3], {
          'query_type': ['A', 'AAAA'],
          'server': 'fakeip',
        });

        await preferences.write('safeDns', true);
        await controller.reloadConfigIfRunning();

        expect(service.restartCalls, 2);
        final restored = jsonDecode(service.lastRestartConfig!) as Map<String, dynamic>;
        expect(restored['dns']['servers'], [
          {
            'tag': 'google_dns',
            'type': 'https',
            'server': '8.8.8.8',
            'detour': '节点选择',
          },
          {
            'tag': 'ali_dns',
            'type': 'https',
            'server': '223.5.5.5',
          },
          {
            'tag': 'fakeip',
            'type': 'fakeip',
            'inet4_range': '198.18.0.0/15',
            'inet6_range': 'fd00::/18',
          },
        ]);
      },
    );

    test(
      'Desktop delayed transient SingboxStopped after service.restart does not wipe state or leak real stops',
      () async {
        final cleanController = buildController(os: 'windows');
        addTearDown(cleanController.dispose);

        await cleanController.connect();
        await Future<void>.delayed(Duration.zero);
        expect(cleanController.status, const SingboxStarted());

        // Simulate Desktop ReceivePort delivering STOPPED *after* restart() returns (when isRestarting is already false).
        service.onRestart = () {
          scheduleMicrotask(() {
            service.statusController.add(const SingboxStopped());
            service.statusController.add(const SingboxStarted());
          });
        };

        await preferences.write('isGlobalMode', true);
        await cleanController.reloadConfigIfRunning();
        expect(cleanController.isRestarting, isFalse);

        // Flush microtask queue so delayed STOPPED -> STARTED arrive after isRestarting is false.
        await Future<void>.delayed(Duration.zero);
        expect(cleanController.status, const SingboxStarted());
        expect(deviceService.connectCalls, 1);
        expect(deviceService.disconnectCalls, 0);

        // Verify _activeBaseConfig survived the delayed transient SingboxStopped:
        // a second reloadConfigIfRunning uses service.restart (not stop + connect).
        await preferences.write('safeDns', false);
        await cleanController.reloadConfigIfRunning();
        await Future<void>.delayed(Duration.zero);
        expect(service.restartCalls, 2);
        expect(service.stopCalls, 0);
        expect(cleanController.status, const SingboxStarted());

        // Now verify a REAL unexpected SingboxStopped is NOT suppressed afterwards.
        service.statusController.add(const SingboxStopped());
        await Future<void>.delayed(Duration.zero);
        expect(cleanController.status, const SingboxStopped());
      },
    );

    test(
      'reloadConfigIfRunning recovers base config from offline cache on restored session or falls back to restartIfRunning',
      () async {
        final encrypted = _encryptConfig(_sampleBaseConfig());
        await preferences.write('token', 'tok-1');
        await OfflineSubscriptionCache(preferences).save(encrypted, 'tok-1');

        final restoredController = buildController(os: 'android');
        addTearDown(restoredController.dispose);
        await restoredController.initService();
        service.statusController.add(const SingboxStarted());
        await Future<void>.delayed(Duration.zero);

        await preferences.write('safeDns', false);
        await restoredController.reloadConfigIfRunning();

        expect(service.restartCalls, 1);
        expect(service.stopCalls, 0);
        expect(userService.fetchCalls, 0);

        final freshPrefs = InMemoryPreferences();
        final uncachedController = ConnectionController(
          service: service,
          subscriptions: userService,
          preferences: freshPrefs,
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
        addTearDown(uncachedController.dispose);
        await uncachedController.initService();
        service.statusController.add(const SingboxStarted());
        await Future<void>.delayed(Duration.zero);

        await uncachedController.reloadConfigIfRunning();
        expect(service.stopCalls, 1);
        expect(service.startCalls, 1);
        expect(userService.fetchCalls, 1);
      },
    );

    test(
      'suppresses transient Stopping/Stopped/Starting across desktop and mobile reload without dropping status or resetting selection',
      () async {
        for (final os in ['macos', 'android', 'ios']) {
          final pair = await createStartedOfflineController(os);
          final testService = pair.service;
          final ctrl = pair.controller;

          await ctrl.connect();
          await Future<void>.delayed(Duration.zero);

          testService.groupsController.add(_makeGroups());
          await Future<void>.delayed(Duration.zero);
          expect(ctrl.selected, '新加坡-A(流量)');

          final observedStatuses = <SingboxStatus>[];
          void listener() => observedStatuses.add(ctrl.status);
          ctrl.addListener(listener);

          testService.onRestart = () {
            scheduleMicrotask(() {
              if (os == 'macos') {
                testService.statusController.add(const SingboxStopping());
                testService.statusController.add(const SingboxStopped());
              }
              testService.statusController.add(const SingboxStarting());
              testService.statusController.add(const SingboxStarted());
            });
          };

          await ctrl.reloadConfigIfRunning(baseConfig: _sampleBaseConfig());
          await Future<void>.delayed(Duration.zero);

          // Simulate sing-box pushing updated groups (selector reset to default) after reload.
          testService.groupsController.add(_makeGroups(selected: '自动选择'));
          await Future<void>.delayed(Duration.zero);

          expect(
            observedStatuses.every((s) => s == const SingboxStarted()),
            isTrue,
            reason: 'Status should stay SingboxStarted throughout reload on $os',
          );
          expect(testService.selectedOutbounds, [('proxy', '新加坡-A(流量)')]);

          // Real stop afterwards must still take effect.
          testService.statusController.add(const SingboxStopped());
          await Future<void>.delayed(Duration.zero);
          expect(ctrl.status, const SingboxStopped());

          ctrl.removeListener(listener);
          ctrl.dispose();
          await testService.dispose();
        }
      },
    );

    test(
      'mobile stale groups before SingboxStarted does not consume pending selection restore',
      () async {
        final pair = await createStartedOfflineController('android');
        final testService = pair.service;
        final ctrl = pair.controller;
        addTearDown(() async {
          ctrl.dispose();
          await testService.dispose();
        });

        await ctrl.connect();
        await Future<void>.delayed(Duration.zero);

        testService.groupsController.add(_makeGroups());
        await Future<void>.delayed(Duration.zero);

        // Android MethodHandler returns before BoxService.serviceReload() runs.
        await ctrl.reloadConfigIfRunning(baseConfig: _sampleBaseConfig());

        // Old core pushes a groups tick BEFORE SingboxStarting -> SingboxStarted.
        testService.groupsController.add(_makeGroups());
        await Future<void>.delayed(Duration.zero);
        expect(testService.selectedOutbounds, isEmpty);

        // Now native finishes reload: SingboxStarting -> SingboxStarted, then new groups reset to default.
        testService.statusController.add(const SingboxStarting());
        testService.statusController.add(const SingboxStarted());
        await Future<void>.delayed(Duration.zero);

        testService.groupsController.add(_makeGroups(selected: '自动选择'));
        await Future<void>.delayed(Duration.zero);

        expect(ctrl.status, const SingboxStarted());
        expect(testService.selectedOutbounds, [('proxy', '新加坡-A(流量)')]);
      },
    );

    test(
      'reloadPerAppProxyIfRunning suppresses transient reload state, restores selection, and skips when stopped',
      () async {
        final pair = await createStartedOfflineController('android');
        final testService = pair.service;
        final ctrl = pair.controller;
        addTearDown(() async {
          ctrl.dispose();
          await testService.dispose();
        });

        var triggerCalls = 0;
        final skipped = await ctrl.reloadPerAppProxyIfRunning(() async {
          triggerCalls++;
          return true;
        });
        expect(skipped, isFalse);
        expect(triggerCalls, 0);

        await ctrl.connect();
        await Future<void>.delayed(Duration.zero);

        testService.groupsController.add(_makeGroups());
        await Future<void>.delayed(Duration.zero);

        final observedStatuses = <SingboxStatus>[];
        void listener() => observedStatuses.add(ctrl.status);
        ctrl.addListener(listener);

        final reloaded = await ctrl.reloadPerAppProxyIfRunning(() async {
          triggerCalls++;
          return true;
        });
        expect(reloaded, isTrue);
        expect(triggerCalls, 1);

        testService.statusController.add(const SingboxStarting());
        testService.statusController.add(const SingboxStarted());
        await Future<void>.delayed(Duration.zero);

        testService.groupsController.add(_makeGroups(selected: '自动选择'));
        await Future<void>.delayed(Duration.zero);

        expect(observedStatuses.every((s) => s == const SingboxStarted()), isTrue);
        expect(testService.selectedOutbounds, [('proxy', '新加坡-A(流量)')]);
        ctrl.removeListener(listener);
      },
    );

    test(
      'android reset groups arriving before SingboxStarted restores selection on SingboxStarted',
      () async {
        final pair = await createStartedOfflineController('android');
        final testService = pair.service;
        final ctrl = pair.controller;
        addTearDown(() async {
          ctrl.dispose();
          await testService.dispose();
        });

        await ctrl.connect();
        await Future<void>.delayed(Duration.zero);

        testService.groupsController.add(_makeGroups());
        await Future<void>.delayed(Duration.zero);

        await ctrl.reloadConfigIfRunning(baseConfig: _sampleBaseConfig());

        // New reset groups arrive before Android Status.Started.
        testService.groupsController.add(_makeGroups(selected: '自动选择'));
        await Future<void>.delayed(Duration.zero);
        expect(testService.selectedOutbounds, isEmpty);

        // Once SingboxStarted arrives, pending restore runs immediately against state.groups.
        testService.statusController.add(const SingboxStarted());
        await Future<void>.delayed(Duration.zero);
        expect(testService.selectedOutbounds, [('proxy', '新加坡-A(流量)')]);
      },
    );

    test(
      'ios reset groups arriving during in-flight reload without status event restores immediately',
      () async {
        final pair = await createStartedOfflineController('ios');
        final testService = pair.service;
        final ctrl = pair.controller;
        addTearDown(() async {
          ctrl.dispose();
          await testService.dispose();
        });

        await ctrl.connect();
        await Future<void>.delayed(Duration.zero);

        testService.groupsController.add(_makeGroups());
        await Future<void>.delayed(Duration.zero);

        // Simulate reset groups arriving while service.restart() is awaiting and iOS emits no status change.
        testService.onRestart = () async {
          testService.groupsController.add(_makeGroups(selected: '自动选择'));
          await Future<void>.delayed(Duration.zero);
        };

        await ctrl.reloadConfigIfRunning(baseConfig: _sampleBaseConfig());
        await Future<void>.delayed(Duration.zero);
        expect(testService.selectedOutbounds, [('proxy', '新加坡-A(流量)')]);
      },
    );
  });

  group('SettingsController callback dispatch', () {
    test('routes isGlobalMode/safeDns to reloadConfig and listenPort to restart', () async {
      final prefs = InMemoryPreferences();
      var fullRestartCalls = 0;
      var reloadConfigCalls = 0;

      final ctrl = SettingsController(
        prefs,
        tunSupported: true,
        restart: () async => fullRestartCalls++,
        reloadConfig: () async => reloadConfigCalls++,
      );
      addTearDown(ctrl.dispose);

      await ctrl.update(isGlobalMode: true);
      expect(reloadConfigCalls, 1);
      expect(fullRestartCalls, 0);

      await ctrl.update(safeDns: false);
      expect(reloadConfigCalls, 2);
      expect(fullRestartCalls, 0);

      await ctrl.update(listenPort: 17890);
      expect(fullRestartCalls, 1);
      expect(reloadConfigCalls, 2);
    });
  });

  group('patchConnectionConfig safeDns override', () {
    test('preserves fakeip, local, hosts, dhcp and custom upstream tags', () {
      final raw = {
        'experimental': {
          'clash_api': {'default_mode': '智能首选'},
        },
        'route': {'rules': <dynamic>[]},
        'inbounds': <dynamic>[],
        'dns': {
          'servers': [
            {
              'tag': 'remote_dns',
              'type': 'https',
              'server': '1.1.1.1',
              'path': '/dns-query',
              'detour': '节点选择',
            },
            {'tag': 'local', 'type': 'local'},
            {'tag': 'hosts_dns', 'type': 'hosts'},
            {'tag': 'dhcp_dns', 'type': 'dhcp'},
            {
              'tag': 'fakeip',
              'type': 'fakeip',
              'inet4_range': '198.18.0.0/15',
              'inet6_range': 'fd00::/18',
            },
          ],
          'rules': [
            {'server': 'remote_dns'},
            {'server': 'fakeip'},
          ],
          'final': 'remote_dns',
        },
      };

      final patched = jsonDecode(
        patchConnectionConfig(
          raw,
          const ConnectionSettings(safeDns: false),
          'android',
        ),
      ) as Map<String, dynamic>;

      expect(patched['dns']['servers'], [
        {'tag': 'remote_dns', 'type': 'udp', 'server': '223.5.5.5'},
        {'tag': 'local', 'type': 'local'},
        {'tag': 'hosts_dns', 'type': 'hosts'},
        {'tag': 'dhcp_dns', 'type': 'dhcp'},
        {
          'tag': 'fakeip',
          'type': 'fakeip',
          'inet4_range': '198.18.0.0/15',
          'inet6_range': 'fd00::/18',
        },
      ]);
      expect(patched['dns']['final'], 'remote_dns');
    });

    test('appends default local UDP servers when only special servers or empty list exist', () {
      final onlyFakeip = {
        'experimental': {
          'clash_api': {'default_mode': '智能首选'},
        },
        'route': {'rules': <dynamic>[]},
        'inbounds': <dynamic>[],
        'dns': {
          'servers': [
            {'tag': 'fakeip', 'type': 'fakeip'},
          ],
        },
      };

      final patched = jsonDecode(
        patchConnectionConfig(
          onlyFakeip,
          const ConnectionSettings(safeDns: false),
          'ios',
        ),
      ) as Map<String, dynamic>;

      expect(patched['dns']['servers'], [
        {'tag': 'fakeip', 'type': 'fakeip'},
        {'tag': 'google_dns', 'type': 'udp', 'server': '223.5.5.5'},
        {'tag': 'ali_dns', 'type': 'udp', 'server': '223.6.6.6'},
      ]);
    });
  });

  group('patchConnectionConfig desktop TUN and LAN Share', () {
    test('desktop TUN mode handles configs without dns.rules gracefully', () {
      final minimal = {
        'experimental': {
          'clash_api': {'default_mode': '规则模式'},
        },
        'route': {'rules': <dynamic>[]},
        'inbounds': <dynamic>[],
        'dns': {'servers': <dynamic>[]},
      };

      final patched = jsonDecode(
        patchConnectionConfig(
          minimal,
          const ConnectionSettings(proxyMode: 'tun', listenPort: 65532),
          'macos',
        ),
      ) as Map<String, dynamic>;

      expect(patched['inbounds'], hasLength(2));
      expect((patched['dns'] as Map).containsKey('rules'), isFalse);
    });

    test('desktop mixed mode emits single mixed-in with system proxy and does not inject TUN DNS rule', () {
      final patched = jsonDecode(
        patchConnectionConfig(
          _sampleBaseConfig(),
          const ConnectionSettings(proxyMode: 'mixed', listenPort: 65533),
          'macos',
        ),
      ) as Map<String, dynamic>;

      expect(patched['inbounds'], [
        {
          'type': 'mixed',
          'tag': 'mixed-in',
          'listen': '0.0.0.0',
          'listen_port': 65533,
          'set_system_proxy': true,
        },
      ]);

      final dnsRules = patched['dns']['rules'] as List<dynamic>;
      expect(
        dnsRules.any((r) => r is Map && r['action'] == 'predefined'),
        isFalse,
      );
    });

    test('desktop TUN mode inherits route_exclude_address from template when present', () {
      final withExcludes = _sampleBaseConfig();
      withExcludes['inbounds'] = [
        {
          'tag': 'tun-in',
          'type': 'tun',
          'route_exclude_address': ['10.0.0.0/8', '192.168.0.0/16'],
        },
      ];

      final patched = jsonDecode(
        patchConnectionConfig(
          withExcludes,
          const ConnectionSettings(proxyMode: 'tun', listenPort: 65532),
          'macos',
        ),
      ) as Map<String, dynamic>;

      final tunInbound = (patched['inbounds'] as List<dynamic>).first as Map;
      expect(tunInbound['mtu'], 1500);
      expect(tunInbound['route_exclude_address'], ['10.0.0.0/8', '192.168.0.0/16']);
    });

    test('desktop TUN mode falls back to defaultTunRouteExcludeAddress when template omits it', () {
      final patched = jsonDecode(
        patchConnectionConfig(
          _sampleBaseConfig(),
          const ConnectionSettings(proxyMode: 'tun', listenPort: 65532),
          'windows',
        ),
      ) as Map<String, dynamic>;

      final tunInbound = (patched['inbounds'] as List<dynamic>).first as Map;
      expect(tunInbound['mtu'], 9000);
      expect(tunInbound['route_exclude_address'], defaultTunRouteExcludeAddress);
    });

    test('macOS supports tun proxyMode and patches tun-in with empty interface_name', () async {
      final prefs = InMemoryPreferences();
      await prefs.write('proxyMode', 'tun');

      final controller = SettingsController(
        prefs,
        restart: () async {},
        tunSupported: true,
      );

      expect(controller.state.connection.proxyMode, 'tun');
      await controller.update(proxyMode: 'mixed');
      expect(controller.state.connection.proxyMode, 'mixed');
      await controller.update(proxyMode: 'tun');
      expect(controller.state.connection.proxyMode, 'tun');

      final patched = jsonDecode(
        patchConnectionConfig(
          {
            'experimental': {'clash_api': {'default_mode': 'auto'}},
            'route': {
              'rules': [
                {'inbound': ['tun-in', 'mixed-in']},
              ],
            },
            'inbounds': [],
            'dns': {'servers': []},
          },
          const ConnectionSettings(proxyMode: 'tun', listenPort: 65532),
          'macos',
        ),
      ) as Map<String, dynamic>;
      final inbounds = patched['inbounds'] as List<dynamic>;
      expect(inbounds, hasLength(2));
      final tunInbound = inbounds[0] as Map<String, dynamic>;
      expect(tunInbound['tag'], 'tun-in');
      expect(tunInbound['type'], 'tun');
      expect(tunInbound['interface_name'], '');
      expect(tunInbound['address'], ['172.19.0.1/30', 'fdfe:dcba:9876::1/126']);
      expect(tunInbound.containsKey('platform'), isFalse);

      final mixedInbound = inbounds[1] as Map<String, dynamic>;
      expect(mixedInbound['tag'], 'mixed-in');
      expect(mixedInbound['type'], 'mixed');
      expect(mixedInbound['listen'], '0.0.0.0');
      expect(mixedInbound['listen_port'], 65532);
      expect(mixedInbound['set_system_proxy'], isFalse);
    });
  });
}
