import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/splash.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';

class _FakeBootstrapController extends StateController<BootstrapState>
    implements BootstrapController {
  final bool canOffline;
  final Object? offlineError;

  _FakeBootstrapController({this.canOffline = true, this.offlineError})
      : super(
          BootstrapState(
            error: 'fake_error',
            canEnterOffline: canOffline,
          ),
        );

  @override
  Future<BootstrapDestination> start(String language, {bool retry = false}) async {
    state = BootstrapState(
      error: 'fake_error',
      canEnterOffline: canOffline,
    );
    throw Exception('net err');
  }

  @override
  void enterOfflineMode() {
    if (offlineError != null) {
      throw offlineError!;
    }
  }

  @override
  Future<void> finishOnboarding() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockGlobalStore extends ChangeNotifier implements GlobalStore {
  final String _chatUrl;

  _MockGlobalStore({String chatUrl = ''}) : _chatUrl = chatUrl;

  @override
  String get chatUrl => _chatUrl;

  @override
  Uri get customerServiceUri => Uri.parse('https://example.com');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeI18nManager extends ChangeNotifier implements I18nManager {
  @override
  String get currentLanguageCode => 'zh_CN';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  testWidgets('NanoSplashPage displays localized network error and equal-sized buttons', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith((ref) => _FakeBootstrapController(canOffline: true)),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: const MaterialApp(
          home: NanoSplashPage(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    // Verify error text
    expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);

    // Verify buttons
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('离线模式'), findsOneWidget);

    // Verify equal size of both buttons
    final retryFinder = find.ancestor(
      of: find.text('重试'),
      matching: find.byType(Container),
    ).first;
    final offlineFinder = find.ancestor(
      of: find.text('离线模式'),
      matching: find.byType(Container),
    ).first;

    final retrySize = tester.getSize(retryFinder);
    final offlineSize = tester.getSize(offlineFinder);

    expect(retrySize.width, equals(136.0));
    expect(retrySize.height, equals(44.0));
    expect(offlineSize.width, equals(136.0));
    expect(offlineSize.height, equals(44.0));
  });

  testWidgets('NanoSplashPage displays single centered retry button when offline mode is disabled', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith((ref) => _FakeBootstrapController(canOffline: false)),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: const MaterialApp(
          home: NanoSplashPage(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(find.text('初始化失败:请检查您的网络'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('离线模式'), findsNothing);

    final retryFinder = find.ancestor(
      of: find.text('重试'),
      matching: find.byType(Container),
    ).first;

    final retrySize = tester.getSize(retryFinder);
    expect(retrySize.width, equals(144.0));
    expect(retrySize.height, equals(44.0));
  });

  testWidgets('NanoSplashPage configures transparent dark-icon status bar, full-bleed background, and light purple support FAB', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith((ref) => _FakeBootstrapController(canOffline: true)),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore(chatUrl: 'https://support.example.com')),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 47, bottom: 34),
            ),
            child: NanoSplashPage(),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    // Verify SystemUiOverlayStyle on AnnotatedRegion
    final annotatedFinder = find.descendant(
      of: find.byType(NanoSplashPage),
      matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    expect(annotatedFinder, findsOneWidget);
    final annotated = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(annotatedFinder);
    expect(annotated.value.statusBarColor, equals(Colors.transparent));
    expect(annotated.value.statusBarIconBrightness, equals(Brightness.dark));
    expect(annotated.value.statusBarBrightness, equals(Brightness.light));

    // Verify no AppBar clips the background Stack and help button respects top SafeArea
    expect(find.byType(AppBar), findsNothing);
    final helpButtonFinder = find.byIcon(Icons.help_outline_rounded);
    expect(helpButtonFinder, findsOneWidget);
    expect(tester.getTopLeft(helpButtonFinder).dy, greaterThanOrEqualTo(47.0));

    // Verify customer service FAB uses the lighter NanoColors.storeBtn1 purple
    final fabFinder = find.byType(FloatingActionButton);
    expect(fabFinder, findsOneWidget);
    final fab = tester.widget<FloatingActionButton>(fabFinder);
    expect(fab.backgroundColor, equals(NanoColors.storeBtn1));
  });

  testWidgets('NanoSplashPage offline mode failure shows unified NanoStatusAlertDialog', (tester) async {
    final prevBrand = BrandConfig.current;
    BrandConfig.current = BrandConfig.nano;
    addTearDown(() => BrandConfig.current = prevBrand);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapControllerProvider.overrideWith(
            (ref) => _FakeBootstrapController(
              canOffline: true,
              offlineError: const OperationException(
                FailureKind.offlineConfigMissing,
              ),
            ),
          ),
          globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          i18nManagerProvider.overrideWith((ref) => _FakeI18nManager()),
        ],
        child: MaterialApp(
          theme: NanoTheme.light(),
          home: const NanoSplashPage(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    await tester.tap(find.text(t.splash.offlineMode));
    await tester.pumpAndSettle();

    expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
    expect(find.byType(NanoHaloIcon), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(t.general.error), findsOneWidget);
    expect(find.text(t.proxies.offlineConfigEmpty), findsOneWidget);

    await tester.tap(find.text(t.general.confirm));
    await tester.pumpAndSettle();

    expect(find.byType(NanoStatusAlertDialog), findsNothing);
  });
}
