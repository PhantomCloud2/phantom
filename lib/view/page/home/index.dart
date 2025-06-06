import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/view/page/home/widget/stat.dart';
import 'package:phantom/view/page/my/invite/index.dart';
// import 'package:phantom/view/auth/login.dart';
import 'package:provider/provider.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/view/page/home/widget/subscribe.dart';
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
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('版本更新'),
          content: Text('有新版本可用。当前版本：$curV，最新版本：$newV 。点击按钮即可下载。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                // 跳转到下载链接
                launchUrl(Uri.parse(downloadUrl),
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

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    SingboxState sb = Provider.of<SingboxState>(context);
    final goRouter = GoRouter.of(context);
    final store = Provider.of<GlobalStore>(context);
    final sub = store.sub;
    final flowData = store.flowData;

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
        toolbarHeight: 0.0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center, // 垂直居中
          crossAxisAlignment: CrossAxisAlignment.center, // 水平居中
          children: [
            // Text('${sb.status}'),
            if (hasUpdate)
              FilledButton.icon(
                onPressed: () => _showUpdateDialog(
                    currentVersion ?? '', newVersion ?? '', downloadUrl ?? ''),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('发现新版本！'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.orange,
                ),
              ),
            if (store.isLogin) ...[
              if (store.stat.isNotEmpty) ...[
                const Stat(),
              ],
              const Spacer(),
              _buildToggleButton(context),
              // 弹窗方式
              // ElevatedButton(
              //     onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              //         builder: (BuildContext context) => const LoginPage())),
              //     child: const Text('登录')),
              const SizedBox(height: 15),
              Text(
                sb.status == const SingboxStatus.started()
                    ? '已连接'
                    : isLoading
                        ? '连接中'
                        : '未连接',
                style: TextStyle(
                    color: sb.status == const SingboxStatus.started()
                        ? theme.colorScheme.primary
                        : theme.colorScheme.secondary),
              ),
              const Spacer(),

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
                      Expanded(
                        child: sb.status == const SingboxStatus.started()
                            ? sb.buildGroupsList(theme)
                            : Card(
                                elevation: 0.0,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '节点选择',
                                        style: TextStyle(
                                          fontSize: theme
                                              .textTheme.titleMedium?.fontSize,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 10.0),
                                      const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.start,
                                        children: [
                                          Text(
                                            '未启动',
                                            style: TextStyle(
                                              fontSize: 26.0,
                                              // color: colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8.0),
                                      Text(
                                        '请先启动后再选择',
                                        style: TextStyle(
                                            fontSize: theme
                                                .textTheme.bodySmall?.fontSize,
                                            color: theme.colorScheme.secondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),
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
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: Card(
                                    elevation: 0.0,
                                    child: InkWell(
                                      onTap: () {
                                        goRouter.replace('/store');
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: const ListTile(
                                        contentPadding: EdgeInsets.symmetric(
                                            horizontal: 14.0),
                                        title: Text('升级套餐'),
                                        trailing:
                                            Icon(Icons.rocket_launch_outlined),
                                      ),
                                    )),
                              ),
                            ),
                            const SizedBox(height: 6.0),
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: Card(
                                  elevation: 0.0,
                                  child: InkWell(
                                    onTap: () {
                                      store.toggleBottomNav();
                                      Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const InvitePage()))
                                          .then((_) => store.toggleBottomNav());
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: const ListTile(
                                      contentPadding: EdgeInsets.symmetric(
                                          horizontal: 14.0),
                                      title: Text('邀请返利'),
                                      trailing: Icon(Icons.people_outline),
                                    ),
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
              ] else
                ...[]
            ] else ...[
              const Spacer(),
              IconButton.filled(
                icon: const Icon(Icons.connect_without_contact),
                onPressed: () => goRouter.push('/auth/login'),
                iconSize: connectIconSize,
                padding: const EdgeInsets.all(20.0),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.secondary,
                ),
              ),
              TextButton(
                onPressed: () => goRouter.push('/auth/login'),
                child: Text(
                  '请先登录 ~，戳我！',
                  style: TextStyle(color: theme.colorScheme.secondary),
                ),
              ),
              const SizedBox(
                width: double.infinity,
              ),
              const Spacer(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton(BuildContext context) {
    SingboxState sb = Provider.of<SingboxState>(context);
    final GlobalStore store = Provider.of<GlobalStore>(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;

    final now = DateTime.now().millisecondsSinceEpoch;
    final expAt =
        DateTime.fromMillisecondsSinceEpoch((store.sub?.expiredAt ?? 0) * 1000);
    final exp =
        ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();

    final isStarting = sb.status == const SingboxStatus.starting();
    final isStopping = sb.status == const SingboxStatus.stopping();
    final shouldDisableButton = isStopping || (sb.cd && !isStarting);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        boxShadow: [
          BoxShadow(
            color: isStared
                ? color.primary.withOpacity(0.5)
                : color.secondary.withOpacity(0.2), // 阴影颜色
            spreadRadius: 3, // 扩散半径
            blurRadius: 20, // 模糊半径
          ),
        ],
      ),
      child: IconButton.filled(
        icon: isLoading
            ? Stack(
                alignment: Alignment.center,
                children: [
                  // // 底层图标（半透明）
                  // Opacity(
                  //   opacity: 0.2,
                  //   child: Icon(
                  //     isStared ? Icons.public : Icons.public_off,
                  //     color: isStared ? color.primary : color.surface,
                  //   ),
                  // ),
                  // 上层进度指示器
                  SizedBox(
                    width: connectIconSize,
                    height: connectIconSize,
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: CircularProgressIndicator(
                        strokeWidth: 3.0,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isStared ? color.primary : color.surface,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Icon(isStared ? Icons.public : Icons.public_off),
        onPressed: shouldDisableButton
            ? null
            : () async {
                if (store.sub?.plan?.name.isEmpty == true || exp <= 0) {
                  showDialog(
                    context: context,
                    builder: (context) {
                      return AlertDialog(
                        title: const Text('错误'),
                        content: const Text('未购买套餐或套餐已过期！'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('取消'),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              context.go('/store');
                            },
                            child: const Text('购买新套餐'),
                          ),
                        ],
                      );
                    },
                  );
                } else {
                  // 倒计时启动，只有在非starting状态下才设置cd和延迟
                  if (!isStared && !isStarting) {
                    setState(() {
                      sb.cd = true;
                    });
                    print('isLoading: $isLoading');
                    await Future.delayed(const Duration(seconds: 1));
                  }
                  // 无论是什么状态，都调用toggleService
                  sb.toggleService();
                }
              },
        iconSize: connectIconSize,
        padding: const EdgeInsets.all(20.0),
        style: FilledButton.styleFrom(
          backgroundColor: isStared ? color.primary : color.secondary,
        ),
      ),
    );
  }
}
