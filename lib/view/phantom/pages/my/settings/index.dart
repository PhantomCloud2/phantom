import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/phantom/pages/my/settings/app/select_lang.dart';
import 'package:phantom/view/phantom/pages/my/settings/app/select_theme.dart';
import 'package:phantom/view/phantom/pages/my/settings/connect/proxy_mode.dart';
import 'package:phantom/view/phantom/pages/my/settings/privacy.dart';
import 'package:phantom/view/phantom/pages/my/settings/terms.dart';
import 'package:phantom/view/phantom/pages/my/settings/connect/route_mode.dart';
import 'package:phantom/view/shared/widgets/input_dialog.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/shared/dialogs/update_dialog.dart';
import 'package:phantom/view/shared/widgets/settings_tile.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  String? currentVersion = '';
  bool checkLoading = false;
  AppDeviceInfo? p;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final cached = ref.read(globalStoreProvider).curPackage;
    if (cached != null) {
      setState(() {
        p = cached;
        currentVersion = cached.version;
      });
      return;
    }
    final cur = await ref.read(deviceInfoProvider)();
    if (!mounted) return;
    setState(() {
      p = cur;
      currentVersion = cur.version;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final connection = settings.state.connection;
    final store = ref.watch(globalStoreProvider);
    final sb = ref.watch(singboxStateProvider);
    final isRestarting = sb.isRestarting || settings.state.applying;
    final colorScheme = Theme.of(context).colorScheme;
    final isDesktop = PlatformUtils.isDesktop;
    final i18n = ref.watch(i18nManagerProvider);
    final themeMode = ref.watch(
      themeModeControllerProvider.select((c) => c.state),
    );
    final t = context.t;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.settings.pageTitle),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // 应用设置分组
          SettingsSectionHeader(title: t.settings.general.sectionTitle),
          SettingsCard(
            children: [
              SettingsTile(
                title: t.settings.general.lang.title,
                subtitle: i18n.currentLanguageName,
                icon: Icons.language_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  SelectLanguageDialog.show(context);
                },
              ),
              SettingsTile(
                title: t.settings.general.theme.title,
                subtitle: SelectThemeDialog.labelOf(themeMode),
                icon: Icons.dark_mode_outlined,
                trailing: const Icon(Icons.chevron_right),
                isLast: true,
                onTap: () {
                  SelectThemeDialog.show(context);
                },
              ),
            ],
          ),

          // 连接设置分组
          SettingsSectionHeader(title: t.settings.connection.sectionTitle),
          SettingsCard(
            children: [
              if (isDesktop)
                SettingsTile(
                  title: t.settings.connection.proxyMode.listTitle,
                  subtitle: ProxyMode.fromString(connection.proxyMode).title,
                  icon: Icons.account_tree_outlined,
                  trailing: const Icon(Icons.chevron_right),
                  isDisabled: isRestarting,
                  onTap: isRestarting
                      ? null
                      : () async {
                          final mode = await ProxyModeDialog.show(
                            context,
                            current: ProxyMode.fromString(connection.proxyMode),
                            tunSupported: settings.tunSupported,
                          );
                          if (mode != null && mounted) {
                            await _applySettings(
                              () => settings.update(proxyMode: mode.value),
                            );
                          }
                        },
                ),
              // TODO: 遮罩层ctx有问题
              // 1 ProxyMode.fromString(connection.proxyMode).value == 'mixed'
              if (isDesktop)
                SettingsTile(
                  title: t.settings.connection.localPort,
                  subtitle: connection.listenPort.toString(),
                  icon: Icons.nat,
                  trailing: const Icon(Icons.chevron_right),
                  isDisabled: isRestarting,
                  onTap: isRestarting
                      ? null
                      : () {
                          InputDialog.show(
                            context: context,
                            title: t.settings.connection.localPort,
                            hintText: t.settings.connection.enterPort,
                            descText: t.settings.connection.localPortDesc,
                            initialValue: connection.listenPort.toString(),
                            keyboardType: TextInputType.number,
                            useRootNavigator: false,
                            onReset: () async {
                              await settings.resetPort();
                              return settings.state.connection.listenPort
                                  .toString();
                            },
                            onConfirm: (value) => settings.setPort(value),
                          );
                        },
                ),
              SettingsTile(
                title: t.settings.connection.routeMode.listTitle,
                subtitle: RouteMode.fromBool(connection.isGlobalMode).isGlobal
                    ? t.settings.connection.routeMode.mode.global.name
                    : t.settings.connection.routeMode.mode.auto.name,
                icon: Icons.location_pin,
                trailing: const Icon(Icons.chevron_right),
                isDisabled: isRestarting,
                onTap: isRestarting
                    ? null
                    : () async {
                        final mode = await RouteModeDialog.show(
                          context,
                          current: RouteMode.fromBool(connection.isGlobalMode),
                        );
                        if (mode != null && mounted) {
                          await _applySettings(
                            () => settings.update(isGlobalMode: mode.isGlobal),
                          );
                        }
                      },
              ),
              SettingsTile(
                title: t.settings.connection.safeDns.title,
                subtitle: t.settings.connection.safeDns.desc,
                icon: Icons.dns_outlined,
                isDisabled: isRestarting,
                trailing: Switch(
                  value: connection.safeDns,
                  onChanged: isRestarting
                      ? null
                      : (value) => _applySettings(
                          () => settings.update(safeDns: value),
                        ),
                ),
              ),
            ],
          ),

          // 更新与支持分组
          SettingsSectionHeader(title: t.settings.support.sectionTitle),
          SettingsCard(
            children: [
              SettingsTile(
                title: checkLoading
                    ? t.settings.support.update.checking
                    : t.settings.support.update.listTitle,
                subtitle:
                    '${t.settings.support.update.currentVersion}: $currentVersion',
                icon: Icons.system_update_outlined,
                trailing: checkLoading
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: checkLoading ? null : checkForUpdates,
              ),
              SettingsTile(
                title: t.terms.pageTitle,
                icon: Icons.description_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const TermsPage()),
                  );
                },
              ),
              SettingsTile(
                title: t.privacy.pageTitle,
                icon: Icons.privacy_tip_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PrivacyPolicyPage(),
                    ),
                  );
                },
              ),
              SettingsTile(
                title: t.settings.support.about.listTitle,
                icon: Icons.info_outline,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showAboutDialog(),
                isLast: !store.isLogin,
              ),
            ],
          ),

          // 账户管理分组
          if (store.isLogin) ...[
            SettingsSectionHeader(title: t.settings.account.sectionTitle),
            SettingsCard(
              children: [
                SettingsTile(
                  title: t.settings.account.resetPwd.listTitle,
                  icon: Icons.lock_outline,
                  onTap: () {
                    context.push('/change-pwd');
                  },
                ),
                SettingsTile(
                  title: t.settings.account.logout.listTitle,
                  icon: Icons.logout_outlined,
                  titleColor: colorScheme.error,
                  iconColor: colorScheme.error,
                  onTap: () => logout(context),
                  isLast: true,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showAboutDialog() async {
    if (!mounted) return;
    final ThemeData themeData = Theme.of(context);
    showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            t.settings.support.about.dialogTitle,
            style: themeData.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      BrandUiConfig.appLogo,
                      width: 56,
                      height: 56,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          BrandConfig.appName,
                          style: themeData.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'v$currentVersion',
                          style: themeData.textTheme.bodyLarge?.copyWith(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                t.settings.support.about.thanks,
                style: themeData.textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              child: Text(t.general.confirm),
            ),
          ],
        );
      },
    );
  }

  Future<void> _applySettings(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    }
  }

  Future<void> checkForUpdates() async {
    try {
      setState(() {
        checkLoading = true;
      });
      final updateInfo = await ref.read(updateControllerProvider).refresh();
      if (!mounted) return;
      if (updateInfo.forceUpdate) {
        showForceUpdateDialog(context, updateInfo);
      } else if (updateInfo.hasUpdate) {
        showAppUpdateDialog(
          context,
          updateInfo.currentVersion ?? '',
          updateInfo.newVersion ?? '',
          updateInfo.downloadUrl ?? '',
        );
      } else {
        _showAlreadyLatestDialog(context);
      }
    } finally {
      if (mounted) {
        setState(() {
          checkLoading = false;
        });
      }
    }
  }

  void _showAlreadyLatestDialog(BuildContext context) {
    final version = (currentVersion != null && currentVersion!.isNotEmpty)
        ? currentVersion!
        : (ref.read(globalStoreProvider).curPackage?.version ?? '');

    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (context) {
        return AlertDialog(
          title: Text(
            t.settings.support.update.dialogTitle,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        t.settings.support.update.alreadyLatest,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${t.settings.support.update.currentVersion}：$version',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(t.settings.support.update.gotIt),
            ),
          ],
        );
      },
    );
  }

  Future<void> logout(BuildContext context) async {
    final goRouter = GoRouter.of(context);

    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            t.general.warn,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.errorContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Theme.of(context).colorScheme.error,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        t.settings.account.logout.confirm,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // 关闭弹窗
              },
              style: TextButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(t.general.cancel),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop(); // 关闭弹窗
                await ref.read(sessionControllerProvider).logout();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  goRouter.go('/home');
                });
              },
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(t.general.confirm),
            ),
          ],
        );
      },
    );
  }
}
