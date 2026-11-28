import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/lan_ip_service.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/settings.dart';
import 'package:phantom/view/nano/pages/my/settings.dart';
import 'package:phantom/view/shared/pages/lan_share/lan_share_colors.dart';
import 'package:phantom/view/shared/pages/lan_share/lan_share_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePreferences implements Preferences {
  final Map<String, Object> _store = {};

  @override
  Future<void> write<T>(String key, T value) async {
    if (value != null) _store[key] = value as Object;
  }

  @override
  Future<void> remove(String key) async {
    _store.remove(key);
  }

  @override
  T read<T>(String key, T fallback) => _store[key] as T? ?? fallback;
}

class _MockConnectionController extends ChangeNotifier
    implements ConnectionController {
  @override
  bool get isRestarting => false;

  @override
  SingboxStatus get status => const SingboxStatus.stopped();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _TestBrandConfig extends AppBrandConfig {
  const _TestBrandConfig();

  @override
  String get appName => 'TestNet';

  @override
  int get defaultListenPort => 55667;

  @override
  String get defaultChatUrl => '';

  @override
  List<String> get retryServiceUrls => const [];

  @override
  List<String> get serviceUrls => const [];

  @override
  String get telegramChannelUrl => '';

  @override
  String get aesIv => '';

  @override
  String get aesKey => '';
}

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  @override
  bool get isLogin => true;

  @override
  AppDeviceInfo? get curPackage => const AppDeviceInfo(
        version: '1.0.0',
        os: 'macos',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _TestI18nManager extends ChangeNotifier implements I18nManager {
  @override
  AppLocale get currentLocale => AppLocale.zhCn;

  @override
  String get currentLanguageCode => 'zh';

  @override
  String get currentLanguageName => '中文 (中国)';

  @override
  List<AppLocale> get supportedLocales => [AppLocale.zhCn, AppLocale.en];

  @override
  String languageName(String a) => '中文 (中国)';

  @override
  Future<void> changeLanguage(AppLocale locale) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (message) async {
      return null;
    });
  });

  Widget buildSubject({
    int listenPort = 55667,
    String lanIp = '192.168.1.88',
    List<LanCandidate>? candidates,
    AppBrandConfig brand = const _TestBrandConfig(),
  }) {
    final prefs = _FakePreferences();
    prefs.write('listenPort', listenPort);

    final controller = SettingsController(
      prefs,
      restart: () async {},
      tunSupported: true,
    );

    return TranslationProvider(
      child: ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          brandConfigProvider.overrideWithValue(brand),
          settingsControllerProvider.overrideWith((ref) => controller),
          lanIpProvider.overrideWith((ref) async => lanIp),
          lanCandidatesProvider
              .overrideWith((ref) async => candidates ?? const []),
          singboxStateProvider.overrideWith((ref) => _MockConnectionController()),
          globalStoreProvider.overrideWith((ref) => _FakeGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _TestI18nManager()),
          deviceInfoProvider.overrideWithValue(
            () async => const AppDeviceInfo(version: '1.0.0', os: 'macos'),
          ),
        ],
        child: const MaterialApp(
          home: LanSharePage(),
        ),
      ),
    );
  }

  group('LanSharePage', () {
    testWidgets('renders all main elements with dynamic port, IP and appName',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject(
        listenPort: 55667,
        lanIp: '192.168.1.88',
      ));
      // Note: _StatusPulseDot uses indefinite repeat(), pump a fixed duration instead of pumpAndSettle
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 1. Badge & Title
      expect(find.text(t.settings.connection.lanShare.defaultEnabled), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.title), findsOneWidget);

      // 2. Dynamic lead text with appName
      expect(find.textContaining('TestNet'), findsWidgets);

      // 3. Features
      expect(find.text(t.settings.connection.lanShare.featMultiDeviceTitle), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.featNoTunTitle), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.featCompatibleTitle), findsOneWidget);

      // 4. Panel with dynamic IP and port
      expect(find.text(t.settings.connection.lanShare.connInfoTitle), findsOneWidget);
      expect(find.textContaining('127.0.0.1'), findsWidgets);
      expect(find.textContaining('192.168.1.88'), findsWidgets);
      expect(find.textContaining('55667'), findsWidgets);

      // 5. Apps & Steps
      expect(find.text('Telegram'), findsOneWidget);
      expect(find.text('Codex'), findsOneWidget);
      expect(find.text('ChatGPT'), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.step1Title), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.step2Title), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.step3Title), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.note), findsOneWidget);
    });

    testWidgets('switches between HTTP and SOCKS5 tabs dynamically',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Default is HTTP
      expect(find.textContaining('http://'), findsWidgets);

      // Switch to SOCKS5
      await tester.tap(find.text('SOCKS5'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('socks5://'), findsWidgets);

      // Switch back to HTTP
      await tester.tap(find.text('HTTP'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('http://'), findsWidgets);
    });

    testWidgets('tapping copy button updates text to copied and shows toast',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final copyButtons = find.text(t.settings.connection.lanShare.copy);
      expect(copyButtons, findsNWidgets(2));

      await tester.tap(copyButtons.first);
      await tester.pump(const Duration(milliseconds: 100));

      // Button reflects copied state
      expect(find.text(t.settings.connection.lanShare.copied), findsOneWidget);
      expect(find.text(t.settings.connection.lanShare.copiedToast), findsOneWidget);
    });

    testWidgets('NanoSettingsPage contains LAN Share tile and opens LanSharePage',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final prefs = _FakePreferences();
      final controller = SettingsController(
        prefs,
        restart: () async {},
        tunSupported: true,
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(prefs),
              settingsControllerProvider.overrideWith((ref) => controller),
              lanIpProvider.overrideWith((ref) async => '192.168.1.88'),
              singboxStateProvider.overrideWith((ref) => _MockConnectionController()),
              globalStoreProvider.overrideWith((ref) => _FakeGlobalStore()),
              i18nManagerProvider.overrideWith((ref) => _TestI18nManager()),
              deviceInfoProvider.overrideWithValue(
                () async => const AppDeviceInfo(version: '1.0.0', os: 'macos'),
              ),
            ],
            child: const MaterialApp(
              home: NanoSettingsPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lanShareTile = find.text(t.settings.connection.lanShare.title);
      expect(lanShareTile, findsOneWidget);

      await tester.tap(lanShareTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LanSharePage), findsOneWidget);
    });

    testWidgets('tapping refresh button shows IP refreshed toast',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject(
        lanIp: '172.20.10.5',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final refreshBtn = find.byIcon(Icons.refresh_rounded);
      expect(refreshBtn, findsOneWidget);

      await tester.tap(refreshBtn);
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text(t.settings.connection.lanShare.ipRefreshed),
        findsOneWidget,
      );
    });

    testWidgets('displays interface switcher pills when multiple candidates exist',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final candidates = [
        const LanCandidate(
          ip: '172.20.10.5',
          interfaceName: 'en0',
          type: LanInterfaceType.wifi,
          priority: 100,
        ),
        const LanCandidate(
          ip: '172.20.10.1',
          interfaceName: 'bridge100',
          type: LanInterfaceType.hotspot,
          priority: 60,
        ),
      ];

      await tester.pumpWidget(buildSubject(
        lanIp: '172.20.10.5',
        candidates: candidates,
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Should display both candidates in switcher pills
      expect(find.textContaining('Wi-Fi (en0)'), findsOneWidget);
      expect(find.textContaining('(bridge100)'), findsOneWidget);
    });

    testWidgets('animated status dot renders and respects disableAnimations',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Normal mode: advances animation frames cleanly
      await tester.pumpWidget(buildSubject());
      await tester.pump();
      final statusBadge = find.ancestor(
        of: find.text(t.settings.connection.lanShare.defaultEnabled),
        matching: find.byType(Row),
      );
      final dotPaint = find.descendant(
        of: statusBadge.first,
        matching: find.byType(CustomPaint),
      );
      expect(dotPaint, findsOneWidget);
      expect(tester.widget<CustomPaint>(dotPaint).size, const Size(18, 18));

      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 550));

      // Reduced motion mode: stops repeating so pumpAndSettle completes
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: buildSubject(),
        ),
      );
      await tester.pumpAndSettle();
      expect(dotPaint, findsOneWidget);
    });

    testWidgets('address text including protocol, host and port uses light purple',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject(
        listenPort: 55667,
        lanIp: '192.168.1.88',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      const expectedColor = Color(0xFF6448D4);
      expect(const LanShareColors(isDark: false).addressText, expectedColor);

      final addressWidgets =
          tester.widgetList<SelectableText>(find.byType(SelectableText)).toList();
      expect(addressWidgets, hasLength(2));

      for (final widget in addressWidgets) {
        expect(widget.data, isNotNull);
        expect(widget.textSpan, isNull);
        expect(widget.style?.color, expectedColor);
      }
    });

    testWidgets('uses horizontal split layout at PC default width (660x630)',
        (tester) async {
      tester.view.physicalSize = const Size(660, 630);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final candidates = [
        const LanCandidate(
          ip: '192.168.1.88',
          interfaceName: 'en0',
          type: LanInterfaceType.wifi,
          priority: 100,
        ),
        const LanCandidate(
          ip: '172.20.10.1',
          interfaceName: 'bridge100',
          type: LanInterfaceType.hotspot,
          priority: 60,
        ),
      ];

      await tester.pumpWidget(buildSubject(
        listenPort: 55667,
        lanIp: '192.168.1.88',
        candidates: candidates,
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Three features arranged horizontally
      final feat1 =
          tester.getRect(find.text(t.settings.connection.lanShare.featMultiDeviceTitle));
      final feat2 =
          tester.getRect(find.text(t.settings.connection.lanShare.featNoTunTitle));
      final feat3 =
          tester.getRect(find.text(t.settings.connection.lanShare.featCompatibleTitle));
      expect(feat1.left, lessThan(feat2.left));
      expect(feat2.left, lessThan(feat3.left));

      // Connection panel on the left, usage steps on the right
      final connRect =
          tester.getRect(find.text(t.settings.connection.lanShare.connInfoTitle));
      final stepsRect =
          tester.getRect(find.text(t.settings.connection.lanShare.usageTitle));
      expect(connRect.left, lessThan(stepsRect.left));

      // Protocol switch works in compact PC split mode
      await tester.tap(find.text('SOCKS5'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('socks5://'), findsWidgets);

      // Resizing across the 640px breakpoint preserves selected protocol
      tester.view.physicalSize = const Size(500, 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('socks5://'), findsWidgets);
    });

    testWidgets('falls back to vertical single-column layout on narrow screens (400x800)',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final featRect =
          tester.getRect(find.text(t.settings.connection.lanShare.featMultiDeviceTitle));
      final connRect =
          tester.getRect(find.text(t.settings.connection.lanShare.connInfoTitle));
      expect(featRect.top, lessThan(connRect.top));

      // Usage steps sit further down the vertical ListView below the fold
      await tester.scrollUntilVisible(
        find.text(t.settings.connection.lanShare.usageTitle),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(t.settings.connection.lanShare.usageTitle), findsOneWidget);
    });

    testWidgets('constrains max width to 1000 and shows inline back button on wide PC (1200x900)',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [
              preferencesProvider.overrideWithValue(_FakePreferences()),
              brandConfigProvider.overrideWithValue(const _TestBrandConfig()),
              settingsControllerProvider.overrideWith((ref) => SettingsController(
                    _FakePreferences(),
                    restart: () async {},
                    tunSupported: true,
                  )),
              lanIpProvider.overrideWith((ref) async => '192.168.1.88'),
              lanCandidatesProvider.overrideWith((ref) async => const []),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const LanSharePage()),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
      final scrollBox = tester.getRect(find.byType(SingleChildScrollView));
      expect(scrollBox.width, lessThanOrEqualTo(1000));
    });
  });
}
