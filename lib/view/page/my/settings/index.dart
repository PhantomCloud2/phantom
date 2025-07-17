import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/view/page/my/settings/privacy.dart';
import 'package:phantom/view/page/my/settings/terms.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? currentVersion = '';
  String? newVersion = '';
  String? downloadUrl = '';
  bool checkLoading = false;
  String routeMode = 'auto'; // 默认路由模式
  PackageInfo? p;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final cur = await PackageInfo.fromPlatform();

    setState(() {
      p = cur;
      currentVersion = cur.version;
      routeMode = prefs.getString('routeMode') ?? 'auto';
    });
  }

  Future<void> _saveRouteMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('routeMode', mode);
    setState(() {
      routeMode = mode;
    });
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
            color:
                Theme.of(context).colorScheme.outlineVariant.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: children,
          ),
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
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            border: isLast
                ? null
                : Border(
                    bottom: BorderSide(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withOpacity(0.5),
                      width: 0.5,
                    ),
                  ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor?.withOpacity(0.1) ??
                      Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withOpacity(0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: iconColor ?? Theme.of(context).colorScheme.primary,
                ),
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
                            color: titleColor,
                          ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _getRouteModeText(String mode) {
    switch (mode) {
      case 'auto':
        return '自动选择';
      case 'global':
        return '全局代理';
      case 'rule':
        return '规则代理';
      case 'direct':
        return '直连模式';
      default:
        return '自动选择';
    }
  }

  void _showRouteModeDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            '选择路由模式',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildRouteModeOption('auto', '自动选择', '智能选择最佳路由'),
              _buildRouteModeOption('global', '全局代理', '所有流量通过代理'),
              _buildRouteModeOption('rule', '规则代理', '根据规则选择路由'),
              _buildRouteModeOption('direct', '直连模式', '所有流量直连'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('取消'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRouteModeOption(String value, String title, String subtitle) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: routeMode == value
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
          width: routeMode == value ? 2 : 1,
        ),
        color: routeMode == value
            ? Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3)
            : Colors.transparent,
      ),
      child: RadioListTile<String>(
        title: Text(
          title,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        subtitle: Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        value: value,
        groupValue: routeMode,
        activeColor: Theme.of(context).colorScheme.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        onChanged: (String? newValue) {
          if (newValue != null) {
            _saveRouteMode(newValue);
            Navigator.of(context).pop();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<GlobalStore>(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('应用设置'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // 连接设置分组
          _buildSectionHeader('连接设置'),
          _buildSettingsCard(
            children: [
              _buildSettingsTile(
                title: '路由模式',
                subtitle: _getRouteModeText(routeMode),
                icon: Icons.route_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showRouteModeDialog(),
              ),
              _buildSettingsTile(
                title: '自动连接',
                subtitle: '启动时自动连接',
                icon: Icons.power_settings_new_outlined,
                trailing: Switch(
                  value: false, // 这里可以绑定实际的设置值
                  onChanged: (value) {
                    // 处理自动连接开关
                  },
                ),
              ),
              _buildSettingsTile(
                title: 'DNS设置',
                subtitle: '配置DNS服务器',
                icon: Icons.dns_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  // 跳转到DNS设置页面
                },
                isLast: true,
              ),
            ],
          ),

          // 应用设置分组
          _buildSectionHeader('应用设置'),
          _buildSettingsCard(
            children: [
              _buildSettingsTile(
                title: '主题模式',
                subtitle: '跟随系统',
                icon: Icons.palette_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  // 显示主题选择对话框
                },
              ),
              _buildSettingsTile(
                title: '语言',
                subtitle: '简体中文',
                icon: Icons.language_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  // 显示语言选择对话框
                },
              ),
              _buildSettingsTile(
                title: '通知',
                subtitle: '连接状态通知',
                icon: Icons.notifications_outlined,
                trailing: Switch(
                  value: true, // 这里可以绑定实际的设置值
                  onChanged: (value) {
                    // 处理通知开关
                  },
                ),
                isLast: true,
              ),
            ],
          ),

          // 更新与支持分组
          _buildSectionHeader('更新与支持'),
          _buildSettingsCard(
            children: [
              if (store.isLogin)
                _buildSettingsTile(
                  title: checkLoading ? '正在检查中...' : '检查更新',
                  subtitle: '当前版本: $currentVersion',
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
                title: '服务条款',
                icon: Icons.description_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const TermsPage(),
                    ),
                  );
                },
              ),
              _buildSettingsTile(
                title: '隐私政策',
                icon: Icons.privacy_tip_outlined,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyPage()),
                  );
                },
              ),
              _buildSettingsTile(
                title: '关于',
                icon: Icons.info_outline,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showAboutDialog(),
                isLast: !store.isLogin,
              ),
            ],
          ),

          // 账户管理分组
          if (store.isLogin) _buildSectionHeader('账户管理'),
          if (store.isLogin)
            _buildSettingsCard(
              children: [
                _buildSettingsTile(
                  title: '退出登录',
                  icon: Icons.logout_outlined,
                  titleColor: colorScheme.error,
                  iconColor: colorScheme.error,
                  onTap: () => logout(context),
                  isLast: true,
                ),
              ],
            ),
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
            '关于应用',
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
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                '感谢您使用我们的应用。如有任何问题或建议，请联系客服。',
                style: themeData.textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }

  void checkForUpdates() async {
    try {
      setState(() {
        checkLoading = true;
      });
      final store = Provider.of<GlobalStore>(context, listen: false);
      await store.fetchVersion();

      // 判断当前系统
      if (Platform.isWindows) {
        newVersion = store.v?.windowsVersion;
        downloadUrl = store.v?.windowsDownloadUrl;
      } else if (Platform.isMacOS) {
        newVersion = store.v?.macosVersion;
        downloadUrl = store.v?.macosDownloadUrl;
      } else if (Platform.isAndroid) {
        newVersion = store.v?.androidVersion;
        downloadUrl = store.v?.androidDownloadUrl;
      }

      // 如果下载链接为null或当前系统不在这三个之中，则忽略
      if (downloadUrl == null) return;

      // 比较版本
      if (newVersion != null && newVersion != currentVersion) {
        if (mounted) {
          showDialog(
            context: context,
            useRootNavigator: false,
            builder: (context) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: Text(
                  '版本更新',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primaryContainer
                            .withOpacity(0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.system_update,
                            color: Theme.of(context).colorScheme.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '有新版本可用！',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '当前版本：$currentVersion',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '最新版本：$newVersion',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '点击下载按钮即可获取最新版本。',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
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
                    ),
                    child: const Text('取消'),
                  ),
                  FilledButton(
                    onPressed: () {
                      // 跳转到下载链接
                      launchUrl(Uri.parse(downloadUrl ?? ''),
                          mode: LaunchMode.externalApplication);
                      Navigator.of(context).pop();
                    },
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('下载'),
                  ),
                ],
              );
            },
          );
        }
      } else {
        if (mounted) {
          showDialog(
            context: context,
            useRootNavigator: false,
            builder: (context) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: Text(
                  '版本更新',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primaryContainer
                            .withOpacity(0.3),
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
                              '您的 ${p?.appName} 当前为最新版本！',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ),
                        ],
                      ),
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
                    child: const Text('我知道啦'),
                  ),
                ],
              );
            },
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          useRootNavigator: false,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                '错误',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .errorContainer
                          .withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error,
                          color: Theme.of(context).colorScheme.error,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '检查更新时出错：$e',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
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
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      }
    } finally {
      setState(() {
        checkLoading = false;
      });
    }
  }

  Future<void> logout(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final store = Provider.of<GlobalStore>(context, listen: false);
    final sb = Provider.of<SingboxState>(context, listen: false);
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
            '注意',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .errorContainer
                      .withOpacity(0.3),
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
                        '你真的要退出登录吗？',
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
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                if (sb.status == const SingboxStatus.started()) {
                  await sb.stop();
                }
                prefs.remove('email');
                prefs.remove('token');
                prefs.remove('isLogin');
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
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }
}
