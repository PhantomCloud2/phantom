import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/home/nodes.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('NanoNodesPage Latency Button Integration Tests', () {
    late FakeSingboxService fakeService;

    setUp(() {
      fakeService = FakeSingboxService();
    });

    tearDown(() async {
      await fakeService.dispose();
    });

    Widget buildTestWidget({
      SingboxStatus status = const SingboxStatus.stopped(),
      List<SingboxOutboundGroup> groups = const [],
    }) {
      final mock = FakeConnectionController(
        status: status,
        groups: groups,
        service: fakeService,
      );
      return ProviderScope(
        overrides: [
          singboxStateProvider.overrideWith((ref) => mock),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: NanoNodesPage(),
          ),
        ),
      );
    }

    testWidgets('Tapping latency button when disconnected prompts plsLaunch',
        (tester) async {
      await tester.pumpWidget(
        buildTestWidget(status: const SingboxStatus.stopped()),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final buttonFinder = find.byType(NanoLatencyTestButton);
      expect(buttonFinder, findsOneWidget);

      await tester.tap(buttonFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Should show plsLaunch ("请先启动") snackbar/toast
      expect(find.text(t.nodes.plsLaunch), findsWidgets);
      expect(fakeService.urlTestCallCount, 0);
    });

    testWidgets('Tapping latency button when started triggers urlTest',
        (tester) async {
      final sampleGroups = [
        SingboxOutboundGroup(
          tag: 'proxy',
          type: ProxyType.selector,
          selected: '香港 01',
          items: [
            SingboxOutboundGroupItem(
              tag: '香港 01',
              type: ProxyType.shadowsocks,
              urlTestDelay: 50,
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          status: const SingboxStatus.started(),
          groups: sampleGroups,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final buttonFinder = find.byType(NanoLatencyTestButton);
      expect(buttonFinder, findsOneWidget);

      await tester.tap(buttonFinder);
      await tester.pump();

      expect(fakeService.urlTestCallCount, 1);
      expect(fakeService.lastTestedGroup, 'proxy');

      // Even when urlTest resolves immediately, bolt continues rotating smoothly for at least 1400ms
      await tester.pump(const Duration(milliseconds: 350));
      final rotationDuringTest = tester.widget<RotationTransition>(
        find.descendant(
          of: buttonFinder,
          matching: find.byType(RotationTransition),
        ),
      );
      expect(rotationDuringTest.turns.value, closeTo(0.5, 0.05));
      expect(find.bySemanticsLabel('正在检测节点延迟'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.bySemanticsLabel('检测节点延迟'), findsOneWidget);
    });
  });
}
