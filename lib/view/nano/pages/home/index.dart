import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/utils/navigation.dart';
import 'package:phantom/view/nano/widgets/connection_stats_card.dart';
import 'package:phantom/view/nano/widgets/faq_sheet.dart';
import 'package:phantom/view/nano/widgets/home_node_card.dart';
import 'package:phantom/view/nano/widgets/home_subscription_card.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/nano/widgets/nano_notice_bell.dart';
import 'package:phantom/view/nano/widgets/nano_notice_sheet.dart';
import 'package:phantom/view/nano/widgets/nano_update_pill.dart';
import 'package:phantom/view/nano/widgets/offline_banner.dart';
import 'package:phantom/view/nano/widgets/vpn_power_button.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences key for persisting VPN connection start time.
const _kVpnStartTimeMsKey = 'vpn_connection_start_time_ms';

/// 实时速率快照模型
class _TrafficData {
  final String downlink;
  final String uplink;

  const _TrafficData({required this.downlink, required this.uplink});

  static _TrafficData initial() =>
      const _TrafficData(downlink: '0 B/s', uplink: '0 B/s');
}

/// Nano 专属连接首页 (对齐 连接页面V20.html)
class NanoHomeView extends ConsumerStatefulWidget {
  const NanoHomeView({super.key});

  @override
  ConsumerState<NanoHomeView> createState() => _NanoHomeViewState();
}

class _NanoHomeViewState extends ConsumerState<NanoHomeView> {
  ProviderSubscription<HomeState>? _homeSubscription;
  ProviderSubscription<UpdateInfo?>? _updateSubscription;
  ProviderSubscription<int>? _sessionEpochSubscription;
  ProviderSubscription<SingboxStatus>? _statusSubscription;
  StreamSubscription<SingboxStats>? _statsSubscription;
  bool _isForceUpdateDialogShowing = false;

  // 运行计时器状态通知器
  late final ValueNotifier<Duration> _connectionDurationNotifier;
  Timer? _durationTimer;
  DateTime? _connectionStartTime;

  // 实时速率状态通知器
  late final ValueNotifier<_TrafficData> _trafficNotifier;

  @override
  void initState() {
    super.initState();
    _connectionDurationNotifier = ValueNotifier<Duration>(Duration.zero);
    _trafficNotifier = ValueNotifier<_TrafficData>(_TrafficData.initial());

    // 保持 autoDispose 的 homeControllerProvider 在页面生命周期内存活，
    // 防止 initHomeData() 在异步等待 updates.refresh() 期间因无监听而被提前销毁。
    _homeSubscription = ref.listenManual(homeControllerProvider, (_, _) {});

    _updateSubscription = ref.listenManual(
      updateControllerProvider.select((controller) => controller.state.data),
      (previous, next) {
        if (next?.forceUpdate == true &&
            (previous?.forceUpdate != true ||
                previous?.minVersion != next?.minVersion)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openUpdateDialog(next!, forceUpdate: true);
          });
        }
      },
      fireImmediately: true,
    );

    // 移动端从登录页以 context.go('/home') 返回时复用原有 NanoHomeView，
    // 需在会话轮次推进后重新触发首页初始化，确保跨登录态更新提示不丢失。
    _sessionEpochSubscription = ref.listenManual(sessionEpochProvider, (_, _) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(homeControllerProvider.notifier).initHomeData();
        }
      });
    });

    // 监听连接状态变更，驱动计时器与速率清零生命周期
    _statusSubscription = ref.listenManual(
      singboxStateProvider.select((controller) => controller.status),
      (previous, next) {
        final isRunning = next == const SingboxStatus.started();
        _handleStatusChange(
          isRunning,
          // starting -> started 为用户主动连接，必须从 0 开始计时；
          // 其余情况（冷启动 stopped -> started）为重新进入 App，恢复持久化时间。
          freshStart: previous == const SingboxStatus.starting(),
          // 仅真实断开（started/stopping -> stopped）才清除持久化时间，
          // 避免冷启动时 IPC 尚未重连产生的瞬时 stopped 误清。
          realStop:
              previous == const SingboxStatus.started() ||
              previous == const SingboxStatus.stopping(),
        );
      },
      fireImmediately: true,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(homeControllerProvider.notifier).initHomeData();
      }
    });
  }

  void _setupStatsSubscription() {
    _statsSubscription?.cancel();
    _statsSubscription = null;

    final sb = ref.read(singboxStateProvider);
    if (sb.status != const SingboxStatus.started()) return;

    try {
      _statsSubscription = sb.statsStream.listen(
        (stats) {
          if (!mounted) return;
          _trafficNotifier.value = _TrafficData(
            downlink: '${stats.formattedDownlink}/s',
            uplink: '${stats.formattedUplink}/s',
          );
        },
        onError: (err) {
          debugPrint('Singbox statsStream error: $err');
        },
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('Failed to start singbox statsStream: $e');
    }
  }

  void _handleStatusChange(
    bool isRunning, {
    bool freshStart = false,
    bool realStop = true,
  }) {
    if (isRunning) {
      _restoreOrStartTimer(freshStart: freshStart);
      _setupStatsSubscription();
    } else {
      _statsSubscription?.cancel();
      _statsSubscription = null;
      _durationTimer?.cancel();
      _durationTimer = null;
      _connectionStartTime = null;
      _connectionDurationNotifier.value = Duration.zero;
      _trafficNotifier.value = _TrafficData.initial();
      if (realStop) {
        SharedPreferences.getInstance().then(
          (prefs) => prefs.remove(_kVpnStartTimeMsKey),
        );
      }
    }
  }

  Future<void> _restoreOrStartTimer({required bool freshStart}) async {
    final prefs = await SharedPreferences.getInstance();
    if (freshStart) await prefs.remove(_kVpnStartTimeMsKey);
    final savedMs = prefs.getInt(_kVpnStartTimeMsKey);
    final now = DateTime.now();
    const maxAge = Duration(days: 30);

    if (savedMs != null) {
      final saved = DateTime.fromMillisecondsSinceEpoch(savedMs);
      if (now.difference(saved) < maxAge) {
        // Restore from persisted timestamp so timer continues from real start.
        _connectionStartTime = saved;
        _connectionDurationNotifier.value = now.difference(saved);
      } else {
        // Stale timestamp — treat as fresh start.
        await prefs.remove(_kVpnStartTimeMsKey);
        _connectionStartTime = null;
      }
    }

    if (_connectionStartTime == null) {
      _connectionStartTime = now;
      _connectionDurationNotifier.value = Duration.zero;
      await prefs.setInt(
          _kVpnStartTimeMsKey, now.millisecondsSinceEpoch);
    }

    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _connectionStartTime == null) return;
      _connectionDurationNotifier.value =
          DateTime.now().difference(_connectionStartTime!);
    });
  }

  Future<void> _openUpdateDialog(
    UpdateInfo info, {
    required bool forceUpdate,
  }) async {
    if (forceUpdate && _isForceUpdateDialogShowing) return;
    if (forceUpdate) _isForceUpdateDialogShowing = true;
    final fallbackVersion =
        ref.read(configurationControllerProvider).state.device?.version ?? '';
    try {
      await NanoUpdateDialog.show(
        context,
        currentVersion: info.currentVersion ?? fallbackVersion,
        newVersion: info.newVersion ?? '',
        downloadUrl: info.downloadUrl ?? '',
        targetUri: info.targetUri,
        forceUpdate: forceUpdate,
      );
    } finally {
      if (forceUpdate) {
        _isForceUpdateDialogShowing = false;
      }
    }
  }

  @override
  void dispose() {
    _homeSubscription?.close();
    _updateSubscription?.close();
    _sessionEpochSubscription?.close();
    _statusSubscription?.close();
    _statsSubscription?.cancel();
    _durationTimer?.cancel();
    _connectionDurationNotifier.dispose();
    _trafficNotifier.dispose();
    super.dispose();
  }

  Future<void> _handleToggleConnection() async {
    final status = ref.read(singboxStateProvider).status;
    if (status == const SingboxStatus.starting() ||
        status == const SingboxStatus.stopping()) {
      return;
    }

    final store = ref.read(globalStoreProvider);
    if (!store.isLogin && !store.isOfflineMode) {
      nanoNavigateToAuth(context, '/login', replace: false);
      return;
    }

    final connection = ref.read(singboxStateProvider);
    try {
      await connection.toggleService();
    } catch (e) {
      if (mounted) showErrorDialog(context, error: e);
    }
  }

  void _handleNodeCardTap(bool isRunning) {
    if (!isRunning) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(t.nodes.plsLaunch)),
        );
      return;
    }
    context.push('/nodes');
  }

  void _openFaqSheet() {
    final isDesktop =
        PlatformUtils.isDesktop || MediaQuery.sizeOf(context).width >= 640;
    if (isDesktop) {
      showDialog(
        context: context,
        useRootNavigator: false,
        builder: (context) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500, maxHeight: 680),
            child: const Material(
              color: Colors.transparent,
              child: NanoFaqSheet(isDialog: true),
            ),
          ),
        ),
      );
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const NanoFaqSheet(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(singboxStateProvider.select((s) => s.status));
    final selectedNode = ref.watch(
      singboxStateProvider.select((s) => s.selected),
    );
    final nodeDelay = ref.watch(
      singboxStateProvider.select((s) => s.nodeDelay),
    );
    final isOfflineMode = ref.watch(
      globalStoreProvider.select((s) => s.isOfflineMode),
    );
    final updateInfo = ref.watch(
      updateControllerProvider.select((controller) => controller.state.data),
    );

    final bool isRunning = status == const SingboxStatus.started();
    final bool isStarting = status == const SingboxStatus.starting();
    final bool isStopping = status == const SingboxStatus.stopping();
    final bool isTransitioning = isStarting || isStopping;

    // Status titles & descriptions matching HTML
    String statusTitle;
    String statusSubtitle;
    if (isRunning) {
      statusTitle = t.connection.connected;
      statusSubtitle = t.connection.connectedDesc;
    } else if (isStarting) {
      statusTitle = t.connection.connecting;
      statusSubtitle = t.connection.connectingDesc;
    } else if (isStopping) {
      statusTitle = t.connection.disconnecting;
      statusSubtitle = t.connection.disconnectingDesc;
    } else {
      statusTitle = t.connection.notConnected;
      statusSubtitle = t.connection.tapToConnectDesc;
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportHeight =
              constraints.hasBoundedHeight && constraints.maxHeight > 0
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height;
          final double gradientStop = viewportHeight > 340.0
              ? (340.0 / viewportHeight).clamp(0.0, 1.0)
              : 1.0;
          final Color gradientEndColor = viewportHeight > 340.0
              ? Colors.white
              : Color.lerp(
                  const Color(0xFFF2EDFF),
                  Colors.white,
                  (viewportHeight / 340.0).clamp(0.0, 1.0),
                )!;
          final bool isDesktopMode =
              PlatformUtils.isDesktop || constraints.maxWidth >= 540;
          final Widget body;
          if (isDesktopMode) {
            body = constraints.maxWidth >= 780
                ? _buildWideDesktopLayout(
                    constraints: constraints,
                    isRunning: isRunning,
                    isTransitioning: isTransitioning,
                    isStopping: isStopping,
                    statusTitle: statusTitle,
                    statusSubtitle: statusSubtitle,
                    selectedNode: selectedNode,
                    nodeDelay: nodeDelay,
                    isOfflineMode: isOfflineMode,
                    updateInfo: updateInfo,
                  )
                : _buildStandardDesktopLayout(
                    constraints: constraints,
                    isRunning: isRunning,
                    isTransitioning: isTransitioning,
                    isStopping: isStopping,
                    statusTitle: statusTitle,
                    statusSubtitle: statusSubtitle,
                    selectedNode: selectedNode,
                    nodeDelay: nodeDelay,
                    isOfflineMode: isOfflineMode,
                    updateInfo: updateInfo,
                  );
          } else {
            body = _buildMobileLayout(
              constraints: constraints,
              isRunning: isRunning,
              isTransitioning: isTransitioning,
              isStopping: isStopping,
              statusTitle: statusTitle,
              statusSubtitle: statusSubtitle,
              selectedNode: selectedNode,
              nodeDelay: nodeDelay,
              isOfflineMode: isOfflineMode,
              updateInfo: updateInfo,
            );
          }

          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // 对齐 连接页面V20.html: linear-gradient(180deg, #f2edff 0, #fff 340px)
                colors: [const Color(0xFFF2EDFF), gradientEndColor],
                stops: [0.0, gradientStop],
              ),
            ),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: body,
            ),
          );
        },
      ),
    );
  }

  void _showNotificationDialog() {
    final isDesktop =
        PlatformUtils.isDesktop || MediaQuery.sizeOf(context).width >= 640;
    if (isDesktop) {
      showDialog(
        context: context,
        useRootNavigator: false,
        builder: (context) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 560),
            child: const Material(
              color: Colors.transparent,
              child: NanoNoticeSheet(isDialog: true),
            ),
          ),
        ),
      );
    } else {
      showModalBottomSheet(
        context: context,
        useRootNavigator: false,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const NanoNoticeSheet(),
      );
    }
  }

  Widget _buildFaqButton() {
    return Tooltip(
      message: t.connection.faqTitle,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: _openFaqSheet,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFF6F2FF)],
              ),
              border: Border.all(color: const Color(0xD9DAD2F5), width: 1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x125239A0),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 19,
              height: 19,
              child: CustomPaint(painter: FaqIconPainter()),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({double topSpacing = 14.0, UpdateInfo? updateInfo}) {
    final topSafeArea = MediaQuery.paddingOf(context).top;
    final showUpdatePill = updateInfo?.hasUpdate == true;
    return Padding(
      padding: EdgeInsets.only(top: topSafeArea + topSpacing),
      child: Row(
        children: [
          NanoNoticeBell(onTap: _showNotificationDialog),
          Expanded(
            child: Center(
              child: showUpdatePill
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: NanoUpdatePill(
                        version: updateInfo?.newVersion,
                        onTap: () => _openUpdateDialog(
                          updateInfo!,
                          forceUpdate: updateInfo.forceUpdate,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          _buildFaqButton(),
        ],
      ),
    );
  }

  /// 自适应卡片间距（节点卡 ↔ 订阅卡，对齐 HTML 12px gap + 5px margin-top = 17px）
  /// 以 constraints.maxHeight 为基准，在 14–18px 间线性缩放
  static double _cardGap(BoxConstraints c) =>
      (c.maxHeight * 0.02).clamp(14.0, 18.0);

  /// 中间过渡间距（状态/统计栏 ↔ 节点卡片组）：
  /// - 连接前 (isRunning=false)：卡片自然紧随状态文字，基准 20~40px，温和呼吸伸展，不强行吸底；
  /// - 连接后 (isRunning=true)：统计栏已占据 ~84px，卡片被自然下推，中间保持自然的 16~24px。
  static double _middleGap(BoxConstraints c, {required bool isRunning}) {
    if (isRunning) {
      return (c.maxHeight * 0.022).clamp(16.0, 24.0);
    } else {
      return (c.maxHeight * 0.032).clamp(20.0, 40.0);
    }
  }

  /// 自适应内容区块间距（统计栏 ↔ 节点卡等）
  /// 以 constraints.maxHeight 为基准，在 14–28px 间线性缩放
  static double _sectionGap(BoxConstraints c) =>
      (c.maxHeight * 0.022).clamp(14.0, 28.0);

  /// 自适应列间距（宽屏双栏布局专用）
  /// 以 constraints.maxWidth 为基准，在 24–48px 间线性缩放
  static double _colGap(BoxConstraints c) =>
      (c.maxWidth * 0.04).clamp(24.0, 48.0);

  /// 桌面端标准窗口布局（540 <= 宽度 < 780，适配默认 900x630 窗口中 660px 的内容区）
  Widget _buildStandardDesktopLayout({
    required BoxConstraints constraints,
    required bool isRunning,
    required bool isTransitioning,
    required bool isStopping,
    required String statusTitle,
    required String statusSubtitle,
    required String selectedNode,
    required int nodeDelay,
    required bool isOfflineMode,
    required UpdateInfo? updateInfo,
  }) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── 0. Top Bar (Notifications, Update Pill & FAQ) ──
              _buildTopBar(topSpacing: 8.0, updateInfo: updateInfo),
              const SizedBox(height: 28),

              if (isOfflineMode) ...[
                const NanoOfflineBanner(),
                const SizedBox(height: 12),
              ],

              // ── 1. Connection Button ──
              Center(
                child: VpnStateButton(
                  size: 156,
                  isRunning: isRunning,
                  isTransitioning: isTransitioning,
                  onTap: _handleToggleConnection,
                ),
              ),
              const SizedBox(height: 18),

              // ── 2. Status Title & Subtitle ──
              Center(
                child: Column(
                  children: [
                    Text(
                      statusTitle,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF271C66),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      statusSubtitle,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF918BAB),
                      ),
                    ),
                  ],
                ),
              ),

              // ── 3. Connection Telemetry Bar (Always on Desktop) ──
              ValueListenableBuilder<Duration>(
                valueListenable: _connectionDurationNotifier,
                builder: (context, duration, _) {
                  return ValueListenableBuilder<_TrafficData>(
                    valueListenable: _trafficNotifier,
                    builder: (context, traffic, _) {
                      return ConnectionStatsBar(
                        duration: duration,
                        uploadSpeed: traffic.uplink,
                        downloadSpeed: traffic.downlink,
                        isVisible: true,
                        isActive: isRunning || isStopping,
                      );
                    },
                  );
                },
              ),

              SizedBox(height: _sectionGap(constraints)),

              // ── 4. Node Card ──
              HomeNodeCard(
                selectedNode: selectedNode,
                nodeDelay: nodeDelay,
                isRunning: isRunning,
                onTap: () => _handleNodeCardTap(isRunning),
              ),

              SizedBox(height: _cardGap(constraints)),

              // ── 5. Subscription Card ──
              const HomeSubscriptionCard(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  /// 桌面端宽屏双栏 Bento 布局（宽度 >= 780，窗口最大化或拉宽时完全展开）
  Widget _buildWideDesktopLayout({
    required BoxConstraints constraints,
    required bool isRunning,
    required bool isTransitioning,
    required bool isStopping,
    required String statusTitle,
    required String statusSubtitle,
    required String selectedNode,
    required int nodeDelay,
    required bool isOfflineMode,
    required UpdateInfo? updateInfo,
  }) {
    final hasBoundedHeight = constraints.hasBoundedHeight;
    final availableHeight = hasBoundedHeight
        ? math.max(0.0, constraints.maxHeight - 32.0)
        : 0.0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 960,
            minHeight: availableHeight,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopBar(topSpacing: 4.0, updateInfo: updateInfo),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // ── Left Column: Glassmorphic Hero Stage Card ──
                  Expanded(
                    flex: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFAFFFFFF),
                            Color(0xF7F9F6FF),
                            Color(0xF2F5EEFF),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xD9E2D8F8),
                          width: 1,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0E4F3991),
                            blurRadius: 18,
                            offset: Offset(0, 5),
                          ),
                          BoxShadow(
                            color: Color(0x084F3991),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: VpnStateButton(
                              size: 160,
                              isRunning: isRunning,
                              isTransitioning: isTransitioning,
                              onTap: _handleToggleConnection,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Center(
                            child: Column(
                              children: [
                                Text(
                                  statusTitle,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF271C66),
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  statusSubtitle,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    color: Color(0xFF918BAB),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          ValueListenableBuilder<Duration>(
                            valueListenable: _connectionDurationNotifier,
                            builder: (context, duration, _) {
                              return ValueListenableBuilder<_TrafficData>(
                                valueListenable: _trafficNotifier,
                                builder: (context, traffic, _) {
                                  return ConnectionStatsBar(
                                    duration: duration,
                                    uploadSpeed: traffic.uplink,
                                    downloadSpeed: traffic.downlink,
                                    isVisible: true,
                                    isActive: isRunning || isStopping,
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(width: _colGap(constraints)),

                  // ── Right Column: Nodes + Subscription Operations ──
                  Expanded(
                    flex: 6,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isOfflineMode) ...[
                          const NanoOfflineBanner(),
                          const SizedBox(height: 14),
                        ],
                        HomeNodeCard(
                          selectedNode: selectedNode,
                          nodeDelay: nodeDelay,
                          isRunning: isRunning,
                          onTap: () => _handleNodeCardTap(isRunning),
                        ),
                        SizedBox(height: _cardGap(constraints)),
                        const HomeSubscriptionCard(),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout({
    required BoxConstraints constraints,
    required bool isRunning,
    required bool isTransitioning,
    required bool isStopping,
    required String statusTitle,
    required String statusSubtitle,
    required String selectedNode,
    required int nodeDelay,
    required bool isOfflineMode,
    required UpdateInfo? updateInfo,
  }) {
    final bottomNavPadding = getFloatingBottomNavPadding(context, extra: 12.0);

    final hasBoundedHeight = constraints.hasBoundedHeight;
    final availableHeight = hasBoundedHeight
        ? math.max(0.0, constraints.maxHeight - bottomNavPadding)
        : 0.0;

    // 按钮标准尺寸对齐 HTML clamp(128px, 38vw, 156px)
    final screenWidth = MediaQuery.sizeOf(context).width;
    final buttonSize = (screenWidth * 0.38).clamp(144.0, 156.0);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottomNavPadding),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: availableHeight,
            maxWidth: 430,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── 1. Top Bar (.top in HTML with padding: calc(env(safe-area-inset-top) + 14px)) ──
                _buildTopBar(topSpacing: 14.0, updateInfo: updateInfo),

                if (isOfflineMode) ...[
                  const SizedBox(height: 12),
                  const NanoOfflineBanner(),
                ],

                // ── 2. Connection Button (.vw with margin: 38px auto 28px in HTML) ──
                const SizedBox(height: 30),
                Center(
                  child: VpnStateButton(
                    size: buttonSize,
                    isRunning: isRunning,
                    isTransitioning: isTransitioning,
                    onTap: _handleToggleConnection,
                  ),
                ),

                // ── 3. Status Text (.status with margin-top: -6px -> net 22px) ──
                const SizedBox(height: 22),
                Center(
                  child: Column(
                    children: [
                      Text(
                        statusTitle,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF271C66),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        statusSubtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF918BAB),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── 4. Live Stats Bar (.stats in HTML) ──
                ValueListenableBuilder<Duration>(
                  valueListenable: _connectionDurationNotifier,
                  builder: (context, duration, _) {
                    return ValueListenableBuilder<_TrafficData>(
                      valueListenable: _trafficNotifier,
                      builder: (context, traffic, _) {
                        return ConnectionStatsBar(
                          duration: duration,
                          uploadSpeed: traffic.uplink,
                          downloadSpeed: traffic.downlink,
                          isVisible: isRunning || isStopping,
                        );
                      },
                    );
                  },
                ),

                // ── 5. Middle Space (对齐 HTML：连接前自然聚拢，连接后平滑下推) ──
                AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  height: _middleGap(
                    constraints,
                    isRunning: isRunning || isStopping,
                  ),
                ),

                // ── 6. Content Section: Node Card + Subscription Card ──
                HomeNodeCard(
                  selectedNode: selectedNode,
                  nodeDelay: nodeDelay,
                  isRunning: isRunning,
                  onTap: () => _handleNodeCardTap(isRunning),
                ),
                SizedBox(height: _cardGap(constraints)),
                const HomeSubscriptionCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
