import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import 'package:phantom/services/update_service.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  var isConnect = false;
  bool _hasFetchedStat = false;
  final double connectIconSize = 86.0;

  bool isStared = false;
  bool isLoading = false;

  UpdateInfo? updateInfo;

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
    final info = await UpdateService.checkForUpdates(store);
    setState(() {
      updateInfo = info;
    });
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
        backgroundColor: theme.colorScheme.primaryContainer.withOpacity(0.0),
        toolbarHeight: 0.0,
      ),
      backgroundColor: theme.colorScheme.primaryContainer.withOpacity(0.3),
      body: SafeArea(
        child: LayoutBuilder(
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
                  if (updateInfo?.hasUpdate == true) ...[
                    FilledButton.icon(
                      onPressed: () => UpdateService.showUpdateDialog(
                        context,
                        updateInfo?.currentVersion ?? '',
                        updateInfo?.newVersion ?? '',
                        updateInfo?.downloadUrl ?? '',
                      ),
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
                                          borderRadius:
                                              BorderRadius.circular(8),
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
                                                            const InvitePage()))
                                                .then((_) =>
                                                    store.toggleBottomNav());
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: ListTile(
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 14.0),
                                          title: Text(t.menu.invite),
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
      ),
    );
  }
}
