import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/nano/pages/home/index.dart';
import 'package:phantom/view/nano/pages/home/nodes.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/connection_stats_card.dart';
import 'package:phantom/view/nano/widgets/faq_sheet.dart';
import 'package:phantom/view/nano/widgets/home_node_card.dart';
import 'package:phantom/view/nano/widgets/home_subscription_card.dart';
import 'package:phantom/view/nano/widgets/home_subscription_effects.dart';
import 'package:phantom/view/nano/widgets/nano_update_pill.dart';
import 'package:phantom/view/nano/widgets/vpn_power_button.dart';

class _MockGlobalStore extends ChangeNotifier implements GlobalStore {
  final int? _resetDay;
  final bool _isLogin;
  final bool _isOfflineMode;
  final Plan? _plan;
  final int? _expiredAt;
  final int? _subRemainingDays;
  final double _totalFlow;
  final double _usedFlow;
  final double _remainFlow;
  _MockGlobalStore({
    int? resetDay = 3,
    bool isLogin = true,
    bool isOfflineMode = false,
    Plan? plan,
    bool useDefaultPlan = true,
    int? expiredAt,
    int? subRemainingDays = 30,
    double totalFlow = 50.0,
    double usedFlow = 18.6,
    double remainFlow = 31.4,
  })  : _resetDay = resetDay,
        _isLogin = isLogin,
        _isOfflineMode = isOfflineMode,
        _expiredAt = expiredAt,
        _subRemainingDays = subRemainingDays,
        _totalFlow = totalFlow,
        _usedFlow = usedFlow,
        _remainFlow = remainFlow,
        _plan = plan ??
            (useDefaultPlan
                ? NanoPlanMeta.mockPlans.firstWhere((p) => p.name == '白羊座')
                : null);

  @override
  bool get isOfflineMode => _isOfflineMode;

  @override
  bool get isLogin => _isLogin;

  @override
  bool get hasPendingNotifications => false;

  @override
  int get unpaidOrdersCount => 0;

  @override
  int get repliedTicketsCount => 0;

  @override
  bool get isSubPermanent => false;

  @override
  int? get subRemainingDays => _subRemainingDays;

  @override
  Map<String, double> get flowData => {
        'totalFlow': _totalFlow,
        'usedUploadFlow': 5.0,
        'usedDownFlow': _usedFlow > 5.0 ? _usedFlow - 5.0 : 0.0,
        'usedFlow': _usedFlow,
        'remainFlow': _remainFlow,
        'usedPercent': _totalFlow > 0 ? (_usedFlow / _totalFlow) * 100 : 0.0,
      };

  @override
  Subscribe? get sub => Subscribe(
        planId: _plan?.id ?? 0,
        token: 'mock',
        expiredAt: _expiredAt,
        u: 5368709120,
        d: 14602888806,
        transferEnable: (_totalFlow * 1073741824).round(),
        email: 'test@example.com',
        uuid: 'uuid',
        plan: _plan,
        subscribeUrl: '',
        resetDay: _resetDay,
      );

  @override
  UserInfo? get userInfo => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockConnectionController extends ChangeNotifier
    implements ConnectionController {
  @override
  List<SingboxOutboundGroup> get groups => const [];

  @override
  String get selected => '';

  @override
  int get nodeDelay => 0;

  @override
  SingboxStatus get status => const SingboxStatus.stopped();

  @override
  List<SingboxOutboundGroupItem> get sortedOutboundItems => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHomeController extends HomeController {
  final VoidCallback? onInit;

  _MockHomeController({this.onInit});

  @override
  HomeState build() => const HomeState();

  @override
  Future<void> initHomeData() async {
    onInit?.call();
  }
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('Connection Page (连接页面) UI & Components Tests', () {
    testWidgets('ConnectionStatsBar renders all 3 columns when visible',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConnectionStatsBar(
              duration: Duration(minutes: 5, seconds: 23),
              uploadSpeed: '86 KB/s',
              downloadSpeed: '2.4 MB/s',
              isVisible: true,
            ),
          ),
        ),
      );

      // Verify column titles
      expect(find.text(t.connection.connectionDuration), findsOneWidget);
      expect(find.text(t.connection.uploadSpeed), findsOneWidget);
      expect(find.text(t.connection.downloadSpeed), findsOneWidget);

      // Verify formatted values
      expect(find.text('05:23'), findsOneWidget);
      expect(find.text('86 KB/s'), findsOneWidget);
      expect(find.text('2.4 MB/s'), findsOneWidget);

      // Verify custom vector arrows are rendered
      final customPaints = tester.widgetList<CustomPaint>(find.byType(CustomPaint));
      final arrowPainters = customPaints
          .map((cp) => cp.painter)
          .whereType<StatArrowPainter>()
          .toList();
      expect(arrowPainters.length, 2);
      expect(arrowPainters.any((p) => p.isUpload), isTrue);
      expect(arrowPainters.any((p) => !p.isUpload), isTrue);
    });

    testWidgets('HomeNodeCard renders smart choice accurately',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeNodeCard(
              selectedNode: '',
              nodeDelay: 0,
              isRunning: false,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text(t.connection.smartSelect), findsOneWidget);
      expect(find.text(t.connection.smartSelectDesc), findsOneWidget);
      expect(find.text(t.connection.smartSelectAuto), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    });

    testWidgets(
        'HomeNodeCard renders physical node with delay and signal without subtitle',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeNodeCard(
              selectedNode: '香港 · 01 IEPL',
              nodeDelay: 32,
              isRunning: true,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('香港 · 01 IEPL'), findsOneWidget);
      expect(find.text(t.connection.connected), findsNothing);
      expect(find.text('7 ms'), findsOneWidget);
    });

    testWidgets('HomeNodeCard renders timeout node with timeout text',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeNodeCard(
              selectedNode: '香港 · 02 IEPL',
              nodeDelay: 5500,
              isRunning: true,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text(t.nodes.timeout), findsOneWidget);
    });

    testWidgets('HomeNodeCard paints without gradient stops error when pressed',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeNodeCard(
              selectedNode: '',
              nodeDelay: 0,
              isRunning: false,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(HomeNodeCard)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tapped, isTrue);
    });

    testWidgets('HomeNodeCard treats auto tag as smart choice', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeNodeCard(
              selectedNode: 'Auto',
              nodeDelay: 0,
              isRunning: true,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text(t.connection.smartSelect), findsOneWidget);
      expect(find.text(t.connection.smartSelectAuto), findsOneWidget);
    });

    testWidgets('HomeSubscriptionCard renders zodiac plan, status badge, traffic and 3-column meta',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: HomeSubscriptionCard(),
              ),
            ),
          ),
        ),
      );

      // Verify Plan name & subtitle & active status badge ("订阅正常")
      expect(find.text('白羊座'), findsOneWidget);
      expect(find.text(t.connection.currentPlan), findsOneWidget);
      expect(find.text(t.connection.subscriptionActive), findsOneWidget);

      // Verify unified store-selected style NanoPlanIconCard is rendered
      final iconCardFinder = find.byType(NanoPlanIconCard);
      expect(iconCardFinder, findsOneWidget);
      final iconCard = tester.widget<NanoPlanIconCard>(iconCardFinder);
      expect(iconCard.isSelected, isTrue);
      expect(iconCard.iconChar, 'aries');

      // Verify Remaining & Used Traffic (.pa-big)
      expect(find.text('31.4'), findsOneWidget);
      expect(find.text(t.connection.gbRemaining), findsOneWidget);
      expect(find.text(t.connection.usedPrefix), findsOneWidget);
      expect(find.text('18.6'), findsOneWidget);
      expect(find.text(' / 50 GB'), findsOneWidget);

      // Verify progress bar uses remaining traffic fraction (31.4 / 50.0 = 0.628)
      final progressBar = tester.widget<PlanSparklerProgressBar>(
        find.byType(PlanSparklerProgressBar),
      );
      expect(progressBar.factor, closeTo(0.628, 0.001));
      expect(progressBar.isLow, isFalse);

      // Verify Bottom 3-column metadata (.pa-row)
      expect(find.text(t.my.trafficReset), findsOneWidget);
      expect(find.text(t.connection.resetInDays(days: 3)), findsOneWidget);
      expect(find.text(t.connection.availableDevices), findsOneWidget);
      expect(find.text(t.connection.devicesUnit(count: 4)), findsOneWidget);
      expect(find.text(t.my.expTime), findsOneWidget);
      expect(find.text('30 ${t.my.days}'), findsOneWidget);
    });

    testWidgets('HomeSubscriptionCard shows red expired badge ("订阅到期") when expired',
        (tester) async {
      final pastSeconds =
          DateTime.now().subtract(const Duration(days: 2)).millisecondsSinceEpoch ~/
              1000;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith(
              (ref) => _MockGlobalStore(expiredAt: pastSeconds, subRemainingDays: -2),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: HomeSubscriptionCard(),
            ),
          ),
        ),
      );

      expect(find.text(t.connection.subscriptionExpired), findsOneWidget);
      expect(find.text('订阅到期'), findsOneWidget);
      expect(find.text(t.connection.subscriptionActive), findsNothing);

      final expiredText = tester.widget<Text>(find.text('订阅到期'));
      expect(expiredText.style?.color, const Color(0xFFB42318));
    });

    testWidgets('HomeSubscriptionCard shows low traffic warning ("流量不足") when remaining <= 20%',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith(
              (ref) => _MockGlobalStore(
                totalFlow: 50.0,
                usedFlow: 42.0,
                remainFlow: 8.0,
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: HomeSubscriptionCard(),
            ),
          ),
        ),
      );

      expect(find.text(t.connection.trafficLow), findsOneWidget);
      expect(find.text('流量不足'), findsOneWidget);
      final lowText = tester.widget<Text>(find.text('流量不足'));
      expect(lowText.style?.color, const Color(0xFFB54708));
    });

    testWidgets('HomeSubscriptionCard renders todayReset when resetDay is 0',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore(resetDay: 0)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: HomeSubscriptionCard(),
            ),
          ),
        ),
      );

      expect(find.text(t.connection.todayReset), findsOneWidget);
    });

    testWidgets(
        'HomeSubscriptionCard displays plan name and available devices for each plan and handles unpurchased/guest',
        (tester) async {
      for (final plan in NanoPlanMeta.mockPlans) {
        final expectedDevices = NanoPlanMeta.fromPlan(plan).devices;
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('connect-${plan.id}'),
            overrides: [
              globalStoreProvider
                  .overrideWith((ref) => _MockGlobalStore(plan: plan)),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: HomeSubscriptionCard(),
              ),
            ),
          ),
        );
        expect(find.text(plan.name), findsOneWidget);
        expect(
          find.text(t.connection.devicesUnit(count: expectedDevices)),
          findsOneWidget,
        );
      }

      // Guest / not logged in should show notPurchased and '--' placeholders
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('connect-guest'),
          overrides: [
            globalStoreProvider.overrideWith(
              (ref) => _MockGlobalStore(isLogin: false, useDefaultPlan: false),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: HomeSubscriptionCard(),
            ),
          ),
        ),
      );
      expect(find.text(t.my.notPurchased), findsNWidgets(2));
      expect(find.text('--'), findsNWidgets(3));
    });

    testWidgets('NanoFaqSheet renders header, tip banner, and accordion items',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NanoFaqSheet(),
          ),
        ),
      );

      expect(find.text(t.connection.faqTitle), findsOneWidget);
      expect(find.text(t.connection.faqSubtitle), findsOneWidget);
      expect(find.text(t.connection.faqTip), findsOneWidget);
      expect(find.text('Q'), findsWidgets);
    });

    testWidgets('NanoNodesPage renders smart choice and physical nodes list',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            singboxStateProvider.overrideWith((ref) => _MockConnectionController()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoNodesPage(),
            ),
          ),
        ),
      );

      expect(find.text(t.nodes.pageTitle), findsOneWidget);
      expect(find.byType(NanoLatencyTestButton), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) =>
            w is CustomPaint && w.painter is NanoLatencyBoltPainter),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    });

    testWidgets('NanoFaqSheet renders in dialog mode with rounded corners',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NanoFaqSheet(isDialog: true),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(NanoFaqSheet),
          matching: find.byType(Container),
        ).first,
      );
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(24));
    });

    test('removeFlagEmojis correctly strips flag emojis using cached regex', () {
      expect(removeFlagEmojis('🇺🇸 United States 01'), ' United States 01');
      expect(removeFlagEmojis('🇭🇰 香港专线 - 02'), ' 香港专线 - 02');
      expect(removeFlagEmojis('🇯🇵 Tokyo - VIP'), ' Tokyo - VIP');
      expect(removeFlagEmojis('Plain text without flag'), 'Plain text without flag');
    });

    testWidgets('ConnectionStatsBar renders in inactive state when disconnected',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConnectionStatsBar(
              duration: Duration.zero,
              uploadSpeed: '0 B/s',
              downloadSpeed: '0 B/s',
              isVisible: true,
              isActive: false,
            ),
          ),
        ),
      );

      expect(find.text(t.connection.connectionDuration), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('0 B/s'), findsNWidgets(2));
    });

    testWidgets(
        'NanoHomeView adapts to standard desktop window (660px) with always-on stats',
        (tester) async {
      // Standard desktop content width: 900 launch window - 240 sidebar = 660px
      tester.view.physicalSize = const Size(660, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            singboxStateProvider
                .overrideWith((ref) => _MockConnectionController()),
            homeControllerProvider
                .overrideWith(() => _MockHomeController()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoHomeView(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // ConnectionStatsBar is visible on desktop even when disconnected
      expect(find.byType(ConnectionStatsBar), findsOneWidget);
      expect(find.text(t.connection.connectionDuration), findsOneWidget);
      expect(find.text(t.connection.notConnected), findsOneWidget);
      expect(find.byType(HomeNodeCard), findsOneWidget);
      expect(find.byType(HomeSubscriptionCard), findsOneWidget);
    });

    testWidgets(
        'NanoHomeView mobile layout adapts proportionally on tall screen (430x932) without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            singboxStateProvider
                .overrideWith((ref) => _MockConnectionController()),
            homeControllerProvider
                .overrideWith(() => _MockHomeController()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoHomeView(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(HomeNodeCard), findsOneWidget);
      expect(find.byType(HomeSubscriptionCard), findsOneWidget);

      // Verify that the cards are anchored gracefully in the lower half of the 932px screen
      // rather than cramped near the top (which caused the ~250px dead space)
      final subCardRect = tester.getRect(find.byType(HomeSubscriptionCard));
      expect(subCardRect.bottom, greaterThan(650.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'NanoHomeView mobile layout adapts safely on compact screen (375x600) without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            singboxStateProvider
                .overrideWith((ref) => _MockConnectionController()),
            homeControllerProvider
                .overrideWith(() => _MockHomeController()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoHomeView(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(HomeNodeCard), findsOneWidget);
      expect(find.byType(HomeSubscriptionCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'NanoHomeView mobile top UI matches HTML: renders FaqIconPainter, 38px gap, gradient, and transparent status bar',
        (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            singboxStateProvider
                .overrideWith((ref) => _MockConnectionController()),
            homeControllerProvider
                .overrideWith(() => _MockHomeController()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoHomeView(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 1. Verifies FaqIconPainter exists and 38px gap to power button
      final faqFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is FaqIconPainter,
      );
      expect(faqFinder, findsOneWidget);

      final buttonFinder = find.byType(VpnStateButton);
      expect(buttonFinder, findsOneWidget);

      final faqRect = tester.getRect(faqFinder);
      final btnRect = tester.getRect(buttonFinder);
      expect(btnRect.top - faqRect.bottom, closeTo(38.0, 5.0));

      // 2. Verifies AnnotatedRegion<SystemUiOverlayStyle> is configured with transparent status bar
      final overlayFinder = find.descendant(
        of: find.byType(NanoHomeView),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      );
      expect(overlayFinder, findsWidgets);
      final overlayWidget =
          tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(overlayFinder.first);
      expect(overlayWidget.value.statusBarColor, Colors.transparent);
      expect(overlayWidget.value.statusBarIconBrightness, Brightness.dark);

      // 3. Verifies Container has the 340px purple-to-white gradient matching 连接页面V20.html
      final containerFinder = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).gradient is LinearGradient,
      );
      expect(containerFinder, findsWidgets);

      final rootContainer = tester.widget<Container>(containerFinder.first);
      final decoration = rootContainer.decoration as BoxDecoration;
      final gradient = decoration.gradient as LinearGradient;

      expect(gradient.begin, Alignment.topCenter);
      expect(gradient.end, Alignment.bottomCenter);
      expect(gradient.colors, [const Color(0xFFF2EDFF), Colors.white]);
      expect(gradient.stops?.first, 0.0);
      expect(gradient.stops?.last, closeTo(340.0 / 852.0, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'HomeSubscriptionCard top-right radial glow fades to same-hue transparent without dark gray shadow',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: HomeSubscriptionCard(),
              ),
            ),
          ),
        );

        final glowFinder = find.descendant(
          of: find.byType(HomeSubscriptionCard),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).gradient is RadialGradient &&
                ((w.decoration as BoxDecoration).gradient as RadialGradient)
                        .colors
                        .first ==
                    const Color(0x269B7DF5),
          ),
        );
        expect(glowFinder, findsOneWidget);

        final glowBox = tester.widget<DecoratedBox>(glowFinder);
        final radial =
            (glowBox.decoration as BoxDecoration).gradient as RadialGradient;
        expect(radial.colors, const [Color(0x269B7DF5), Color(0x009B7DF5)]);
        expect(radial.radius, closeTo(math.sqrt1_2, 0.0001));
        expect(radial.stops, const [0.0, 0.7]);
      },
    );

    testWidgets(
      'HomeSubscriptionCard renders cleanly on narrow mobile width (320px) without overflow',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 300,
                  child: HomeSubscriptionCard(),
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('白羊座'), findsOneWidget);
        expect(find.text('订阅正常'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
        'NanoHomeView scrolls smoothly on tablet landscape / short window (1024x436) without separate clipping AppBar',
        (tester) async {
      // Dimensions matching user report: width 1024, height 436
      tester.view.physicalSize = const Size(1024, 436);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
            singboxStateProvider
                .overrideWith((ref) => _MockConnectionController()),
            homeControllerProvider
                .overrideWith(() => _MockHomeController()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: NanoHomeView(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 1. Verify TopBar FAQ button and VPN button both exist in the scroll view
      final faqFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is FaqIconPainter,
      );
      expect(faqFinder, findsOneWidget);
      expect(find.byType(VpnStateButton), findsOneWidget);

      // 2. Perform vertical scroll (drag upward by 150px)
      final scrollFinder = find.byType(SingleChildScrollView);
      expect(scrollFinder, findsOneWidget);
      await tester.drag(scrollFinder, const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 300));

      // 3. Verify no exceptions, and cards below are visible after scroll
      expect(tester.takeException(), isNull);
      expect(find.byType(HomeNodeCard), findsOneWidget);
    });

    testWidgets(
      'NanoHomeView shows top-bar NanoUpdatePill when logged out and opens NanoUpdateDialog on tap',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final updateController = ResourceController<UpdateInfo>(
          () async => UpdateInfo(
            currentVersion: '2.0.0',
            newVersion: '1.0.11',
            downloadUrl: 'https://example.com/download',
            targetUri: Uri.parse('https://example.com/download'),
            hasUpdate: true,
          ),
        );
        await updateController.refresh();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith(
                (ref) => _MockGlobalStore(isLogin: false, useDefaultPlan: false),
              ),
              singboxStateProvider.overrideWith(
                (ref) => _MockConnectionController(),
              ),
              homeControllerProvider.overrideWith(() => _MockHomeController()),
              updateControllerProvider.overrideWith((ref) => updateController),
            ],
            child: const MaterialApp(
              home: Scaffold(body: NanoHomeView()),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(NanoUpdatePill), findsOneWidget);
        expect(find.text(t.settings.support.update.newVersion), findsOneWidget);
        expect(find.text('v1.0.11'), findsOneWidget);

        await tester.tap(find.byType(NanoUpdatePill));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(find.text('v2.0.0'), findsOneWidget);
        expect(find.text('v1.0.11'), findsNWidgets(2));

        await tester.tap(find.text(t.general.cancel));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(NanoUpdateDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NanoHomeView renders NanoUpdatePill when logged in across compact mobile and wide desktop without overflow',
      (tester) async {
        addTearDown(() => tester.view.resetPhysicalSize());

        for (final size in const [
          Size(375, 600),
          Size(1024, 436),
          Size(1200, 800),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final updateController = ResourceController<UpdateInfo>(
            () async => UpdateInfo(
              currentVersion: '2.0.0',
              newVersion: '2.0.0',
              downloadUrl: 'https://example.com/download',
              targetUri: Uri.parse('https://example.com/download'),
              hasUpdate: true,
            ),
          );
          await updateController.refresh();

          await tester.pumpWidget(
            KeyedSubtree(
              key: ValueKey('update_logged_in_${size.width}x${size.height}'),
              child: ProviderScope(
                overrides: [
                  globalStoreProvider.overrideWith(
                    (ref) => _MockGlobalStore(isLogin: true),
                  ),
                  singboxStateProvider.overrideWith(
                    (ref) => _MockConnectionController(),
                  ),
                  homeControllerProvider.overrideWith(
                    () => _MockHomeController(),
                  ),
                  updateControllerProvider.overrideWith(
                    (ref) => updateController,
                  ),
                ],
                child: const MaterialApp(
                  home: Scaffold(body: NanoHomeView()),
                ),
              ),
            ),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          expect(find.byType(NanoUpdatePill), findsOneWidget);
          expect(find.text('v2.0.0'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'NanoHomeView shows non-dismissible NanoUpdateDialog on forceUpdate and keeps it open after tapping update',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const urlChannel = MethodChannel('plugins.flutter.io/url_launcher');
        final launchedUrls = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          urlChannel,
          (call) async {
            if (call.method == 'launch' || call.method == 'launchUrl') {
              final args = call.arguments as Map?;
              if (args?['url'] is String) {
                launchedUrls.add(args!['url'] as String);
              }
              return true;
            }
            if (call.method == 'canLaunch') return true;
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            urlChannel,
            null,
          ),
        );

        final updateController = ResourceController<UpdateInfo>(
          () async => UpdateInfo(
            currentVersion: '1.0.0',
            newVersion: '2.0.0',
            minVersion: '1.5.0',
            downloadUrl: 'https://example.com/pkg',
            targetUri: Uri.parse('https://apps.apple.com/app/id123'),
            hasUpdate: true,
            forceUpdate: true,
          ),
        );
        await updateController.refresh();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith(
                (ref) => _MockGlobalStore(isLogin: false, useDefaultPlan: false),
              ),
              singboxStateProvider.overrideWith(
                (ref) => _MockConnectionController(),
              ),
              homeControllerProvider.overrideWith(() => _MockHomeController()),
              updateControllerProvider.overrideWith((ref) => updateController),
            ],
            child: const MaterialApp(
              home: Scaffold(body: NanoHomeView()),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(
          find.text(t.settings.support.update.forceUpdateTitle),
          findsOneWidget,
        );
        expect(
          find.text(t.settings.support.update.forceUpdateContent),
          findsOneWidget,
        );
        expect(find.text(t.general.cancel), findsNothing);

        // Barrier tap should not dismiss force update dialog
        await tester.tapAt(const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(NanoUpdateDialog), findsOneWidget);

        // Tapping Update Now should launch URL and keep force update dialog open
        await tester.tap(find.text(t.settings.support.update.updateNow));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(launchedUrls, contains('https://apps.apple.com/app/id123'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NanoHomeView re-triggers initHomeData when sessionEpochProvider advances',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        var initCalls = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith(
                (ref) => _MockGlobalStore(isLogin: false, useDefaultPlan: false),
              ),
              singboxStateProvider.overrideWith(
                (ref) => _MockConnectionController(),
              ),
              homeControllerProvider.overrideWith(
                () => _MockHomeController(onInit: () => initCalls++),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: NanoHomeView()),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(initCalls, 1);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(NanoHomeView)),
        );
        container.read(sessionEpochProvider.notifier).advance();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(initCalls, 2);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
