import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/home/index.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/connection_stats_card.dart';
import 'package:phantom/view/nano/widgets/faq_sheet.dart';
import 'package:phantom/view/nano/widgets/home_node_card.dart';
import 'package:phantom/view/nano/widgets/home_subscription_card.dart';
import 'package:phantom/view/nano/widgets/home_subscription_effects.dart';
import 'package:phantom/view/nano/widgets/nano_notice_bell.dart';
import 'package:phantom/view/nano/widgets/nano_update_pill.dart';
import 'package:phantom/view/nano/widgets/vpn_power_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

GlobalStore _makeConnectStore({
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
}) {
  final resolvedPlan =
      plan ??
      (useDefaultPlan
          ? NanoPlanMeta.mockPlans.firstWhere((p) => p.name == '白羊座')
          : null);
  return FakeGlobalStore(
    isLogin: isLogin,
    isOfflineMode: isOfflineMode,
    subRemainingDays: subRemainingDays,
    flowData: {
      'totalFlow': totalFlow,
      'usedUploadFlow': 5.0,
      'usedDownFlow': usedFlow > 5.0 ? usedFlow - 5.0 : 0.0,
      'usedFlow': usedFlow,
      'remainFlow': remainFlow,
      'usedPercent': totalFlow > 0 ? (usedFlow / totalFlow) * 100 : 0.0,
    },
    sub: Subscribe(
      planId: resolvedPlan?.id ?? 0,
      token: 'mock',
      expiredAt: expiredAt,
      u: 5368709120,
      d: 14602888806,
      transferEnable: (totalFlow * 1073741824).round(),
      email: 'test@example.com',
      uuid: 'uuid',
      plan: resolvedPlan,
      subscribeUrl: '',
      resetDay: resetDay,
    ),
  );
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
            globalStoreProvider.overrideWith((ref) => _makeConnectStore()),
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
      expect(find.text(' GB / 50 GB'), findsOneWidget);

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
              (ref) => _makeConnectStore(expiredAt: pastSeconds, subRemainingDays: -2),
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
              (ref) => _makeConnectStore(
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
            globalStoreProvider.overrideWith((ref) => _makeConnectStore(resetDay: 0)),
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
                  .overrideWith((ref) => _makeConnectStore(plan: plan)),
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
              (ref) => _makeConnectStore(isLogin: false, useDefaultPlan: false),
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

    test('removeFlagEmojis correctly strips flag emojis using cached regex', () {
      expect(removeFlagEmojis('🇺🇸 United States 01'), ' United States 01');
      expect(removeFlagEmojis('🇭🇰 香港专线 - 02'), ' 香港专线 - 02');
      expect(removeFlagEmojis('🇯🇵 Tokyo - VIP'), ' Tokyo - VIP');
      expect(removeFlagEmojis('Plain text without flag'), 'Plain text without flag');
    });

    Future<void> pumpHomeView(
      WidgetTester tester, {
      required Size size,
      GlobalStore? store,
      ResourceController<UpdateInfo>? updateController,
      VoidCallback? onInit,
      Key? key,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        KeyedSubtree(
          key: key,
          child: ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith((ref) => store ?? _makeConnectStore()),
              singboxStateProvider.overrideWith((ref) => FakeConnectionController()),
              homeControllerProvider.overrideWith(() => _MockHomeController(onInit: onInit)),
              if (updateController != null)
                updateControllerProvider.overrideWith((ref) => updateController),
            ],
            child: const MaterialApp(
              home: Scaffold(body: NanoHomeView()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets(
        'NanoHomeView adapts across mobile and desktop viewports with vertical layout, always-on desktop stats, and no overflow',
        (tester) async {
      // 1. Standard desktop (660x600): always-on stats even when disconnected
      await pumpHomeView(tester, key: const ValueKey('home-660'), size: const Size(660, 600));
      expect(find.byType(ConnectionStatsBar), findsOneWidget);
      expect(find.text(t.connection.connectionDuration), findsOneWidget);
      expect(find.text(t.connection.notConnected), findsOneWidget);
      expect(find.byType(HomeNodeCard), findsOneWidget);
      expect(find.byType(HomeSubscriptionCard), findsOneWidget);

      // 2. Tall mobile (430x932): cards anchored proportionally in lower half
      await pumpHomeView(tester, key: const ValueKey('home-430'), size: const Size(430, 932));
      expect(tester.getRect(find.byType(HomeSubscriptionCard)).bottom, greaterThan(650.0));
      expect(tester.takeException(), isNull);

      // 3. Compact mobile (375x600): no overflow
      await pumpHomeView(tester, key: const ValueKey('home-375'), size: const Size(375, 600));
      expect(find.byType(HomeNodeCard), findsOneWidget);
      expect(find.byType(HomeSubscriptionCard), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 4. Wide desktop (1280x900): vertical top-to-bottom layout & top-right FAQ button
      await pumpHomeView(tester, key: const ValueKey('home-1280'), size: const Size(1280, 900));
      final faqRect = tester.getRect(find.byType(NanoFaqButton));
      final buttonRect = tester.getRect(find.byType(VpnStateButton));
      final statsRect = tester.getRect(find.byType(ConnectionStatsBar));
      final nodeRect = tester.getRect(find.byType(HomeNodeCard));
      final subRect = tester.getRect(find.byType(HomeSubscriptionCard));
      expect(faqRect.right, closeTo(1280.0 - 16.0, 0.5));
      expect(faqRect.left, greaterThan(nodeRect.right));
      expect(buttonRect.bottom, lessThan(statsRect.top));
      expect(statsRect.bottom, lessThan(nodeRect.top));
      expect(nodeRect.bottom, lessThan(subRect.top));
      expect(tester.takeException(), isNull);

      // 5. Default desktop heights (768x604, 720x509, 860x660): fits without vertical scroll
      for (final size in const [Size(768, 604), Size(720, 509), Size(860, 660)]) {
        await pumpHomeView(
          tester,
          key: ValueKey('desktop_fit_${size.width}x${size.height}'),
          size: size,
        );
        expect(
          tester.getRect(find.byType(HomeSubscriptionCard)).bottom,
          lessThanOrEqualTo(size.height),
          reason: 'Subscription card should fit within ${size.height}px height',
        );
        expect(tester.takeException(), isNull);
      }

      // 6. Minimum desktop window content area (560x460 for 800x500 window): no overflow
      await pumpHomeView(
        tester,
        key: const ValueKey('home-560x460'),
        size: const Size(560, 460),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'NanoHomeView scrolls smoothly on tablet landscape / short window (1024x436) without separate clipping AppBar',
        (tester) async {
      await pumpHomeView(tester, size: const Size(1024, 436));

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

        await pumpHomeView(
          tester,
          size: const Size(393, 852),
          store: _makeConnectStore(isLogin: false, useDefaultPlan: false),
          updateController: updateController,
        );

        expect(find.byType(NanoUpdatePill), findsOneWidget);
        expect(find.text(t.settings.support.update.newVersion), findsOneWidget);
        expect(find.text('v1.0.11'), findsOneWidget);

        await tester.tap(find.byType(NanoUpdatePill));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NanoHomeView shows non-dismissible NanoUpdateDialog on forceUpdate and keeps it open after tapping update',
      (tester) async {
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

        await pumpHomeView(
          tester,
          size: const Size(393, 852),
          store: _makeConnectStore(isLogin: false, useDefaultPlan: false),
          updateController: updateController,
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(NanoUpdateDialog), findsOneWidget);
        expect(find.text(t.settings.support.update.forceUpdateTitle), findsOneWidget);
        expect(find.text(t.settings.support.update.forceUpdateContent), findsOneWidget);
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
        var initCalls = 0;
        await pumpHomeView(
          tester,
          size: const Size(393, 852),
          store: _makeConnectStore(isLogin: false, useDefaultPlan: false),
          onInit: () => initCalls++,
        );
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

    testWidgets(
      'NanoHomeView aligns NanoNoticeBell to top-left (16px from sidebar) and NanoFaqButton to top-right inside desktop shell',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              globalStoreProvider.overrideWith(
                (ref) => FakeGlobalStore(isLogin: true, unpaidOrdersCount: 1),
              ),
              singboxStateProvider.overrideWith((ref) => FakeConnectionController()),
              homeControllerProvider.overrideWith(() => _MockHomeController()),
            ],
            child: const MaterialApp(
              home: NanoResponsiveLayout(
                selectedIndex: 1,
                child: NanoHomeView(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final bellRect = tester.getRect(find.byType(NanoNoticeBell));
        final faqRect = tester.getRect(find.byType(NanoFaqButton));
        final nodeRect = tester.getRect(find.byType(HomeNodeCard));

        expect(bellRect.left, closeTo(240.0 + 16.0, 0.5));
        expect(bellRect.right, lessThan(nodeRect.left));
        expect(faqRect.right, closeTo(1280.0 - 16.0, 0.5));
        expect(faqRect.left, greaterThan(nodeRect.right));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
