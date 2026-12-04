import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/tray.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/view/phantom/pages/auth/reset.dart';
import 'package:phantom/view/phantom/pages/home/nodes.dart';
import 'package:phantom/view/phantom/pages/home/question/index.dart';
import 'package:phantom/view/phantom/pages/more/features/apply_agent.dart';
import 'package:phantom/view/phantom/pages/my/change_pwd.dart';
import 'package:phantom/view/phantom/pages/my/invite/index.dart';
import 'package:phantom/view/phantom/pages/my/order.dart';
import 'package:phantom/view/phantom/pages/my/settings/index.dart';
import 'package:phantom/view/phantom/pages/my/ticket/index.dart';
import 'package:phantom/view/phantom/pages/daily_checkin/index.dart';
import 'package:phantom/view/phantom/pages/more/index.dart';
import 'package:phantom/view/phantom/pages/store/create_order.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/state/providers.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/view/phantom/pages/auth/login.dart';
import 'package:phantom/view/phantom/pages/auth/register.dart';
import 'package:phantom/view/phantom/pages/home/index.dart';
import 'package:phantom/view/phantom/pages/store/index.dart';
import 'package:phantom/view/phantom/pages/my/index.dart';
import 'package:phantom/view/phantom/layout/responsive_layout.dart';
import 'package:phantom/view/shared/widgets/app_scroll_behavior.dart';
import 'package:phantom/view/shared/widgets/app_ticker_lifecycle_gate.dart';
import 'package:phantom/view/shared/widgets/custom_title_bar.dart';
import 'package:phantom/view/phantom/routes.dart';
import 'package:phantom/view/shared/widgets/fade_transition_page.dart';
import 'package:phantom/view/phantom/pages/splash.dart';
import 'package:phantom/view/phantom/pages/onboarding.dart';
import 'dart:async';
import 'package:phantom/state/session.dart';
import 'package:phantom/state/connection.dart' as connection;
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'dart:io';
import 'package:phantom/utils/platform_utils.dart';

class PhantomApp extends ConsumerStatefulWidget {
  const PhantomApp({super.key});

  @override
  ConsumerState<PhantomApp> createState() => _PhantomAppState();
}

final navigatorKey = GlobalKey<NavigatorState>();
final appShellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'app shell');

class _PhantomAppState extends ConsumerState<PhantomApp> {
  late final GoRouter _router;
  ProviderSubscription<SessionState>? _sessionSubscription;
  ProviderSubscription<connection.ConnectionSnapshot>? _connectionSubscription;
  int _lastShellIndex = 1;

  @override
  void initState() {
    super.initState();
    _router = _createRouter();
    _sessionSubscription = ref.listenManual(
      sessionControllerProvider.select((controller) => controller.state),
      (previous, next) {
        if (!mounted ||
            next.expiredRevision == previous?.expiredRevision ||
            next.expiration == null) {
          return;
        }
        _router.go('/auth/login');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentContext = navigatorKey.currentContext;
          if (currentContext != null && currentContext.mounted) {
            ScaffoldMessenger.of(currentContext).showSnackBar(
              SnackBar(content: Text(describeError(next.expiration))),
            );
          }
        });
      },
    );
    _connectionSubscription = ref.listenManual(
      singboxStateProvider.select((controller) => controller.state),
      (previous, next) {
        if (next.failure == null ||
            identical(previous?.failure, next.failure)) {
          return;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentContext = navigatorKey.currentContext;
          if (mounted && currentContext != null && currentContext.mounted) {
            showErrorDialog(currentContext, error: next.failure);
          }
        });
      },
    );
    final connection = ref.read(singboxStateProvider);
    TrayService().setSb(connection);
    unawaited(
      connection.initService().catchError((Object error) {
        debugPrint('Connection initialization failed: $error');
      }),
    );
  }

  @override
  void dispose() {
    _sessionSubscription?.close();
    _connectionSubscription?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i18nManager = ref.watch(i18nManagerProvider);
    final themeMode = ref.watch(
      themeModeControllerProvider.select((c) => c.state),
    );
    return I18nProvider(
      notifier: i18nManager,
      child: MaterialApp.router(
        title: BrandConfig.appName,
        scrollBehavior: const AppScrollBehavior(),
        locale: i18nManager.flutterLocale,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: AppLocaleUtils.supportedLocales,
        themeMode: themeMode,
        theme: ThemeData(
          fontFamily: 'MiSans',
          fontFamilyFallback: const [
            'PingFangSC-Regular',
            'Robot',
            'Noto Sans SC',
            'Droid Sans Fallback',
            'Microsoft YaHei',
          ],
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          extensions: const [PhantomTokens()],
        ),
        darkTheme: ThemeData(
          fontFamily: 'MiSans',
          fontFamilyFallback: const [
            'PingFangSC-Regular',
            'Robot',
            'Noto Sans SC',
            'Droid Sans Fallback',
            'Microsoft YaHei',
          ],
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
          extensions: const [PhantomTokens()],
        ),
        builder: (context, child) {
          if (child == null) {
            throw ('No child in .router constructor builder');
          }

          // 在桌面平台上添加自定义标题栏
          final content = PlatformUtils.isDesktop
              ? Column(
                  children: [
                    CustomTitleBar(
                      title: BrandConfig.appName,
                      centerTitle: Platform.isMacOS, // macOS下居中，其他左对齐
                    ),
                    Expanded(child: child),
                  ],
                )
              : child;

          return AppTickerLifecycleGate(child: content);
        },
        routerConfig: _router,
      ),
    );
  }

  GoRouter _createRouter() {
    return GoRouter(
      debugLogDiagnostics: true,
      navigatorKey: navigatorKey,
      // 将初始路由设置为启动页面
      initialLocation: '/',
      redirect: (context, state) {
        final store = ref.read(globalStoreProvider);
        final loc = state.matchedLocation;
        if (store.isOfflineMode) {
          if (loc != '/' && loc != '/home' && loc != '/nodes') {
            return '/home';
          }
        }
        if (store.isLogin && loc.startsWith('/auth')) {
          return '/home';
        }
        return null;
      },

      routes: [
        // 启动页面路由
        GoRoute(
          path: '/',
          pageBuilder: (context, state) =>
              FadeTransitionPage(key: state.pageKey, child: const SplashPage()),
        ),

        // 引导页面路由
        GoRoute(
          path: '/onboarding',
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const OnboardingPage(),
          ),
        ),

        // auth
        ShellRoute(
          navigatorKey: GlobalKey<NavigatorState>(debugLabel: 'auth'),
          builder: (context, state, child) {
            return Scaffold(body: child);
          },
          routes: [
            GoRoute(
              path: '/auth/login',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const LoginPage(),
              ),
            ),
            GoRoute(
              path: '/auth/register',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const RegisterPage(),
              ),
            ),
            GoRoute(
              path: '/auth/reset',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const ResetPage(),
              ),
            ),
          ],
        ),

        // 二级页面路由（通过 parentNavigatorKey: navigatorKey 压在 ShellRoute 之上，自动覆盖底部导航栏）
        GoRoute(
          path: '/nodes',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) =>
              FadeTransitionPage(key: state.pageKey, child: const NodesPage()),
        ),
        GoRoute(
          path: '/questions',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const QuestionsPage(),
          ),
        ),
        GoRoute(
          path: '/order',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) =>
              FadeTransitionPage(key: state.pageKey, child: const MyOrder()),
        ),
        GoRoute(
          path: '/ticket',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const TicketListPage(),
          ),
        ),
        GoRoute(
          path: '/apply-agent',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const ApplyAgentPage(),
          ),
        ),
        GoRoute(
          path: '/change-pwd',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) =>
              FadeTransitionPage(key: state.pageKey, child: const ChangePwd()),
        ),
        GoRoute(
          path: '/create-order',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: state.extra is Plan
                ? CreateOrder(plan: state.extra as Plan)
                : const StorePage(),
          ),
        ),
        GoRoute(
          path: '/account/invite',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) =>
              FadeTransitionPage(key: state.pageKey, child: const InvitePage()),
        ),
        GoRoute(
          path: '/account/daily-checkIn',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const DailyCheckinPage(),
          ),
        ),
        GoRoute(
          path: '/account/settings',
          parentNavigatorKey: navigatorKey,
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const SettingsPage(),
          ),
        ),

        // main
        ShellRoute(
          navigatorKey: appShellNavigatorKey,
          builder: (context, state, child) {
            final matchedIndex = paths.keys.cast<int?>().firstWhere(
              (k) => paths[k] == state.uri.path,
              orElse: () => null,
            );
            if (matchedIndex != null) {
              _lastShellIndex = matchedIndex;
            }
            return _AppShell(selectedIndex: _lastShellIndex, child: child);
          },
          routes: [
            GoRoute(
              path: paths[1]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const HomeView(),
              ),
            ),
            GoRoute(
              path: paths[0]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const StorePage(),
              ),
            ),
            GoRoute(
              path: paths[2]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const MyInfoPage(),
              ),
            ),
            GoRoute(
              path: paths[3]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const LoginPage(),
              ),
            ),
            GoRoute(
              path: paths[4]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const RegisterPage(),
              ),
            ),
            GoRoute(
              path: paths[5]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const ResetPage(),
              ),
            ),
            GoRoute(
              path: paths[8]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const SettingsPage(),
              ),
            ),
            GoRoute(
              path: paths[9]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const InvitePage(),
              ),
            ),
            GoRoute(
              path: paths[10]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const DailyCheckinPage(),
              ),
            ),
            GoRoute(
              path: paths[11]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const MorePage(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AppShell extends ConsumerWidget {
  const _AppShell({required this.selectedIndex, required this.child});

  final int selectedIndex;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(globalStoreProvider);
    return ResponsiveLayout(
      selectedIndex: selectedIndex,
      disableNav: store.isOfflineMode,
      child: child,
    );
  }
}
