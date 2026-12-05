import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/services/tray.dart';
import 'package:phantom/state/connection.dart' as connection;
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/session.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/home/index.dart';
import 'package:phantom/view/nano/pages/home/nodes.dart';
import 'package:phantom/view/nano/routes.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/nano/pages/auth/login.dart';
import 'package:phantom/view/nano/pages/auth/register.dart';
import 'package:phantom/view/nano/pages/auth/reset.dart';
import 'package:phantom/view/nano/pages/daily_checkin/index.dart';
import 'package:phantom/view/nano/pages/my/change_pwd.dart';
import 'package:phantom/view/nano/pages/my/index.dart';
import 'package:phantom/view/nano/pages/my/invite/index.dart';
import 'package:phantom/view/nano/pages/my/order.dart';
import 'package:phantom/view/nano/pages/my/settings.dart';
import 'package:phantom/view/shared/pages/lan_share/lan_share_page.dart';
import 'package:phantom/view/nano/pages/my/ticket/index.dart';
import 'package:phantom/view/nano/pages/store/create_order.dart';
import 'package:phantom/view/nano/pages/store/index.dart';
import 'package:phantom/view/nano/pages/home/question.dart';
import 'package:phantom/view/nano/pages/more/apply_agent.dart';
import 'package:phantom/view/nano/pages/onboarding.dart';
import 'package:phantom/view/nano/pages/splash.dart';
import 'package:phantom/view/nano/pages/more/index.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/hero_backgrounds.dart';
import 'package:phantom/view/shared/widgets/app_scroll_behavior.dart';
import 'package:phantom/view/shared/widgets/app_ticker_lifecycle_gate.dart';
import 'package:phantom/view/shared/widgets/custom_title_bar.dart';
import 'package:phantom/view/shared/widgets/fade_transition_page.dart';

final nanoNavigatorKey = GlobalKey<NavigatorState>();
final nanoAppShellNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'nano app shell');

/// Nano 品牌的独立应用根组件（紫白全新视觉套系）
class NanoApp extends ConsumerStatefulWidget {
  @visibleForTesting
  final ImageProvider? desktopBackgroundImageOverride;

  const NanoApp({
    super.key,
    this.desktopBackgroundImageOverride,
  });

  @override
  ConsumerState<NanoApp> createState() => _NanoAppState();
}

class _NanoAppState extends ConsumerState<NanoApp> {
  late final GoRouter _router;
  ProviderSubscription<SessionState>? _sessionSubscription;
  ProviderSubscription<connection.ConnectionSnapshot>? _connectionSubscription;
  ProviderSubscription<(bool, String)>? _randomBgSubscription;
  bool? _lastDesktopBgActive;
  ImageProvider? _lastDesktopImageProvider;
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
          final currentContext = nanoNavigatorKey.currentContext;
          if (currentContext != null && currentContext.mounted) {
            showNanoSnackBar(
              currentContext,
              describeError(next.expiration),
              isError: true,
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
          final currentContext = nanoNavigatorKey.currentContext;
          if (mounted && currentContext != null && currentContext.mounted) {
            showErrorDialog(currentContext, error: next.failure);
          }
        });
      },
    );
    _randomBgSubscription = ref.listenManual(
      randomBackgroundControllerProvider.select(
        (controller) => (controller.state, controller.imageUrl),
      ),
      (previous, next) {
        final os = ref.read(operatingSystemProvider);
        final isDesktop = os == 'macos' || os == 'windows' || os == 'linux';
        if (isDesktop) {
          if (!next.$1 && previous?.$1 == true) {
            ref.read(desktopBackgroundControllerProvider).reset();
          }
          return;
        }
        if (next.$1 &&
            previous?.$1 != true &&
            next.$2 == touhouRandomBackgroundUrl) {
          PaintingBinding.instance.imageCache.evict(
            NetworkImage(touhouRandomBackgroundUrl),
          );
        }
      },
    );
    final conn = ref.read(singboxStateProvider);
    TrayService().setSb(conn);
    final os = ref.read(operatingSystemProvider);
    if (os == 'macos' || os == 'windows' || os == 'linux') {
      ref.read(autoStartControllerProvider);
    }
    unawaited(
      conn.initService().catchError((Object error) {
        debugPrint('Nano connection initialization failed: $error');
      }),
    );
  }

  @override
  void dispose() {
    _sessionSubscription?.close();
    _connectionSubscription?.close();
    _randomBgSubscription?.close();
    final cachedProvider = _lastDesktopImageProvider;
    _lastDesktopImageProvider = null;
    if (cachedProvider is MemoryImage) {
      PaintingBinding.instance.imageCache.evict(cachedProvider);
    }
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
        title: BrandConfig.nano.appName,
        scrollBehavior: const AppScrollBehavior(),
        locale: i18nManager.flutterLocale,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: AppLocaleUtils.supportedLocales,
        themeMode: themeMode,
        theme: NanoTheme.light(),
        darkTheme: NanoTheme.dark(),
        builder: (context, child) {
          if (child == null) {
            throw ('No child in NanoApp .router constructor builder');
          }

          return Consumer(
            builder: (context, ref, _) {
              final os = ref.watch(operatingSystemProvider);
              final isDesktop =
                  os == 'macos' || os == 'windows' || os == 'linux';
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final randomBgEnabled = ref.watch(
                randomBackgroundControllerProvider.select((c) => c.state),
              );
              final showDesktopRandomBg =
                  isDesktop && randomBgEnabled && !isDark;

              if (isDesktop &&
                  widget.desktopBackgroundImageOverride == null &&
                  _lastDesktopBgActive != showDesktopRandomBg) {
                _lastDesktopBgActive = showDesktopRandomBg;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  final desktopBgController = ref.read(
                    desktopBackgroundControllerProvider,
                  );
                  if (showDesktopRandomBg) {
                    desktopBgController.ensureLoaded();
                  } else {
                    desktopBgController.pause();
                  }
                });
              }

              final desktopBgProvider = showDesktopRandomBg
                  ? (widget.desktopBackgroundImageOverride ??
                        ref.watch(
                          desktopBackgroundControllerProvider.select(
                            (c) => c.state.imageProvider,
                          ),
                        ))
                  : null;

              if (widget.desktopBackgroundImageOverride == null &&
                  _lastDesktopImageProvider != desktopBgProvider) {
                final previousProvider = _lastDesktopImageProvider;
                _lastDesktopImageProvider = desktopBgProvider;
                if (previousProvider is MemoryImage) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted &&
                        _lastDesktopImageProvider != previousProvider) {
                      PaintingBinding.instance.imageCache.evict(
                        previousProvider,
                      );
                    }
                  });
                }
              }

              final content = isDesktop
                  ? Column(
                      children: [
                        CustomTitleBar(
                          title: BrandConfig.nano.appName,
                          centerTitle: os == 'macos',
                          backgroundColor: showDesktopRandomBg
                              ? const Color(0x66FFFFFF)
                              : null,
                          showShadow: !showDesktopRandomBg,
                        ),
                        Expanded(child: child),
                      ],
                    )
                  : child;

              // 在桌面端保持固定 Stack 结构，切换开关或明暗模式时不会卸载重建 GoRouter 子树
              final body = isDesktop
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          child: showDesktopRandomBg
                              ? ColoredBox(
                                  color: const Color(0xFFFAF8FF),
                                  child: desktopBgProvider != null
                                      ? IgnorePointer(
                                          child: ExcludeSemantics(
                                            child: RepaintBoundary(
                                              child: NanoDesktopWindowBackground(
                                                imageProvider:
                                                    desktopBgProvider,
                                                onImageError:
                                                    widget.desktopBackgroundImageOverride ==
                                                        null
                                                    ? () {
                                                        if (!mounted) return;
                                                        ref
                                                            .read(
                                                              desktopBackgroundControllerProvider,
                                                            )
                                                            .onImageDecodeFailed(
                                                              desktopBgProvider,
                                                            );
                                                      }
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                )
                              : const SizedBox.shrink(),
                        ),
                        content,
                      ],
                    )
                  : content;

              return AppTickerLifecycleGate(
                child: NanoDesktopBackgroundScope(
                  isActive: showDesktopRandomBg,
                  child: body,
                ),
              );
            },
          );
        },
        routerConfig: _router,
      ),
    );
  }

  GoRouter _createRouter() {
    return GoRouter(
      debugLogDiagnostics: true,
      navigatorKey: nanoNavigatorKey,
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
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const NanoSplashPage(),
          ),
        ),

        // 引导页面路由
        GoRoute(
          path: '/onboarding',
          pageBuilder: (context, state) => FadeTransitionPage(
            key: state.pageKey,
            child: const NanoOnboardingPage(),
          ),
        ),

        // 主界面 ShellRoute（承载 NanoResponsiveLayout，保证桌面端所有页面均具有左侧栏）
        ShellRoute(
          navigatorKey: nanoAppShellNavigatorKey,
          builder: (context, state, child) {
            final loc = state.uri.path;
            int? matchedIndex;
            if (loc.startsWith('/login') || loc.startsWith('/auth/login')) {
              matchedIndex = 3;
            } else if (loc.startsWith('/register') ||
                loc.startsWith('/auth/register')) {
              matchedIndex = 4;
            } else if (loc.startsWith('/reset') ||
                loc.startsWith('/auth/reset')) {
              matchedIndex = 5;
            } else if (loc.startsWith('/nodes')) {
              matchedIndex = 1; // 节点列表归属于首页
            } else if (loc.startsWith('/create-order')) {
              matchedIndex = 0; // 下单页面归属于商店
            } else if (loc.startsWith('/change-pwd') ||
                loc.startsWith('/account/settings')) {
              matchedIndex = 8; // 设置子项归属于设置
            } else if (loc.startsWith('/account/invite')) {
              matchedIndex = 9;
            } else if (loc.startsWith('/account/daily-checkIn')) {
              matchedIndex = 10;
            } else {
              matchedIndex = nanoPaths.keys.cast<int?>().firstWhere(
                (k) => nanoPaths[k] == loc,
                orElse: () => null,
              );
            }
            if (matchedIndex != null) {
              _lastShellIndex = matchedIndex;
            }
            return _NanoAppShell(
              selectedIndex: _lastShellIndex,
              currentPath: loc,
              child: child,
            );
          },
          routes: [
            // ── 顶层标签路由 ──
            GoRoute(
              path: nanoPaths[1]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoHomeView(),
              ),
            ),
            GoRoute(
              path: nanoPaths[0]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoStorePage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[2]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoMyInfoPage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[3]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoLoginPage(),
              ),
            ),
            GoRoute(
              path: '/auth/login',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoLoginPage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[4]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoRegisterPage(),
              ),
            ),
            GoRoute(
              path: '/auth/register',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoRegisterPage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[5]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoResetPage(),
              ),
            ),
            GoRoute(
              path: '/auth/reset',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoResetPage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[8]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoSettingsPage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[9]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoInvitePage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[10]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoDailyCheckinPage(),
              ),
            ),
            GoRoute(
              path: nanoPaths[11]!,
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoMorePage(),
              ),
            ),

            // ── 二级子页面路由（均位于 ShellRoute 内，保证左侧栏常驻不丢失） ──
            GoRoute(
              path: '/nodes',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoNodesPage(),
              ),
            ),
            GoRoute(
              path: '/questions',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoQuestionsPage(),
              ),
            ),
            GoRoute(
              path: '/order',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoMyOrderPage(),
              ),
            ),
            GoRoute(
              path: '/ticket',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoTicketListPage(),
              ),
            ),
            GoRoute(
              path: '/apply-agent',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoApplyAgentPage(),
              ),
            ),
            GoRoute(
              path: '/change-pwd',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoChangePwdPage(),
              ),
            ),
            GoRoute(
              path: '/create-order',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: state.extra is Plan
                    ? NanoCreateOrderPage(plan: state.extra as Plan)
                    : (state.extra is Map<String, dynamic>
                        ? NanoCreateOrderPage(
                            plan: (state.extra as Map<String, dynamic>)['plan'] as Plan,
                            initialCycle: (state.extra as Map<String, dynamic>)['cycle'] as String?,
                            isReset: (state.extra as Map<String, dynamic>)['reset'] as bool? ?? false,
                          )
                        : const NanoStorePage()),
              ),
            ),
            GoRoute(
              path: '/account/invite',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoInvitePage(),
              ),
            ),
            GoRoute(
              path: '/account/daily-checkIn',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoDailyCheckinPage(),
              ),
            ),
            GoRoute(
              path: '/account/settings',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const NanoSettingsPage(),
              ),
            ),
            GoRoute(
              path: '/lan-share',
              pageBuilder: (context, state) => FadeTransitionPage(
                key: state.pageKey,
                child: const LanSharePage(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NanoAppShell extends ConsumerWidget {
  const _NanoAppShell({
    required this.selectedIndex,
    this.currentPath,
    required this.child,
  });

  final int selectedIndex;
  final String? currentPath;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOfflineMode = ref.watch(
      globalStoreProvider.select((s) => s.isOfflineMode),
    );
    return NanoResponsiveLayout(
      selectedIndex: selectedIndex,
      currentPath: currentPath,
      disableNav: isOfflineMode,
      child: child,
    );
  }
}
