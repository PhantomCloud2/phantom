import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
// import 'package:phantom/store/localStorage.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/types/user.dart';
import 'package:phantom/view/page/home/widget/data_card.dart';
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

  Widget _buildDataCard(
      BuildContext context, GlobalStore store, UserInfo? u, Subscribe? sub) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final expAt =
        DateTime.fromMillisecondsSinceEpoch((sub?.expiredAt ?? 0) * 1000);
    final exp =
        ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: colorScheme.onPrimary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outline.withOpacity(0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        gradient: LinearGradient(
          colors: [
            colorScheme.onPrimary,
            colorScheme.surface,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: buildDataItem(
                    context,
                    t.my.planLevel,
                    store.isLogin
                        ? sub?.plan?.name != null
                            ? '${sub?.plan?.name}'
                            : t.my.notPurchased
                        : t.my.notPurchased,
                    Icons.cloud_outlined,
                    Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: sub?.expiredAt == null
                      ? buildDataItem(
                          context,
                          t.my.daysToExpire,
                          store.isLogin ? t.my.permanentValid : t.my.expired,
                          Icons.diamond_outlined,
                          const Color.fromARGB(255, 143, 24, 255),
                        )
                      : (sub?.plan != null && exp >= 0)
                          ? buildDataItem(
                              context,
                              t.my.daysToExpire,
                              '$exp ${t.my.days}',
                              Icons.today_outlined,
                              Colors.green,
                            )
                          : buildDataItem(
                              context,
                              t.my.expired,
                              sub?.expiredAt == 0
                                  ? '0 ${t.my.days}'
                                  : '${exp.abs()} ${t.my.days}',
                              Icons.today_outlined,
                              Colors.grey,
                            ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: buildDataItem(
                    context,
                    t.my.remainingTraffic,
                    '${store.flowData['remainFlow']} GB',
                    Icons.trending_up_outlined,
                    Colors.orange,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
      // backgroundColor: theme.colorScheme.primaryContainer.withOpacity(0.3),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 当屏幕高度小于600时启用滚动
            final needsScroll = constraints.maxHeight < 600;
            final maxWidth = constraints.maxWidth > 768
                ? constraints.maxWidth * 0.6
                : constraints.maxWidth;

            Widget content = Center(
              child: Padding(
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
                      if (!needsScroll)
                        const Spacer()
                      else
                        const SizedBox(height: 20),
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
                      // Text('isGlobalMode：${AppSettings.isGlobalMode.value}'),

                      if (needsScroll)
                        const SizedBox(height: 20)
                      else
                        const Spacer(),

                      if (sub != null && false)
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

                      SizedBox(
                        width: maxWidth,
                        child: Column(
                          children: [
                            if (sb.status == const SingboxStatus.started())
                              sb.selectNodeCard(context),
                            if (sub != null) ...[
                              // buildSubInfoCard(context, sub),
                              const SizedBox(height: 6.0),
                              _buildDataCard(
                                  context, store, store.userInfo, sub),

                              const SizedBox(height: 6.0),
                            ]
                          ],
                        ),
                      ),

                      if (sub != null) ...[
                        // IntrinsicHeight(
                        //   child: Row(
                        //     mainAxisAlignment: MainAxisAlignment.start,
                        //     crossAxisAlignment: CrossAxisAlignment.center,
                        //     children: [
                        //       // 订阅信息
                        //       Expanded(
                        //         child: buildSubscribeCard(context, sub, flowData),
                        //       ),

                        //       const SizedBox(width: 6.0),

                        //       Expanded(
                        //         child: const Text('1'),
                        //       ),
                        //     ],
                        //   ),
                        // ),
                      ] else ...[
                        const SizedBox(height: 6.0),
                        const Row()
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
              ),
            );

            return needsScroll
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: content,
                  )
                : content;
          },
        ),
      ),
    );
  }
}
