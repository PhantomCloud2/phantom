import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:phantom/core/localization/translations.dart';
import 'package:phantom/services/tray.dart';
import 'package:phantom/view/auth/reset.dart';
import 'package:phantom/view/page/my/invite/index.dart';
import 'package:phantom/view/page/my/settings/index.dart';
import 'package:phantom/view/page/daily_checkin/index.dart';
import 'package:phantom/view/page/more/index.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/store/providers.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/store/i18n.dart';
import 'package:phantom/view/auth/login.dart';
import 'package:phantom/view/auth/register.dart';
import 'package:phantom/view/page/home/index.dart';
import 'package:phantom/view/page/store/index.dart';
import 'package:phantom/view/page/my/index.dart';
import 'package:phantom/view/widget/responsive_layout.dart';
import 'package:phantom/view/widget/custom_title_bar.dart';
import 'package:phantom/data/route.dart';
import 'package:phantom/view/widget/fade_transition_page.dart';
import 'package:phantom/view/page/splash.dart';
import 'package:phantom/view/page/onboarding.dart';
import 'dart:io';

class UwU extends ConsumerWidget {
  const UwU({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PhantomApp();
  }
}

class PhantomApp extends ConsumerStatefulWidget {
  const PhantomApp({super.key});

  @override
  ConsumerState<PhantomApp> createState() => _PhantomAppState();
}

final navigatorKey = GlobalKey<NavigatorState>();
final appShellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'app shell');

class _PhantomAppState extends ConsumerState<PhantomApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = _createRouter();
  }

  @override
  Widget build(BuildContext context) {
    final i18nManager = ref.watch(i18nManagerProvider);
    final sb = ref.read(singboxStateProvider);

    TrayService().setSb(sb);
    return I18nProvider(
      notifier: i18nManager,
      child: MaterialApp.router(
        title: 'Phantom',
        locale: i18nManager.flutterLocale,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: AppLocaleUtils.supportedLocales,
        themeMode: ThemeMode.system,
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
          useMaterial3: true,
        ),
        builder: (context, child) {
          if (child == null) {
            throw ('No child in .router constructor builder');
          }

          // 在桌面平台上添加自定义标题栏
          if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
            return Column(
              children: [
                CustomTitleBar(
                  title: 'Phantom',
                  centerTitle: Platform.isMacOS, // macOS下居中，其他左对齐
                ),
                Expanded(child: child),
              ],
            );
          }

          return child;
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
        if (store.isOfflineMode) {
          final loc = state.matchedLocation;
          if (loc != '/' && loc != '/home') {
            return '/home';
          }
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

        // main
        ShellRoute(
          navigatorKey: appShellNavigatorKey,
          builder: (context, state, child) {
            return _AppShell(
              selectedIndex: paths.keys.firstWhere(
                (k) => paths[k] == state.uri.path,
              ),
              child: child,
            );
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
      showBottomNav: store.showBottomNav,
      disableNav: store.isOfflineMode,
      child: child,
    );
  }
}
