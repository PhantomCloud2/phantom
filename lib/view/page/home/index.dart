import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/core/model/optional_range.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
// import 'package:phantom/store/localStorage.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/view/page/home/widget/sb_stat.dart';
import 'package:phantom/view/page/home/widget/stat.dart';
import 'package:phantom/view/page/my/invite/index.dart';
// import 'package:phantom/view/auth/login.dart';
import 'package:provider/provider.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/view/page/home/widget/subscribe.dart';
import 'package:phantom/view/page/home/widget/connect_button.dart';
import 'dart:io';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  var isConnect = false;
  bool _hasFetchedStat = false;
  final double connectIconSize = 86.0;

  String? currentVersion = '';
  String? newVersion = '';
  String? downloadUrl = '';

  bool hasUpdate = false;

  bool isStared = false;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasFetchedStat) {
      // 在页面切换时只调用一次
      final store = Provider.of<GlobalStore>(
        context,
      );
      if (store.backendUrl.isEmpty) return;
      if (!store.isLogin) return;
      store.fetchStat();
      store.fetchSubscription();
      checkForUpdates();
      _hasFetchedStat = true; // 设置标志位为 true
    }
  }

  void checkForUpdates() async {
    final store = Provider.of<GlobalStore>(context, listen: false);
    if (store.v == null) await store.fetchVersion();
    final cur = await PackageInfo.fromPlatform();
    currentVersion = cur.version;

    final info = await DeviceInfoPlugin().deviceInfo;
    // 判断当前系统
    final os = Platform.operatingSystem;
    final v = store.v?.firstWhere(
      (element) => element.name.toLowerCase() == os.toLowerCase(),
    );
    if (Platform.isAndroid) {
      var architecture = info.data['supportedAbis'].first;
      downloadUrl =
          v?.links.firstWhere((l) => l.architecture == architecture).url;
    } else if (Platform.isWindows) {
      downloadUrl = v?.links.first.url;
    } else if (Platform.isMacOS) {
      var architecture = info.data['arch'];
      downloadUrl =
          v?.links.firstWhere((l) => l.architecture == architecture).url;
    } else if (Platform.isIOS) {
      // TODO: 引导去 AppStore
    }

    newVersion = v?.version;
    if (downloadUrl == null) return;

    // 比较版本
    if (newVersion != null && newVersion != cur.version) {
      // 使用 addPostFrameCallback 确保在构建完成后显示弹窗
      // WidgetsBinding.instance.addPostFrameCallback((_) {
      //   _showUpdateDialog(
      //       currentVersion ?? '', newVersion ?? '', downloadUrl ?? '');
      // });
      setState(() {
        hasUpdate = true;
      });
    }
  }

  void _showUpdateDialog(String curV, String newV, String downloadUrl) {
    // TODO: 对接新的检查更新API
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            t.settings.support.update.dialogTitle,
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
                        t.settings.support.update.newVersion,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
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
              const SizedBox(height: 4),
              Text(
                '${t.settings.support.update.latestVersion}：$newVersion',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                t.settings.support.update.clickToDownload,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.general.cancel),
            ),
            FilledButton(
              onPressed: () {
                // 跳转到下载链接
                launchUrl(Uri.parse(downloadUrl),
                    mode: LaunchMode.externalApplication);
                Navigator.of(context).pop();
              },
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(t.settings.support.update.download),
            ),
          ],
        );
      },
    );
  }

  void toLogin(double w) {
    w > 768 ? context.go('/login') : context.push('/auth/login');
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final ThemeData theme = Theme.of(context);
    SingboxState sb = Provider.of<SingboxState>(context);
    final goRouter = GoRouter.of(context);
    final store = Provider.of<GlobalStore>(context);
    final sub = store.sub;
    final flowData = store.flowData;
    final w = MediaQuery.of(context).size.width;
    // final h = MediaQuery.of(context).size.height;

    setState(() {
      isLoading = (sb.status == const SingboxStatus.starting() ||
              sb.status == const SingboxStatus.stopping()) ||
          sb.cd;
      sb.cd = false;
      isStared = sb.status == const SingboxStatus.started();
    });

    // final isLoading = sb.status == const SingboxStatus.starting() ||
    //     sb.status == const SingboxStatus.stopping();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        toolbarHeight: 0.0,
      ),
      backgroundColor: theme.colorScheme.primaryContainer.withOpacity(0.3),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // 当屏幕高度小于600时启用滚动
          final needsScroll = constraints.maxHeight < 600;

          Widget content = Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              mainAxisAlignment: needsScroll
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (hasUpdate) ...[
                  FilledButton.icon(
                    onPressed: () => _showUpdateDialog(currentVersion ?? '',
                        newVersion ?? '', downloadUrl ?? ''),
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(t.settings.support.update.newVersion),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.orange,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (store.isLogin) ...[
                  if (store.stat.isNotEmpty) ...[
                    const Stat(),
                    const SizedBox(height: 20),
                  ],
                  if (!needsScroll) const Spacer(),
                  if (needsScroll) const SizedBox(height: 20),
                  ConnectButton(
                    iconSize: connectIconSize,
                    onStateChanged: () {
                      // 可以在这里添加状态变化的回调逻辑
                    },
                  ),
                  const SizedBox(height: 15),
                  Text(
                    // TODO: 断开连接loading
                    sb.status == const SingboxStatus.started()
                        ? t.connection.connected
                        : isLoading
                            ? t.connection.connecting
                            : t.connection.tapToConnect,
                    style: TextStyle(
                        fontSize: 16,
                        color: sb.status == const SingboxStatus.started()
                            ? theme.colorScheme.primary
                            : theme.colorScheme.secondary),
                  ),
                  if (!needsScroll) const Spacer(),
                  if (needsScroll) const SizedBox(height: 20),

                  // Text('isGlobalMode：${AppSettings.isGlobalMode.value}'),
                  Opacity(
                    opacity: isStared ? 0.5 : 1.0,
                    child: IgnorePointer(
                      ignoring: isStared,
                      child: buildToggleModeTabs(context, setState),
                    ),
                  ),

                  const SizedBox(height: 12),
                  // 流量统计信息
                  // sb.status == const SingboxStatus.started()
                  //     ? sb.buildStatsInfo(context)
                  //     : const SizedBox(),

                  if (sub != null) ...[
                    IntrinsicHeight(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // 节点选择
                          Expanded(child: sb.buildGroupsList(context)),
                          const SizedBox(width: 6.0),
                          // 订阅信息
                          Expanded(
                            child: buildSubscribeCard(context, sub, flowData),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    IntrinsicHeight(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              // mainAxisSize: MainAxisSize.max,
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  height: needsScroll ? 60 : null,
                                  child: Card(
                                      elevation: 0.0,
                                      color: theme.colorScheme.onPrimary,
                                      child: InkWell(
                                        onTap: () {
                                          goRouter.replace('/store');
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: ListTile(
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 14.0),
                                          title: Text(t.home.upgrade),
                                          trailing: const Icon(
                                              Icons.rocket_launch_outlined),
                                        ),
                                      )),
                                ),
                                const SizedBox(height: 6.0),
                                SizedBox(
                                  width: double.infinity,
                                  height: needsScroll ? 60 : null,
                                  child: Card(
                                    elevation: 0.0,
                                    color: theme.colorScheme.onPrimary,
                                    child: InkWell(
                                      onTap: () {
                                        if (w > 768) {
                                          goRouter.replace('/invite');
                                        } else {
                                          store.toggleBottomNav();
                                          Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const InvitePage())).then(
                                              (_) => store.toggleBottomNav());
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 14.0),
                                        title: Text(t.menu.more.invite),
                                        trailing:
                                            const Icon(Icons.card_giftcard),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6.0),
                          // TODO: 剩余流量不会自动更新
                          Expanded(
                            child: buildSubFlowCard(context, sub, flowData),
                          ),
                        ],
                      ),
                    ),
                  ]
                ] else ...[
                  if (!needsScroll) const Spacer(),
                  if (needsScroll) const SizedBox(height: 40),
                  IconButton.filled(
                    icon: const Icon(Icons.connect_without_contact),
                    onPressed: () => toLogin(w),
                    iconSize: connectIconSize,
                    padding: const EdgeInsets.all(20.0),
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.secondary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => toLogin(w),
                    child: Text(
                      t.home.needLogin,
                      style: TextStyle(color: theme.colorScheme.secondary),
                    ),
                  ),
                  const SizedBox(
                    width: double.infinity,
                  ),
                  if (!needsScroll) const Spacer(),
                  if (needsScroll) const SizedBox(height: 40),
                ],
                const SizedBox(height: 15),
              ],
            ),
          );

          return needsScroll
              ? SingleChildScrollView(
                  child: content,
                )
              : content;
        },
      ),
    );
  }
}
