import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/data/settings.dart';
import 'package:phantom/data/offline_sub.dart';
import 'package:phantom/services/update_service.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/page/my/change_pwd.dart';
import 'package:phantom/view/page/my/settings/app/select_lang.dart';
import 'package:phantom/view/page/my/settings/connect/proxy_mode.dart';
import 'package:phantom/view/page/my/settings/privacy.dart';
import 'package:phantom/view/page/my/settings/terms.dart';
import 'package:phantom/view/page/my/settings/connect/route_mode.dart';
import 'package:phantom/view/widget/input_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:phantom/gen/translations.g.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  String? currentVersion = '';
  bool checkLoading = false;
  bool isRestarting = false; // 标记是否正在重启
  PackageInfo? p;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final cur = await PackageInfo.fromPlatform();

    setState(() {
      p = cur;
      currentVersion = cur.version;
    });
  }

  /// 等待 singbox 达到指定状态
  Future<bool> _waitForStatus(
    SingboxState sb,
    SingboxStatus targetStatus, {
    int maxAttempts = 30,
  }) async {
    int attempts = 0;
    while (attempts < maxAttempts) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (sb.status == targetStatus) {
        return true;
      }
      attempts++;
    }
    return false;
  }

  /// 重启 singbox 服务（如果已启动）
  Future<void> _restartSingboxIfRunning() async {
    if (isRestarting || !mounted) return;

    final sb = ref.read(singboxStateProvider);
    if (sb.status != const SingboxStatus.started()) return;

    // 设置重启状态
    setState(() {
      isRestarting = true;
    });

    try {
      await sb.stop();

      // 等待停止完成
      if (await _waitForStatus(sb, const SingboxStatus.stopped())) {
        await Future.delayed(const Duration(milliseconds: 500));

        await sb.toggleService();

        // 等待启动完成
        if (!await _waitForStatus(sb, const SingboxStatus.started())) {
          debugPrint('重启失败：启动超时');
        }
      } else {
        debugPrint('重启失败：停止超时');
      }
    } catch (e) {
      debugPrint('重启出错: $e');
    } finally {
      // 始终重置状态
      isRestarting = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildSettingsCard({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.outlineVariant.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(children: children),
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required String title,
    String? subtitle,
    required IconData icon,
    Widget? trailing,
    VoidCallback? onTap,
    Color? titleColor,
    Color? iconColor,
    bool isLast = false,
    bool isDisabled = false,
  }) {
    final effectiveIconColor = isDisabled
        ? Theme.of(context).colorScheme.onSurface.withOpacity(0.38)
        : (iconColor ?? Theme.of(context).colorScheme.primary);
    final effectiveTitleColor = isDisabled
        ? Theme.of(context).colorScheme.onSurface.withOpacity(0.38)
        : titleColor;
    final effectiveSubtitleColor = isDisabled
        ? Theme.of(context).colorScheme.onSurface.withOpacity(0.38)
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Material(
      color: Colors.transparent,
      child: Opacity(
        opacity: isDisabled ? 0.6 : 1.0,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : Border(
                      bottom: BorderSide(
                        color: Theme.of(
                          context,
                        ).colorScheme.outlineVariant.withOpacity(0.5),
                        width: 0.5,
                      ),
                    ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: effectiveIconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 24, color: effectiveIconColor),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: effectiveTitleColor,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: effectiveSubtitleColor),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final isDesktop = PlatformUtils.isDesktop;
    final i18n = ref.watch(i18nManagerProvider);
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
          _buildSectionHeader(t.settings.general.sectionTitle),
          _buildSettingsCard(
            children: [
              // _buildSettingsTile(
              //   title: '主题模式',
              //   subtitle: '跟随系统',
              //   icon: Icons.palette_outlined,
              //   trailing: const Icon(Icons.chevron_right),
              //   onTap: () {
              //     // 显示主题选择对话框
              //   },
              // ),
              _buildSettingsTile(
                title: t.settings.general.lang.title,
                subtitle: i18n.currentLanguageName,
                icon: Icons.language_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  SelectLanguageDialog.show(context);
                },
              ),
              // _buildSettingsTile(
              //   title: '通知',
              //   subtitle: '连接状态通知',
              //   icon: Icons.notifications_outlined,
              //   trailing: Switch(
              //     value: true, // 这里可以绑定实际的设置值
              //     onChanged: (value) {
              //       // 处理通知开关
              //     },
              //   ),
              //   isLast: true,
              // ),
            ],
          ),

          // 连接设置分组
          _buildSectionHeader(t.settings.connection.sectionTitle),
          _buildSettingsCard(
            children: [
              if (isDesktop)
                _buildSettingsTile(
                  title: t.settings.connection.proxyMode.listTitle,
                  subtitle: ProxyModeDialog.currentProxyMode.title,
                  icon: Icons.account_tree_outlined,
                  trailing: const Icon(Icons.chevron_right),
                  isDisabled: isRestarting,
                  onTap: isRestarting
                      ? null
                      : () => ProxyModeDialog.show(context, () async {
                          setState(() {});
                          await _restartSingboxIfRunning();
                        }),
                ),
              // TODO: 遮罩层ctx有问题
              // 1 ProxyModeDialog.currentProxyMode.value == 'mixed'
              if (isDesktop)
                _buildSettingsTile(
                  title: t.settings.connection.localPort,
                  subtitle: AppSettings.listenPort.value.toString(),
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
                            initialValue:
                                AppSettings.listenPort.value.toString(),
                            keyboardType: TextInputType.number,
                            useRootNavigator: false,
                            onReset: () {
                              const port = 65533;
                              AppSettings.listenPort.value = port;
                              setState(() {});
                              return port.toString();
                            },
                            onConfirm: (value) async {
                              final port = int.tryParse(value);
                              if (port != null && port > 0 && port <= 65535) {
                                AppSettings.listenPort.value = port;
                                setState(() {});
                                await _restartSingboxIfRunning();
                              } else {
                                store.showAlert(
                                  context,
                                  t.settings.connection.invalidPort,
                                );
                              }
                            },
                          );
                        },
                ),
              _buildSettingsTile(
                title: t.settings.connection.routeMode.listTitle,
                subtitle: RouteModeDialog.currentRouteMode.isGlobal
                    ? t.settings.connection.routeMode.mode.global.name
                    : t.settings.connection.routeMode.mode.auto.name,
                icon: Icons.location_pin,
                trailing: const Icon(Icons.chevron_right),
                isDisabled: isRestarting,
                onTap: isRestarting
                    ? null
                    : () => RouteModeDialog.show(context, () async {
                        setState(() {});
                        await _restartSingboxIfRunning();
                      }),
              ),
              _buildSettingsTile(
                title: t.settings.connection.safeDns.title,
                subtitle: t.settings.connection.safeDns.desc,
                icon: Icons.dns_outlined,
                isDisabled: isRestarting,
                trailing: Switch(
                  value: AppSettings.safeDns.value,
                  onChanged: isRestarting
                      ? null
                      : (value) async {
                          AppSettings.safeDns.value = value;
                          setState(() {});
                          await _restartSingboxIfRunning();
                        },
                ),
              ),

              // _buildSettingsTile(
              //   title: '自动连接',
              //   subtitle: '启动时自动连接',
              //   icon: Icons.power_settings_new_outlined,
              //   trailing: Switch(
              //     value: false, // 这里可以绑定实际的设置值
              //     onChanged: (value) {
              //       // 处理自动连接开关
              //     },
              //   ),
              // ),
              // _buildSettingsTile(
              //   title: 'DNS设置',
              //   subtitle: '配置DNS服务器',
              //   icon: Icons.dns_outlined,
              //   trailing: const Icon(Icons.chevron_right),
              //   onTap: () {
              //     // 跳转到DNS设置页面
              //   },
              //   isLast: true,
              // ),
            ],
          ),

          // 更新与支持分组
          _buildSectionHeader(t.settings.support.sectionTitle),
          _buildSettingsCard(
            children: [
              _buildSettingsTile(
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
              _buildSettingsTile(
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
              _buildSettingsTile(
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
              _buildSettingsTile(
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
            _buildSectionHeader(t.settings.account.sectionTitle),
            _buildSettingsCard(
              children: [
                _buildSettingsTile(
                  title: t.settings.account.resetPwd.listTitle,
                  icon: Icons.lock_outline,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ChangePwd()),
                    );
                  },
                ),
                _buildSettingsTile(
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
                      'assets/images/app-logo.png',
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
                          p?.appName ?? '',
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

  checkForUpdates() async {
    try {
      setState(() {
        checkLoading = true;
      });
      final store = ref.read(globalStoreProvider);
      final hasUpdate = await UpdateService.checkAndShowUpdateDialog(
        context,
        store,
      );
      if (!hasUpdate && mounted) {
        _showAlreadyLatestDialog(context);
      }
    } finally {
      setState(() {
        checkLoading = false;
      });
    }
  }

  void _showAlreadyLatestDialog(BuildContext context) async {
    final cur = await PackageInfo.fromPlatform();
    final currentVersion = cur.version;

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
                  ).colorScheme.primaryContainer.withOpacity(0.3),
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
                '${t.settings.support.update.currentVersion}：$currentVersion',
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
    final prefs = await SharedPreferences.getInstance();
    final store = ref.read(globalStoreProvider);
    final sb = ref.read(singboxStateProvider);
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
                  ).colorScheme.errorContainer.withOpacity(0.3),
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
                if (sb.status == const SingboxStatus.started()) {
                  await sb.stop();
                }
                prefs.remove('email');
                prefs.remove('token');
                prefs.remove('isLogin');
                OfflineSubStorage.clear();
                store.toggleLogin();
                store.userInfo = null;
                store.sub = null;
                store.uC = null;
                store.stat = [];
                Navigator.of(context).pop(); // 关闭弹窗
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
