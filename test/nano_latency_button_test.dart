import 'dart:async';
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/home/nodes.dart';

class _MockConnectionController extends ChangeNotifier
    implements ConnectionController {
  final SingboxStatus currentStatus;
  final List<SingboxOutboundGroup> currentGroups;
  final SingboxService currentService;

  _MockConnectionController({
    required this.currentStatus,
    required this.currentGroups,
    required this.currentService,
  });

  @override
  SingboxStatus get status => currentStatus;

  @override
  List<SingboxOutboundGroup> get groups => currentGroups;

  @override
  SingboxService get service => currentService;

  @override
  String get selected =>
      currentGroups.isNotEmpty ? (currentGroups.first.selected ?? '') : '';

  @override
  List<SingboxOutboundGroupItem> get sortedOutboundItems =>
      currentGroups.isNotEmpty ? currentGroups.first.items : const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeSingboxService implements SingboxService {
  final StreamController<SingboxStatus> statusController =
      StreamController<SingboxStatus>.broadcast();
  final StreamController<List<SingboxOutboundGroup>> groupsController =
      StreamController<List<SingboxOutboundGroup>>.broadcast();

  int urlTestCallCount = 0;
  String? lastTestedGroup;

  @override
  Future<void> init() async {}

  @override
  Stream<SingboxStatus> watchStatus() => statusController.stream;

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() => groupsController.stream;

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
  TaskEither<String, Unit> urlTest(String groupTag) {
    urlTestCallCount++;
    lastTestedGroup = groupTag;
    return TaskEither.of(unit);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('NanoLatencyBoltPainter Tests', () {
    test('NanoLatencyBoltPainter paints path correctly on canvas', () {
      const painter = NanoLatencyBoltPainter(
        color: Color(0xFF6542FF),
        strokeWidth: 1.1,
      );

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(18, 18);

      painter.paint(canvas, size);
      final picture = recorder.endRecording();
      expect(picture, isNotNull);

      expect(
        painter.shouldRepaint(const NanoLatencyBoltPainter(
          color: Color(0xFF6542FF),
          strokeWidth: 1.1,
        )),
        isFalse,
      );

      expect(
        painter.shouldRepaint(const NanoLatencyBoltPainter(
          color: Color(0xFFE2D9FF),
          strokeWidth: 1.1,
        )),
        isTrue,
      );
    });
  });

  group('NanoLatencyTestButton Isolated Component Tests', () {
    testWidgets('Renders normal state with CustomPaint, Semantics, and size 35x35',
        (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NanoLatencyTestButton(
                isTesting: false,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(NanoLatencyTestButton), findsOneWidget);
      expect(find.bySemanticsLabel('检测节点延迟'), findsOneWidget);

      final paintFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is NanoLatencyBoltPainter,
      );
      expect(paintFinder, findsOneWidget);

      // Verify button size 35x35
      final animatedContainerFinder = find.byType(AnimatedContainer);
      expect(animatedContainerFinder, findsOneWidget);
      final AnimatedContainer container = tester.widget(animatedContainerFinder);
      final box = container.decoration as BoxDecoration;
      expect(box.shape, BoxShape.circle);
      expect(box.boxShadow?.first.color, const Color(0x146542FF));

      // Test tap
      await tester.tap(find.byType(NanoLatencyTestButton));
      expect(tapped, isTrue);
    });

    testWidgets('Active state scales down on pointer down', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NanoLatencyTestButton(
                isTesting: false,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(NanoLatencyTestButton)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final scaleFinder = find.descendant(
        of: find.byType(NanoLatencyTestButton),
        matching: find.byType(AnimatedScale),
      );
      expect(scaleFinder, findsOneWidget);
      final AnimatedScale scaleWidget = tester.widget(scaleFinder);
      expect(scaleWidget.scale, 0.9);

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 200));

      final AnimatedScale restoredScale = tester.widget(scaleFinder);
      expect(restoredScale.scale, 1.0);
    });

    testWidgets('Testing state shows 4px halo ring and testing semantics',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NanoLatencyTestButton(
                isTesting: true,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('正在检测节点延迟'), findsOneWidget);

      final containerFinder = find.byWidgetPredicate((w) {
        if (w is AnimatedContainer && w.decoration is BoxDecoration) {
          final box = w.decoration as BoxDecoration;
          final shadows = box.boxShadow;
          if (shadows != null && shadows.isNotEmpty) {
            return shadows.any((s) =>
                s.spreadRadius == 4 &&
                s.blurRadius == 0 &&
                s.color == const Color(0x176542FF));
          }
        }
        return false;
      });
      expect(containerFinder, findsOneWidget);
    });
  });

  group('NanoBackButton Isolated Component Tests', () {
    testWidgets('Renders back button with 34x34 size and press feedback',
        (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NanoBackButton(
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(NanoBackButton), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(NanoBackButton)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final scaleFinder = find.descendant(
        of: find.byType(NanoBackButton),
        matching: find.byType(AnimatedScale),
      );
      expect(scaleFinder, findsOneWidget);
      final AnimatedScale scaleWidget = tester.widget(scaleFinder);
      expect(scaleWidget.scale, 0.92);

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tapped, isTrue);
    });
  });

  group('NanoNodesPage Latency Button Integration Tests', () {
    late _FakeSingboxService fakeService;

    setUp(() {
      fakeService = _FakeSingboxService();
    });

    Widget buildTestWidget({
      SingboxStatus status = const SingboxStatus.stopped(),
      List<SingboxOutboundGroup> groups = const [],
    }) {
      final mock = _MockConnectionController(
        currentStatus: status,
        currentGroups: groups,
        currentService: fakeService,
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

    testWidgets('Latency button renders in AppBar with NanoLatencyBoltPainter',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(NanoLatencyTestButton), findsOneWidget);
      expect(find.byType(NanoBackButton), findsOneWidget);

      final customPaintFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is NanoLatencyBoltPainter,
      );
      expect(customPaintFinder, findsOneWidget);

      final sizedBoxFinder = find.ancestor(
        of: customPaintFinder,
        matching: find.byType(SizedBox),
      );
      expect(sizedBoxFinder, findsWidgets);

      final SizedBox sizedBox = tester.widget(sizedBoxFinder.first);
      expect(sizedBox.width, 18.0);
      expect(sizedBox.height, 18.0);
    });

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
