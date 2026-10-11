import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/user.dart';
import 'package:phantom/view/page/home/question/index.dart';
import 'package:phantom/view/page/home/widget/data_card.dart';
import 'package:phantom/view/page/home/widget/stat.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/view/page/home/widget/connect_button.dart';
import 'package:phantom/services/update_service.dart';
import 'package:phantom/view/widget/disabled_when.dart';

class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  var isConnect = false;
  bool _hasFetchedStat = false;
  final double connectIconSize = 100.0;

  UpdateInfo? updateInfo;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasFetchedStat) {
      // 在页面切换时只调用一次
      final store = ref.read(globalStoreProvider);
      if (store.backendUrl.isEmpty) return;
      // 始终检查更新（无需登录）
      checkForUpdates();
      // 登录后再拉取用户相关数据
      if (store.isLogin) {
        store.fetchStat();
        store.fetchSubscription();
      }
      _hasFetchedStat = true; // 设置标志位为 true
    }
  }

  void checkForUpdates() async {
    final store = ref.read(globalStoreProvider);
    final info = await UpdateService.checkForUpdates(store);
    if (!mounted) return;
    setState(() {
      updateInfo = info;
    });

    if (info.forceUpdate) {
      UpdateService.showForceUpdateDialog(context, store, info);
    }
  }

  void toLogin(double w) {
    w > 768 ? context.go('/login') : context.push('/auth/login');
  }

  Widget _buildDataCard(
    BuildContext context,
    GlobalStore store,
    UserInfo? u,
    Subscribe? sub,
  ) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final expAt = DateTime.fromMillisecondsSinceEpoch(
      (sub?.expiredAt ?? 0) * 1000,
    );
    final exp = ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24))
        .floor();
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outline.withOpacity(0.2),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withOpacity(0.05),
            blurRadius: 2,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
        gradient: LinearGradient(
          colors: [colorScheme.onPrimary, colorScheme.surface],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: buildDataItem(
                context,
                t.my.planLevel,
                store.isOfflineMode
                    ? t.home.offlinePlan
                    : (store.isLogin
                        ? (sub?.plan?.name != null
                            ? '${sub?.plan?.name}'
                            : t.my.notPurchased)
                        : t.my.notPurchased),
                Icons.cloud_outlined,
                Colors.blue,
                store.isOfflineMode
                    ? null
                    : () {
                        context.go('/store');
                      },
              ),
            ),
            Container(
              width: 1,
              height: 60,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: colorScheme.outline.withOpacity(0.2),
                borderRadius: BorderRadius.circular(0.5),
              ),
            ),
            Expanded(
              child: store.isOfflineMode
                  ? buildDataItem(
                      context,
                      t.my.daysToExpire,
                      '--',
                      Icons.schedule_outlined,
                      Colors.grey,
                    )
                  : (store.isLogin
                      ? sub?.expiredAt == null
                          ? buildDataItem(
                              context,
                              t.my.daysToExpire,
                              t.my.permanentValid,
                              Icons.diamond_outlined,
                              const Color.fromARGB(255, 143, 24, 255),
                            )
                          : (sub?.plan != null && exp >= 0)
                          ? buildDataItem(
                              context,
                              t.my.daysToExpire,
                              '$exp ${t.my.days}',
                              Icons.schedule_outlined,
                              exp > 7 ? Colors.green : Colors.orange,
                            )
                          : buildDataItem(
                              context,
                              t.my.expired,
                              sub?.expiredAt == 0
                                  ? '0 ${t.my.days}'
                                  : '${exp.abs()} ${t.my.days}',
                              Icons.schedule_outlined,
                              Colors.red,
                            )
                      : buildDataItem(
                          context,
                          t.my.expTime,
                          t.my.expired,
                          Icons.schedule_outlined,
                          Colors.red,
                        )),
            ),
            Container(
              width: 1,
              height: 60,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: colorScheme.outline.withOpacity(0.2),
                borderRadius: BorderRadius.circular(0.5),
              ),
            ),
            Expanded(
              child: buildDataItem(
                context,
                t.my.remainingTraffic,
                store.isOfflineMode
                    ? '--'
                    : '${store.flowData['remainFlow']} GB',
                Icons.data_usage_outlined,
                colorScheme.secondary,
                store.isOfflineMode
                    ? null
                    : () {
                        store.fetchSubscription().then((_) {
                          setState(() {});
                        });
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 离线模式横幅：说明当前状态，并提供“重试联网”入口（退出离线模式并重新走启动流程）
  Widget _buildOfflineBanner(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.error.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 20,
            color: theme.colorScheme.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t.home.offlineBanner,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ref.read(globalStoreProvider).exitOfflineMode();
              context.go('/');
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(t.home.offlineRetry),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    SingboxState sb = ref.watch(singboxStateProvider);
    final store = ref.watch(globalStoreProvider);
    final sub = store.sub;
    final w = MediaQuery.of(context).size.width;
    // final h = MediaQuery.of(context).size.height;

    final bool isLoading =
        sb.status == const SingboxStatus.starting() ||
        sb.status == const SingboxStatus.stopping() ||
        sb.cd;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.primaryContainer.withOpacity(0.3),
        elevation: 0,
        automaticallyImplyLeading: false,
        leading:
            store.isLogin &&
                store.stat.isNotEmpty &&
                store.stat.length >= 2 &&
                (store.stat[0] != 0 || store.stat[1] != 0)
            ? IconButton(
                icon: const Icon(Icons.notifications_active_outlined),
                color: theme.colorScheme.error,
                tooltip: t.home.notify,
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(t.home.notify),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [Stat()],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(t.general.close),
                        ),
                      ],
                    ),
                  );
                },
              )
            : null,
        actions: [
          DisabledWhen(
            disabled: store.isOfflineMode,
            child: IconButton(
              tooltip: t.questions.pageTitle,
              onPressed: () {
                store.toggleBottomNav();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const QuestionsPage()),
                ).then((_) => store.toggleBottomNav());
              },
              icon: const Icon(Icons.help_outline_outlined),
            ),
          ),
        ],
      ),

      // backgroundColor: theme.colorScheme.primaryContainer.withOpacity(0.3),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 当屏幕高度小于520时启用滚动，防止小屏机型（如iPhone SE）在已连接状态下卡片溢出
            // 离线模式顶部多一条横幅，阈值相应加高
            final needsScroll =
                constraints.maxHeight < (store.isOfflineMode ? 580 : 520);
            final isWideScreen = constraints.maxWidth >= 528;
            final isVeryWideScreen = constraints.maxWidth >= 768;

            final maxWidth = isVeryWideScreen
                ? constraints.maxWidth * 0.6
                : constraints.maxWidth;

            Widget content = Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primaryContainer.withOpacity(0.3),
                    theme.colorScheme.primaryContainer.withOpacity(0.0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: SizedBox(
                    width: maxWidth,
                    child: Column(
                      mainAxisAlignment: needsScroll
                          ? MainAxisAlignment.start
                          : MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (store.isOfflineMode) ...[
                          _buildOfflineBanner(theme),
                          const SizedBox(height: 8),
                        ],
                        // 检查更新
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
                        if (store.isLogin || store.isOfflineMode) ...[
                          if (!needsScroll)
                            const Spacer()
                          else
                            const SizedBox(height: 20),

                          // 连接按钮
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
                                  : theme.colorScheme.secondary,
                            ),
                          ),

                          // Text('isGlobalMode：${AppSettings.isGlobalMode.value}'),
                          if (needsScroll)
                            const SizedBox(height: 20)
                          else
                            const Spacer(),

                          // if (sub != null && false)
                          //   Opacity(
                          //     opacity: isStared ? 0.5 : 1.0,
                          //     child: IgnorePointer(
                          //       ignoring: isStared,
                          //       child: buildToggleModeTabs(context, setState),
                          //     ),
                          //   ),
                          const SizedBox(height: 12),

                          // 流量统计信息
                          // sb.status == const SingboxStatus.started()
                          //     ? sb.buildStatsInfo(context)
                          //     : const SizedBox(),
                          // 离线模式下节点卡片保持完全可点击；订阅卡片置灰
                          if (sb.status == const SingboxStatus.started())
                            sb.selectNodeCard(context),
                          const SizedBox(height: 8.0),
                          DisabledWhen(
                            disabled: store.isOfflineMode,
                            child: _buildDataCard(
                              context,
                              store,
                              store.userInfo,
                              sub,
                            ),
                          ),
                          // const SizedBox(height: 6.0),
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
                              style: TextStyle(
                                color: theme.colorScheme.secondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: double.infinity),
                          if (!needsScroll) const Spacer(),
                          if (needsScroll) const SizedBox(height: 40),
                        ],
                        SizedBox(height: (isWideScreen ? 4 : 30)),
                      ],
                    ),
                  ),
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
