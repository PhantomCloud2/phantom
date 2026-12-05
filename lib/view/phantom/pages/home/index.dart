import 'dart:async';

import 'package:phantom/state/updates.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/phantom/pages/home/widget/connect_button.dart';
import 'package:phantom/view/phantom/pages/home/widget/offline_banner.dart';
import 'package:phantom/view/phantom/pages/home/widget/selected_node_card.dart';
import 'package:phantom/view/phantom/pages/home/widget/stat.dart';
import 'package:phantom/view/phantom/pages/home/widget/subscription_data_card.dart';
import 'package:phantom/view/shared/dialogs/update_dialog.dart';
import 'package:phantom/view/phantom/utils/auth_navigation.dart';
import 'package:phantom/view/shared/widgets/disabled_when.dart';

class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  ProviderSubscription<UpdateInfo?>? _updateSubscription;

  @override
  void initState() {
    super.initState();
    _updateSubscription = ref.listenManual(
      updateControllerProvider.select((controller) => controller.state.data),
      (previous, next) {
        if (next?.forceUpdate == true &&
            previous?.minVersion != next?.minVersion) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) showForceUpdateDialog(context, next!);
          });
        }
      },
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(homeControllerProvider.notifier).initHomeData();
        unawaited(
          ref.read(singboxStateProvider).restoreDesktopConnectionIfNeeded(),
        );
      }
    });
  }

  @override
  void dispose() {
    _updateSubscription?.close();
    super.dispose();
  }

  void toLogin() {
    navigateToAuth(context, '/login', replace: false);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final tokens = PhantomTokens.of(context);
    ref.watch(homeControllerProvider);
    final updateInfo = ref.watch(
      updateControllerProvider.select((controller) => controller.state.data),
    );
    final sb = ref.watch(singboxStateProvider);
    final store = ref.watch(globalStoreProvider);

    final bool isLoading =
        sb.status == const SingboxStatus.starting() ||
        sb.status == const SingboxStatus.stopping() ||
        sb.cd;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.primaryContainer.withValues(
          alpha: 0.3,
        ),
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: store.isLogin && store.hasPendingNotifications
            ? IconButton(
                icon: const Icon(Icons.notifications_active_outlined),
                color: theme.colorScheme.error,
                tooltip: t.home.notify,
                onPressed: () {
                  showDialog(
                    context: context,
                    useRootNavigator: false,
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
                context.push('/questions');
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
            final isWideScreen =
                constraints.maxWidth >= tokens.breakpointCompact;
            final isVeryWideScreen =
                constraints.maxWidth >= tokens.breakpointWide;

            final maxWidth = isVeryWideScreen
                ? constraints.maxWidth * 0.6
                : constraints.maxWidth;

            Widget content = Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                    theme.colorScheme.primaryContainer.withValues(alpha: 0.0),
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
                          const OfflineBanner(),
                          const SizedBox(height: 8),
                        ],
                        // 检查更新
                        if (updateInfo?.hasUpdate == true) ...[
                          FilledButton.icon(
                            onPressed: () => showAppUpdateDialog(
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
                            iconSize: tokens.connectButtonSize,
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

                          if (needsScroll)
                            const SizedBox(height: 20)
                          else
                            const Spacer(),

                          const SizedBox(height: 12),

                          // 离线模式下节点卡片保持完全可点击；订阅卡片置灰
                          if (sb.status == const SingboxStatus.started())
                            const SelectedNodeCard(),
                          const SizedBox(height: 8.0),
                          DisabledWhen(
                            disabled: store.isOfflineMode,
                            child: const SubscriptionDataCard(),
                          ),
                        ] else ...[
                          if (!needsScroll) const Spacer(),
                          if (needsScroll) const SizedBox(height: 40),
                          IconButton.filled(
                            icon: const Icon(Icons.connect_without_contact),
                            onPressed: toLogin,
                            iconSize: tokens.connectButtonSize,
                            padding: const EdgeInsets.all(20.0),
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.colorScheme.secondary,
                            ),
                          ),
                          TextButton(
                            onPressed: toLogin,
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
