import 'dart:async';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/home/nodes.dart';
import 'package:phantom/view/phantom/pages/home/nodes.dart' as phantom;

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
  final StreamController<List<SingboxOutboundGroup>> groupsController =
      StreamController<List<SingboxOutboundGroup>>.broadcast();

  int watchGroupsSubscribeCount = 0;
  int watchGroupsCancelCount = 0;

  @override
  Future<void> init() async {}

  @override
  Stream<SingboxStatus> watchStatus() => statusController.stream;

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() {
    return groupsController.stream.asBroadcastStream(
      onListen: (_) => watchGroupsSubscribeCount++,
      onCancel: (_) => watchGroupsCancelCount++,
    );
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() =>
      groupsController.stream;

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
  ) =>
      TaskEither.of(unit);

  @override
  TaskEither<String, Unit> selectOutbound(
    String groupTag,
    String outboundTag,
  ) =>
      TaskEither.of(unit);

  @override
  TaskEither<String, Unit> setup(bool debug) => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) =>
      TaskEither.of(unit);

  @override
  TaskEither<String, Unit> stop() => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> urlTest(String groupTag) => TaskEither.of(unit);
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('ConnectionController Background Restore Tests', () {
    late _FakeSingboxService fakeService;
    late _InMemoryPreferences preferences;
    late ConnectionController controller;

    setUp(() {
      fakeService = _FakeSingboxService();
      preferences = _InMemoryPreferences();
      controller = ConnectionController(
        service: fakeService,
        subscriptions: UserService(Dio()),
        preferences: preferences,
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: 'https://example.com/sub',
        ),
        os: 'android',
        portInUse: (_) async => false,
      );
    });

    tearDown(() {
      controller.dispose();
    });

    test(
      'Automatically starts watchGroups subscription when service is already Started on app reopen',
      () async {
        await controller.initService();

        expect(controller.status, const SingboxStatus.stopped());
        expect(fakeService.watchGroupsSubscribeCount, 0);

        // Native reports service is started (already running in Android VPNService)
        fakeService.statusController.add(const SingboxStatus.started());
        await pumpEventQueue();

        expect(controller.status, const SingboxStatus.started());
        expect(fakeService.watchGroupsSubscribeCount, 1);

        // Send outbound groups from background service
        final sampleGroups = [
          SingboxOutboundGroup(
            tag: 'proxy',
            type: ProxyType.selector,
            selected: '香港 01',
            items: [
              SingboxOutboundGroupItem(
                tag: '香港 01',
                type: ProxyType.shadowsocks,
                urlTestDelay: 120,
              ),
              SingboxOutboundGroupItem(
                tag: '日本 01',
                type: ProxyType.shadowsocks,
                urlTestDelay: 180,
              ),
            ],
          ),
        ];

        fakeService.groupsController.add(sampleGroups);
        await pumpEventQueue();

        expect(controller.groups.length, 1);
        expect(controller.selected, '香港 01');
        expect(controller.sortedOutboundItems.length, 2);
        expect(controller.nodeDelay, 120);
      },
    );

    test(
      'Cancels watchGroups and resets groups to empty when service stops from notification/quick settings',
      () async {
        await controller.initService();
        fakeService.statusController.add(const SingboxStatus.started());
        await pumpEventQueue();

        final sampleGroups = [
          SingboxOutboundGroup(
            tag: 'proxy',
            type: ProxyType.selector,
            selected: '香港 01',
            items: [
              SingboxOutboundGroupItem(
                tag: '香港 01',
                type: ProxyType.shadowsocks,
                urlTestDelay: 100,
              ),
            ],
          ),
        ];
        fakeService.groupsController.add(sampleGroups);
        await pumpEventQueue();
        expect(controller.groups.isNotEmpty, isTrue);

        // VPN stopped from notification / system
        fakeService.statusController.add(const SingboxStatus.stopped());
        await pumpEventQueue();

        expect(controller.status, const SingboxStatus.stopped());
        expect(controller.groups, isEmpty);
        expect(controller.selected, '');
      },
    );
  });

  group('NanoNodesPage UI Loading and Empty State Tests', () {
    testWidgets('Shows CircularProgressIndicator when started but groups loading',
        (tester) async {
      final fakeService = _FakeSingboxService();
      final controller = ConnectionController(
        service: fakeService,
        subscriptions: UserService(Dio()),
        preferences: _InMemoryPreferences(),
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
        os: 'android',
        portInUse: (_) async => false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            singboxStateProvider.overrideWith((ref) => controller),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoNodesPage(),
            ),
          ),
        ),
      );

      await controller.initService();
      fakeService.statusController.add(const SingboxStatus.started());
      await tester.pump();

      // Groups are still empty while loading: should show progress indicator
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(t.nodes.empty), findsNothing);

      // Groups arrive: should show node list
      fakeService.groupsController.add([
        SingboxOutboundGroup(
          tag: 'proxy',
          type: ProxyType.selector,
          selected: '香港 01',
          items: [
            SingboxOutboundGroupItem(
              tag: '香港 01',
              type: ProxyType.shadowsocks,
              urlTestDelay: 120,
            ),
          ],
        ),
      ]);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('香港 01'), findsWidgets);
    });

    testWidgets('Shows plsLaunch when disconnected (stopped)', (tester) async {
      final fakeService = _FakeSingboxService();
      final controller = ConnectionController(
        service: fakeService,
        subscriptions: UserService(Dio()),
        preferences: _InMemoryPreferences(),
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
        os: 'android',
        portInUse: (_) async => false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            singboxStateProvider.overrideWith((ref) => controller),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoNodesPage(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(t.nodes.empty), findsOneWidget);
      expect(find.text(t.nodes.plsLaunch), findsOneWidget);
    });
  });

  group('PhantomNodesPage UI Loading and Empty State Tests', () {
    testWidgets('Shows CircularProgressIndicator when started but items empty',
        (tester) async {
      final fakeService = _FakeSingboxService();
      final controller = ConnectionController(
        service: fakeService,
        subscriptions: UserService(Dio()),
        preferences: _InMemoryPreferences(),
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
        os: 'android',
        portInUse: (_) async => false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            singboxStateProvider.overrideWith((ref) => controller),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: phantom.NodesPage(),
            ),
          ),
        ),
      );

      await controller.initService();
      fakeService.statusController.add(const SingboxStatus.started());
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(t.nodes.empty), findsNothing);

      fakeService.groupsController.add([
        SingboxOutboundGroup(
          tag: 'proxy',
          type: ProxyType.selector,
          selected: '香港 01',
          items: [
            SingboxOutboundGroupItem(
              tag: '香港 01',
              type: ProxyType.shadowsocks,
              urlTestDelay: 120,
            ),
          ],
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('香港 01'), findsWidgets);
    });

    testWidgets('Shows plsLaunch when disconnected (stopped)', (tester) async {
      final fakeService = _FakeSingboxService();
      final controller = ConnectionController(
        service: fakeService,
        subscriptions: UserService(Dio()),
        preferences: _InMemoryPreferences(),
        access: () => const ConnectionAccess(
          loggedIn: true,
          offline: false,
          validSubscription: true,
          trafficExhausted: false,
          subscriptionUrl: '',
        ),
        os: 'android',
        portInUse: (_) async => false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            singboxStateProvider.overrideWith((ref) => controller),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: phantom.NodesPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text(t.nodes.empty), findsOneWidget);
      expect(find.text(t.nodes.plsLaunch), findsOneWidget);
    });

    test('SingboxOutboundGroupItem round-trips mieru and anytls ProxyType', () {
      for (final typeName in ['mieru', 'anytls']) {
        final item = SingboxOutboundGroupItem.fromJson({
          'tag': 'node-$typeName',
          'type': typeName,
          'url-test-delay': 42,
        });
        expect(item.type.name, typeName);
        final json = item.toJson();
        expect(json['type'], typeName);
      }
    });
  });
}
