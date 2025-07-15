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
  final bool showCard = false;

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

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<GlobalStore>(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('应用设置'),
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),

          // 路由模式设置
          if (showCard)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '路由模式',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: routeMode,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'auto', child: Text('自动选择')),
                        DropdownMenuItem(value: 'global', child: Text('全局代理')),
                        DropdownMenuItem(value: 'rule', child: Text('规则代理')),
                        DropdownMenuItem(value: 'direct', child: Text('直连模式')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          _saveRouteMode(value);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '提示：修改路由模式后需要重新连接才能生效',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 版本更新
          if (store.isLogin)
            ListTile(
              title: Text(checkLoading ? '正在检查中...' : '检查更新'),
              subtitle: Text('当前版本: $currentVersion'),
              leading: const Icon(Icons.update_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => checkLoading ? null : checkForUpdates(),
            ),

          // const Divider(),

          // 服务条款
          ListTile(
            title: const Text('服务条款'),
            leading: const Icon(Icons.description_outlined),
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

          // 隐私政策
          ListTile(
            title: const Text('隐私政策'),
            leading: const Icon(Icons.privacy_tip_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()),
              );
            },
          ),

          // 关于
          ListTile(
            title: const Text('关于'),
            leading: const Icon(Icons.info_outline),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showAboutDialog(),
          ),

          // const Divider(),

          // 退出登录
          if (store.isLogin)
            ListTile(
              title: const Text('退出登录'),
              leading: Icon(Icons.logout_outlined, color: colorScheme.error),
              textColor: colorScheme.error,
              onTap: () => logout(context),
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
          content: ListBody(
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  IconTheme(
                      data: themeData.iconTheme,
                      child: Image.asset('assets/images/app-logo.png',
                          width: 50, height: 50)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: ListBody(
                        children: <Widget>[
                          Text(p?.appName ?? '',
                              style: themeData.textTheme.headlineSmall),
                          Text('v$currentVersion',
                              style: themeData.textTheme.bodyMedium),
                          const SizedBox(height: 16.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const Text('感谢您使用我们的应用。如有任何问题或建议，请联系客服。'),
            ],
          ),
          scrollable: true,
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
                title: const Text('版本更新'),
                content: Text(
                    '有新版本可用！\n当前版本：$currentVersion，最新版本：$newVersion \n点击按钮即可下载。'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    onPressed: () {
                      // 跳转到下载链接
                      launchUrl(Uri.parse(downloadUrl ?? ''),
                          mode: LaunchMode.externalApplication);
                      Navigator.of(context).pop();
                    },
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
                title: const Text('版本更新'),
                content: Text('您的 ${p?.appName} APP 当前为最新版本！'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('我知道啦~'),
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
              title: const Text('错误'),
              content: Text('检查更新时出错：$e'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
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
          title: const Text('警告'),
          content: const Text('你真的要退出登录吗？'),
          actions: <Widget>[
            TextButton(
              child: const Text('取消'),
              onPressed: () {
                Navigator.of(context).pop(); // 关闭弹窗
              },
            ),
            TextButton(
              child: const Text('确定'),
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
            ),
          ],
        );
      },
    );
  }
}
