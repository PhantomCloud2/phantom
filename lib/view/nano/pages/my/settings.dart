import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/per_app_proxy_service.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/legal/privacy.dart';
import 'package:phantom/view/nano/pages/legal/terms.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_about_page.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_per_app_proxy_page.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_art.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/pages/my/settings/settings_dialogs.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/pages/lan_share/lan_share_page.dart';

/// Nano 专属高阶设置页面（与 应用设置.html 像素级对齐，深度适配桌面端与移动端）
class NanoSettingsPage extends ConsumerStatefulWidget {
  const NanoSettingsPage({super.key});

  @override
  ConsumerState<NanoSettingsPage> createState() => _NanoSettingsPageState();
}

class _NanoSettingsPageState extends ConsumerState<NanoSettingsPage> {
  String? currentVersion = '';
  bool checkLoading = false;

  @override
  void initState() {
    super.initState();
    final cached = ref.read(globalStoreProvider).curPackage;
    if (cached != null) {
      currentVersion = cached.version;
    } else {
      _loadSettings();
    }
  }

  Future<void> _loadSettings() async {
    final cur = await ref.read(deviceInfoProvider)();
    if (!mounted) return;
    setState(() {
      currentVersion = cur.version;
    });
  }

  bool _watchConnectionBusy(WidgetRef ref) {
    final isRestarting = ref.watch(
      singboxStateProvider.select((s) => s.isRestarting),
    );
    final isApplying = ref.watch(
      settingsControllerProvider.select((s) => s.state.applying),
    );
    return isRestarting || isApplying;
  }

  String _formatPerAppProxyStatus(PerAppProxyConfig? config) {
    final pp = t.settings.connection.perAppProxy;
    if (config == null || !config.enabled) {
      return pp.disabled;
    }
    if (config.managedMode) {
      return pp.managedSummary(count: config.effectivePackages.length);
    }
    if (config.mode == PerAppProxyMode.include) {
      return pp.includeSummary(count: config.selectedPackages.length);
    }
    return pp.excludeSummary(count: config.selectedPackages.length);
  }

  @override
  Widget build(BuildContext context) {
    final isLogin = ref.watch(globalStoreProvider.select((s) => s.isLogin));
    final isDesktopPlatform = PlatformUtils.isDesktop;
    final operatingSystem = ref.watch(operatingSystemProvider);
    final isAndroid = operatingSystem == 'android';
    final isDesktopOs =
        operatingSystem == 'macos' ||
        operatingSystem == 'windows' ||
        operatingSystem == 'linux';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NanoSettingsBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 640;
              final isDesktop = isDesktopPlatform || isWide;
              final hasSidebar =
                  MediaQuery.sizeOf(context).width >=
                  PhantomTokens.of(context).breakpointWide;
              final showBackButton = !isDesktopPlatform && !hasSidebar;
              final maxContentWidth = isWide ? 680.0 : 520.0;
              final horizontalPadding = isWide ? 24.0 : 16.0;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              final bottomPadding = isDesktop ? 36.0 : (safeBottom + 24.0);

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      6,
                      horizontalPadding,
                      bottomPadding,
                    ),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      // ── 顶部标题栏与行星天体艺术插画 ──────────────────────
                      NanoSettingsTopHeader(
                        title: t.settings.pageTitle,
                        showBackButton: showBackButton,
                      ),

                      // ── 通用设置 ───────────────────────────────────────────
                      NanoSectionLabel(t.settings.general.sectionTitle),
                      NanoSettingsGroup(
                        children: [
                          Consumer(
                            builder: (context, ref, _) {
                              final i18n = ref.watch(i18nManagerProvider);
                              return NanoSettingsTile.palette(
                                palette: NanoTilePalette.k2,
                                icon: Icons.language_rounded,
                                title: t.settings.general.lang.title,
                                value: i18n.currentLanguageName,
                                divider: true,
                                onTap: () => NanoSelectLangDialog.show(context),
                              );
                            },
                          ),
                          Consumer(
                            builder: (context, ref, _) {
                              final themeMode = ref.watch(
                                themeModeControllerProvider.select(
                                  (c) => c.state,
                                ),
                              );
                              return NanoSettingsTile.palette(
                                palette: NanoTilePalette.k1,
                                icon: Icons.dark_mode_rounded,
                                title: t.settings.general.theme.title,
                                value: NanoThemeModeDialog.labelOf(themeMode),
                                divider: true,
                                onTap: () async {
                                  final selected =
                                      await NanoThemeModeDialog.show(
                                        context,
                                        current: themeMode,
                                      );
                                  if (selected != null && mounted) {
                                    await ref
                                        .read(themeModeControllerProvider)
                                        .setThemeMode(selected);
                                  }
                                },
                              );
                            },
                          ),
                          Consumer(
                            builder: (context, ref, _) {
                              final isDark =
                                  Theme.of(context).brightness == Brightness.dark;
                              final enabled = ref.watch(
                                randomBackgroundControllerProvider.select(
                                  (c) => c.state,
                                ),
                              );
                              final rb = t.settings.general.randomBackground;
                              return NanoSettingsTileSwitch.palette(
                                palette: NanoTilePalette.k4,
                                icon: Icons.wallpaper_rounded,
                                title: rb.title,
                                subtitle: isDark ? rb.disabledDesc : rb.desc,
                                value: isDark ? false : enabled,
                                disabled: isDark,
                                divider: isDesktopOs,
                                onChanged: isDark
                                    ? null
                                    : (value) => _applySettings(
                                        () => ref
                                            .read(
                                              randomBackgroundControllerProvider,
                                            )
                                            .setEnabled(value),
                                      ),
                              );
                            },
                          ),
                          if (isDesktopOs)
                            Consumer(
                              builder: (context, ref, _) {
                                final autoStartState = ref.watch(
                                  autoStartControllerProvider.select(
                                    (c) => c.state,
                                  ),
                                );
                                return NanoSettingsTileSwitch.palette(
                                  palette: NanoTilePalette.k6,
                                  icon: Icons.rocket_launch_rounded,
                                  title: t.settings.general.autoStart.title,
                                  subtitle: t.settings.general.autoStart.desc,
                                  value: autoStartState.enabled,
                                  disabled: autoStartState.busy,
                                  divider: false,
                                  onChanged: autoStartState.busy
                                      ? null
                                      : (value) => _applySettings(
                                          () => ref
                                              .read(autoStartControllerProvider)
                                              .setEnabled(value),
                                        ),
                                );
                              },
                            ),
                        ],
                      ),

                      // ── 连接设置 ───────────────────────────────────────────
                      NanoSectionLabel(t.settings.connection.sectionTitle),
                      NanoSettingsGroup(
                        children: [
                          // 桌面专属网络模式
                          if (isDesktopPlatform) ...[
                            // 代理模式 (Desktop only)
                            Consumer(
                              builder: (context, ref, _) {
                                final proxyMode = ref.watch(
                                  settingsControllerProvider.select(
                                    (s) => s.state.connection.proxyMode,
                                  ),
                                );
                                final isRestarting = _watchConnectionBusy(ref);

                                return NanoSettingsTile.palette(
                                  palette: NanoTilePalette.k4,
                                  icon: Icons.cable_rounded,
                                  title: t.settings.connection.proxyMode.listTitle,
                                  value: NanoProxyMode.fromString(proxyMode).title,
                                  disabled: isRestarting,
                                  onTap: isRestarting
                                      ? null
                                      : () async {
                                          final settings =
                                              ref.read(settingsControllerProvider);
                                          final mode = await NanoProxyModeDialog.show(
                                            context,
                                            current:
                                                NanoProxyMode.fromString(proxyMode),
                                            tunSupported: settings.tunSupported,
                                          );
                                          if (mode != null && mounted) {
                                            await _applySettings(
                                              () => settings.update(
                                                proxyMode: mode.value,
                                              ),
                                            );
                                          }
                                        },
                                );
                              },
                            ),

                            // 本地端口 (Desktop only)
                            Consumer(
                              builder: (context, ref, _) {
                                final listenPort = ref.watch(
                                  settingsControllerProvider.select(
                                    (s) => s.state.connection.listenPort,
                                  ),
                                );
                                final isRestarting = _watchConnectionBusy(ref);

                                return NanoSettingsTile.palette(
                                  palette: NanoTilePalette.k2,
                                  icon: Icons.numbers_rounded,
                                  title: t.settings.connection.localPort,
                                  value: listenPort.toString(),
                                  disabled: isRestarting,
                                  onTap: isRestarting
                                      ? null
                                      : () {
                                          final settings =
                                              ref.read(settingsControllerProvider);
                                          NanoPortEditDialog.show(
                                            context: context,
                                            initialValue: listenPort.toString(),
                                            onReset: () async {
                                              await settings.resetPort();
                                              return settings
                                                  .state.connection.listenPort
                                                  .toString();
                                            },
                                            onConfirm: (value) =>
                                                settings.setPort(value),
                                          );
                                        },
                                );
                              },
                            ),
                          ],

                          // 局域网共享 (LAN Share - 核心功能严格保留，多端可用)
                          NanoSettingsTile.palette(
                            palette: NanoTilePalette.k5,
                            icon: Icons.share_rounded,
                            title: t.settings.connection.lanShare.title,
                            value: t.settings.connection.lanShare.defaultEnabled,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const LanSharePage(),
                                ),
                              );
                            },
                          ),

                          // 路由模式
                          Consumer(
                            builder: (context, ref, _) {
                              final isGlobal = ref.watch(
                                settingsControllerProvider.select(
                                  (s) => s.state.connection.isGlobalMode,
                                ),
                              );
                              final isRestarting = _watchConnectionBusy(ref);

                              return NanoSettingsTile.palette(
                                palette: NanoTilePalette.k1,
                                icon: Icons.alt_route_rounded,
                                title: t.settings.connection.routeMode.listTitle,
                                value: NanoRouteMode.fromBool(isGlobal).title,
                                disabled: isRestarting,
                                onTap: isRestarting
                                    ? null
                                    : () async {
                                        final settings =
                                            ref.read(settingsControllerProvider);
                                        final mode = await NanoRouteModeDialog.show(
                                          context,
                                          current:
                                              NanoRouteMode.fromBool(isGlobal),
                                        );
                                        if (mode != null && mounted) {
                                          await _applySettings(
                                            () => settings.update(
                                              isGlobalMode: mode.isGlobal,
                                            ),
                                          );
                                        }
                                      },
                              );
                            },
                          ),

                          // 分应用代理 (仅 Nano Android 展示)
                          if (isAndroid)
                            Consumer(
                              builder: (context, ref, _) {
                                final configAsync = ref.watch(
                                  perAppProxyConfigProvider,
                                );
                                final statusText = _formatPerAppProxyStatus(
                                  configAsync.asData?.value,
                                );

                                return NanoSettingsTile.palette(
                                  palette: NanoTilePalette.k4,
                                  icon: Icons.apps_rounded,
                                  title: t.settings.connection.perAppProxy.title,
                                  value: statusText,
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const NanoPerAppProxyPage(),
                                      ),
                                    );
                                    if (mounted) {
                                      ref.invalidate(perAppProxyConfigProvider);
                                    }
                                  },
                                );
                              },
                            ),

                          // 安全模式 (Safe DNS Switch)
                          Consumer(
                            builder: (context, ref, _) {
                              final safeDns = ref.watch(
                                settingsControllerProvider.select(
                                  (s) => s.state.connection.safeDns,
                                ),
                              );
                              final isRestarting = _watchConnectionBusy(ref);

                              return NanoSettingsTileSwitch.palette(
                                palette: NanoTilePalette.k3,
                                icon: Icons.security_rounded,
                                title: t.settings.connection.safeDns.title,
                                subtitle: t.settings.connection.safeDns.desc,
                                value: safeDns,
                                disabled: isRestarting,
                                divider: false,
                                onChanged: isRestarting
                                    ? null
                                    : (value) async {
                                        final settings =
                                            ref.read(settingsControllerProvider);
                                        await _applySettings(
                                          () => settings.update(safeDns: value),
                                        );
                                      },
                              );
                            },
                          ),
                        ],
                      ),

                      // ── 更新与支持 ─────────────────────────────────────────
                      NanoSectionLabel(t.settings.support.sectionTitle),
                      NanoSettingsGroup(
                        children: [
                          // 检查更新
                          Consumer(
                            builder: (context, ref, _) {
                              final hasUpdate = ref.watch(
                                updateControllerProvider.select(
                                  (s) => s.state.data?.hasUpdate == true,
                                ),
                              );

                              return NanoSettingsTile.palette(
                                palette: NanoTilePalette.k6,
                                icon: Icons.cloud_download_rounded,
                                title: checkLoading
                                    ? t.settings.support.update.checking
                                    : t.settings.support.update.listTitle,
                                valueWidget: checkLoading
                                    ? null
                                    : NanoVersionBadge(
                                        version: 'v${currentVersion ?? ''}',
                                      ),
                                valuePrefix: checkLoading
                                    ? null
                                    : (hasUpdate
                                        ? const NanoPulsingDot()
                                        : null),
                                trailing: checkLoading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: NanoColors.storePrimary,
                                        ),
                                      )
                                    : null,
                                onTap: checkLoading ? null : _checkForUpdates,
                              );
                            },
                          ),

                          // 服务条款
                          NanoSettingsTile.palette(
                            palette: NanoTilePalette.k5,
                            icon: Icons.description_rounded,
                            title: t.terms.pageTitle,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NanoTermsPage(),
                                ),
                              );
                            },
                          ),

                          // 隐私政策
                          NanoSettingsTile.palette(
                            palette: NanoTilePalette.k4,
                            icon: Icons.privacy_tip_rounded,
                            title: t.privacy.pageTitle,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NanoPrivacyPolicyPage(),
                                ),
                              );
                            },
                          ),

                          // 关于应用
                          NanoSettingsTile.palette(
                            palette: NanoTilePalette.k1,
                            icon: Icons.info_rounded,
                            title: t.settings.support.about.listTitle,
                            divider: false,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => NanoAboutPage(
                                    version: currentVersion ?? '',
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),

                      // ── 账户管理 (登录态可见) ──────────────────────────────
                      if (isLogin) ...[
                        NanoSectionLabel(t.settings.account.sectionTitle),
                        NanoSettingsGroup(
                          children: [
                            NanoSettingsTile.palette(
                              palette: NanoTilePalette.k2,
                              icon: Icons.lock_outline_rounded,
                              title: t.settings.account.resetPwd.listTitle,
                              onTap: () => context.push('/change-pwd'),
                            ),
                            NanoSettingsTile.palette(
                              palette: NanoTilePalette.k7,
                              icon: Icons.logout_rounded,
                              title: t.settings.account.logout.listTitle,
                              titleColor: const Color(0xFFEF4455),
                              divider: false,
                              onTap: () => _logout(context),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _applySettings(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) {
        showErrorDialog(context, error: e);
      }
    }
  }

  Future<void> _checkForUpdates() async {
    setState(() => checkLoading = true);
    try {
      final updateInfo = await ref.read(updateControllerProvider).refresh();
      if (!mounted) return;
      if (updateInfo.forceUpdate) {
        NanoUpdateDialog.show(
          context,
          currentVersion: updateInfo.currentVersion ?? currentVersion ?? '',
          newVersion: updateInfo.newVersion ?? '',
          downloadUrl: updateInfo.downloadUrl ?? '',
          forceUpdate: true,
        );
      } else if (updateInfo.hasUpdate) {
        NanoUpdateDialog.show(
          context,
          currentVersion: updateInfo.currentVersion ?? currentVersion ?? '',
          newVersion: updateInfo.newVersion ?? '',
          downloadUrl: updateInfo.downloadUrl ?? '',
          forceUpdate: false,
        );
      } else {
        _showAlreadyLatestDialog(context);
      }
    } catch (e) {
      if (mounted) showErrorDialog(context, error: e);
    } finally {
      if (mounted) setState(() => checkLoading = false);
    }
  }

  void _showAlreadyLatestDialog(BuildContext context) {
    final version = (currentVersion != null && currentVersion!.isNotEmpty)
        ? currentVersion!
        : '1.0.0';

    NanoStatusAlertDialog.show(
      context: context,
      icon: Icons.check_rounded,
      title: t.settings.support.update.alreadyLatest,
      message: '${t.settings.support.update.currentVersion}: v$version',
      confirmText: t.settings.support.update.gotIt,
    );
  }

  Future<void> _logout(BuildContext context) async {
    final goRouter = GoRouter.of(context);
    final confirmed = await NanoStatusAlertDialog.show(
      context: context,
      icon: Icons.logout_rounded,
      title: t.general.warn,
      message: t.settings.account.logout.confirm,
      confirmText: t.general.confirm,
      cancelText: t.general.cancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    try {
      await ref.read(sessionControllerProvider).logout();
    } catch (e) {
      if (mounted) {
        showErrorDialog(this.context, error: e);
      }
      return;
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      goRouter.go('/home');
    });
  }
}
