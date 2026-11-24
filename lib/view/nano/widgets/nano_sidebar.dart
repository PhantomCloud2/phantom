import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/my_effects.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/routes.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/view/shared/widgets/user_avatar.dart';

/// Nano 专属桌面端浅色紫韵侧边栏
class NanoSidebar extends ConsumerStatefulWidget {
  final int selectedIndex;

  const NanoSidebar({super.key, required this.selectedIndex});

  @override
  ConsumerState<NanoSidebar> createState() => _NanoSidebarState();
}

class _NanoSidebarState extends ConsumerState<NanoSidebar> {
  PackageInfo? _pkgInfo;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _pkgInfo = info);
    } catch (_) {
      // 测试环境或平台插件未注册时静默跳过版本展示
    }
  }

  List<NanoNavItem> _buildNavItems(bool isLogin) {
    final middleItems = isLogin
        ? [
            NanoNavItem(
              index: 0,
              icon: Icons.shopping_bag_outlined,
              activeIcon: Icons.shopping_bag_rounded,
              label: t.menu.store,
            ),
            NanoNavItem(
              index: 9,
              icon: Icons.card_giftcard_outlined,
              activeIcon: Icons.card_giftcard_rounded,
              label: t.menu.invite,
            ),
            NanoNavItem(
              index: 10,
              icon: Icons.emoji_events_outlined,
              activeIcon: Icons.emoji_events_rounded,
              label: t.menu.dailyCheckIn,
            ),
            NanoNavItem(
              index: 11,
              icon: Icons.more_horiz_rounded,
              activeIcon: Icons.more_horiz_rounded,
              label: t.menu.more.title,
            ),
          ]
        : [
            NanoNavItem(
              index: 3,
              icon: Icons.login_rounded,
              activeIcon: Icons.login_rounded,
              label: t.auth.login.pageTitle,
            ),
            NanoNavItem(
              index: 4,
              icon: Icons.person_add_alt_outlined,
              activeIcon: Icons.person_add_alt_rounded,
              label: t.auth.register.pageTitle,
            ),
            NanoNavItem(
              index: 5,
              icon: Icons.lock_outline_rounded,
              activeIcon: Icons.lock_rounded,
              label: t.auth.reset.pageTitle,
            ),
          ];

    return [
      NanoNavItem(
        index: 1,
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: t.menu.home,
      ),
      ...middleItems,
      NanoNavItem(
        index: 8,
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
        label: t.menu.settings,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isLogin = ref.watch(globalStoreProvider.select((s) => s.isLogin));
    final selectedIndex = widget.selectedIndex;
    final items = _buildNavItems(isLogin);

    return RepaintBoundary(
      child: Container(
        width: 240,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFCFBFF), Color(0xFFF6F3FE)],
          ),
          border: Border(
            right: BorderSide(color: Color(0xFFEAE6F5), width: 1.0),
          ),
        ),
        child: Stack(
          children: [
            // 底部装饰性半透明紫韵流动波浪
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 156,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _SidebarWavePainter()),
                ),
              ),
            ),

            // 侧边栏前景交互内容
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 14),

                  // ── 顶部订阅与流量摘要卡片（无 Logo 标题栏，直接展示） ──
                  _SidebarSubscriptionCard(
                    isSelected: selectedIndex == 2,
                    onTap: () => context.go('/account'),
                  ),

                  const SizedBox(height: 12),

                  // ── 导航菜单列表 ──
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, idx) {
                        final item = items[idx];
                        return _SidebarNavItem(
                          item: item,
                          isSelected: selectedIndex == item.index,
                          onTap: () {
                            final target = nanoPaths[item.index];
                            if (target != null) {
                              context.go(target);
                            }
                          },
                        );
                      },
                    ),
                  ),

                  // ── 版本号信息 ──
                  if (_pkgInfo != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                      child: Text(
                        '${t.menu.version}: v${_pkgInfo!.version}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF7D7896),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarBadgeStyle {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _SidebarBadgeStyle({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });
}

class _SubscriptionSummary {
  final String? avatarUrl;
  final String? userEmail;
  final String title;
  final _SidebarBadgeStyle? badge;
  final String? expiryDateText;
  final String emptySubtitle;
  final String remainValue;
  final String? remainUnit;
  final String deviceValue;
  final String? deviceUnit;
  final String expireDaysValue;

  const _SubscriptionSummary({
    required this.avatarUrl,
    required this.userEmail,
    required this.title,
    required this.badge,
    required this.expiryDateText,
    required this.emptySubtitle,
    required this.remainValue,
    required this.remainUnit,
    required this.deviceValue,
    required this.deviceUnit,
    required this.expireDaysValue,
  });

  static String _fmtTraffic(double value) {
    final safe = value < 0 ? 0.0 : value;
    final rounded = (safe * 10).round() / 10.0;
    return rounded >= 1000
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(1);
  }

  factory _SubscriptionSummary.resolve({
    required bool isLogin,
    required bool isOffline,
    required bool isPermanent,
    required int? remainingDays,
    required String? userEmail,
    required String? avatarUrl,
    required int? subPlanId,
    required Plan? subPlan,
    required int? subExpiredAt,
    required int? userExpiredAt,
    required int? userPlanId,
    required double? totalFlow,
    required double? remainFlow,
    required List<Plan>? catalogPlans,
  }) {
    final effectiveAvatar = isLogin && !isOffline ? avatarUrl : null;
    final hasPlan =
        (subPlan?.name.isNotEmpty ?? false) ||
        (subPlanId ?? 0) > 0 ||
        (userPlanId ?? 0) > 0;

    // 离线、未登录、未购买套餐三类非活跃状态统一收口，避免重复分支
    if (isOffline || !isLogin || !hasPlan) {
      return _SubscriptionSummary(
        avatarUrl: effectiveAvatar,
        userEmail: userEmail,
        title: isOffline
            ? t.home.offlinePlan
            : (!isLogin ? t.auth.notLogin : t.my.notPurchased),
        badge: isOffline
            ? _SidebarBadgeStyle(
                label: t.splash.offlineMode,
                bgColor: const Color(0xFFF1EEFF),
                textColor: const Color(0xFF6F32E8),
              )
            : null,
        expiryDateText: null,
        emptySubtitle: isOffline
            ? t.splash.offlineMode
            : (!isLogin ? t.menu.needLogin : t.my.noBuy),
        remainValue: '--',
        remainUnit: null,
        deviceValue: '--',
        deviceUnit: null,
        expireDaysValue: '--',
      );
    }

    final planName = (subPlan?.name != null && subPlan!.name.isNotEmpty)
        ? subPlan.name
        : t.my.notPurchased;

    final int? rawExpiredAt = subExpiredAt ?? userExpiredAt;
    final bool hasPositiveExpiredAt = rawExpiredAt != null && rawExpiredAt > 0;
    final int nowMs = DateTime.now().millisecondsSinceEpoch;

    final bool isExpired;
    if (isPermanent) {
      isExpired = false;
    } else if (rawExpiredAt != null) {
      isExpired = hasPositiveExpiredAt
          ? rawExpiredAt * 1000 <= nowMs
          : true;
    } else {
      isExpired = remainingDays != null && remainingDays < 0;
    }

    final bool hasTotalFlow = totalFlow != null && totalFlow > 0;
    final double safeRemain = hasTotalFlow
        ? (remainFlow != null && remainFlow >= 0 ? remainFlow : 0.0)
        : 0.0;
    final bool isLow =
        !isExpired && hasTotalFlow && (safeRemain / totalFlow) <= 0.2;

    final _SidebarBadgeStyle badge;
    if (isExpired) {
      badge = _SidebarBadgeStyle(
        label: t.my.expired,
        bgColor: const Color(0xFFFEE2E2),
        textColor: const Color(0xFFB91C1C),
      );
    } else if (isLow) {
      badge = _SidebarBadgeStyle(
        label: t.connection.trafficLow,
        bgColor: const Color(0xFFFEF3C7),
        textColor: const Color(0xFFB45309),
      );
    } else {
      badge = _SidebarBadgeStyle(
        label: t.menu.inUse,
        bgColor: const Color(0xFFDCFCE7),
        textColor: const Color(0xFF15803D),
      );
    }

    final int? effectiveDays =
        remainingDays ??
        (hasPositiveExpiredAt
            ? ((rawExpiredAt * 1000 - nowMs) / Duration.millisecondsPerDay)
                  .floor()
            : null);

    final String? expiryDateText;
    final String expireDaysValue;
    if (isPermanent) {
      expiryDateText = t.my.permanentValid;
      expireDaysValue = t.my.permanentValid;
    } else if (isExpired) {
      expiryDateText = hasPositiveExpiredAt
          ? _formatDate(rawExpiredAt)
          : t.my.expired;
      expireDaysValue = t.my.expired;
    } else {
      expiryDateText = hasPositiveExpiredAt
          ? _formatDate(rawExpiredAt)
          : (effectiveDays != null && effectiveDays >= 0
                ? '$effectiveDays${t.my.days}'
                : null);
      expireDaysValue = (effectiveDays != null && effectiveDays >= 0)
          ? '$effectiveDays${t.my.days}'
          : '--';
    }

    final int? deviceCount = NanoPlanMeta.resolveDevices(
      subPlan,
      isLogin: isLogin,
      isOffline: isOffline,
      planId: subPlanId ?? userPlanId,
      catalogPlans: catalogPlans,
    );

    return _SubscriptionSummary(
      avatarUrl: effectiveAvatar,
      userEmail: userEmail,
      title: planName,
      badge: badge,
      expiryDateText: expiryDateText,
      emptySubtitle: t.my.noBuy,
      remainValue: hasTotalFlow ? _fmtTraffic(safeRemain) : '--',
      remainUnit: hasTotalFlow ? 'GB' : null,
      deviceValue: deviceCount != null ? '$deviceCount' : '--',
      deviceUnit: deviceCount != null
          ? (LocaleSettings.currentLocale == AppLocale.zhCn
                ? '台'
                : t.connection.availableDevices)
          : null,
      expireDaysValue: expireDaysValue,
    );
  }

  static String _formatDate(int seconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    final y = date.year.toString();
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class _SidebarSubscriptionCard extends ConsumerWidget {
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarSubscriptionCard({
    required this.isSelected,
    required this.onTap,
  });

  static const _expiryDateColor = Colors.white;
  static const _trafficIconColor = Color(0xFF6E59F2);
  static const _trafficTextColor = Color(0xFF1D1D1F);
  static const _deviceColor = Color(0xFF3B82F6);
  static const _expireColor = Color(0xFFE5484D);

  static const _headerRadius = BorderRadius.vertical(
    top: Radius.circular(15),
    bottom: Radius.circular(14),
  );

  static const _metricDivider = VerticalDivider(
    width: 1,
    thickness: 1,
    indent: 4,
    endIndent: 4,
    color: Color(0xFFE9E5F4),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(
      globalStoreProvider.select((s) {
        final f = s.flowData;
        return (
          isLogin: s.isLogin,
          isOffline: s.isOfflineMode,
          isPermanent: s.isSubPermanent,
          remainingDays: s.subRemainingDays,
          userEmail: s.userInfo?.email,
          avatarUrl: s.displayAvatarUrl,
          subPlanId: s.sub?.planId,
          subPlan: s.sub?.plan,
          subExpiredAt: s.sub?.expiredAt,
          userExpiredAt: s.userInfo?.expiredAt,
          userPlanId: s.userInfo?.planId,
          totalFlow: f['totalFlow'],
          remainFlow: f['remainFlow'],
        );
      }),
    );

    final catalogPlans = ref.read(catalogControllerProvider.exists)
        ? ref.watch(catalogControllerProvider.select((c) => c.state.data))
        : null;

    final summary = _SubscriptionSummary.resolve(
      isLogin: snap.isLogin,
      isOffline: snap.isOffline,
      isPermanent: snap.isPermanent,
      remainingDays: snap.remainingDays,
      userEmail: snap.userEmail,
      avatarUrl: snap.avatarUrl,
      subPlanId: snap.subPlanId,
      subPlan: snap.subPlan,
      subExpiredAt: snap.subExpiredAt,
      userExpiredAt: snap.userExpiredAt,
      userPlanId: snap.userPlanId,
      totalFlow: snap.totalFlow,
      remainFlow: snap.remainFlow,
      catalogPlans: catalogPlans,
    );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? const Color(0xFF7C5CF5)
              : const Color(0xFFEAE6F5),
          width: isSelected ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F4D3499),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
          BoxShadow(
            color: Color(0x064D3499),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── 上层：淡紫渐变头像、套餐与到期信息（点击跳转个人中心） ──
          DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF7C5CF5),
                  Color(0xFF9677F9),
                  Color(0xFFBBA4FC),
                ],
              ),
              borderRadius: _headerRadius,
              boxShadow: [
                BoxShadow(
                  color: Color(0x1F6F32E8),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: _headerRadius,
              child: InkWell(
                onTap: onTap,
                borderRadius: _headerRadius,
                hoverColor: const Color(0x14FFFFFF),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 12, 8, 12),
                  child: Row(
                    children: [
                      _SidebarAvatarHalo(
                        avatarUrl: summary.avatarUrl,
                        seed: summary.userEmail,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    summary.title,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      height: 1.15,
                                      shadows: [
                                        Shadow(
                                          color: Color(0x3D1E0564),
                                          offset: Offset(0, 1),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (summary.badge != null) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: summary.badge!.bgColor,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      summary.badge!.label,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: summary.badge!.textColor,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (summary.expiryDateText != null)
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${t.my.expTime} ',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFEDE7FF),
                                      ),
                                    ),
                                    TextSpan(
                                      text: summary.expiryDateText,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _expiryDateColor,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            else
                              Text(
                                summary.emptySubtitle,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFEDE7FF),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: Color(0xE6FFFFFF),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── 下层：三列紧凑统计（剩余流量 / 设备数 / 到期天数） ──
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _SidebarMetricCell(
                      tooltip: t.my.remainingTraffic,
                      icon: const _DatabaseIcon(color: _trafficIconColor),
                      value: summary.remainValue,
                      unit: summary.remainUnit,
                      valueColor: _trafficTextColor,
                    ),
                  ),
                  _metricDivider,
                  Expanded(
                    child: _SidebarMetricCell(
                      tooltip: t.connection.availableDevices,
                      icon: const Icon(
                        Icons.devices_rounded,
                        size: 16,
                        color: _deviceColor,
                      ),
                      value: summary.deviceValue,
                      unit: summary.deviceUnit,
                      valueColor: _deviceColor,
                    ),
                  ),
                  _metricDivider,
                  Expanded(
                    child: _SidebarMetricCell(
                      tooltip: t.my.daysToExpire,
                      icon: const Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: _expireColor,
                      ),
                      value: summary.expireDaysValue,
                      valueColor: _expireColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 侧边栏头像特效：复用「我的」页顶部头像的磨砂流光环、旋转轨道彗星、闪烁星芒与气泡（不含皇冠）
class _SidebarAvatarHalo extends StatefulWidget {
  final String? avatarUrl;
  final String? seed;

  const _SidebarAvatarHalo({
    required this.avatarUrl,
    required this.seed,
  });

  @override
  State<_SidebarAvatarHalo> createState() => _SidebarAvatarHaloState();
}

class _SidebarAvatarHaloState extends State<_SidebarAvatarHalo>
    with SingleTickerProviderStateMixin {
  static const double _avatarSize = 40.0;
  static const double _gringInset = -3.0;
  static const double _gringSize = _avatarSize - _gringInset * 2; // 46
  static const double _fxSize = 61.0; // 128 × (40 / 84) ≈ 60.95
  static const double _fxInset = (_avatarSize - _fxSize) / 2; // -10.5

  final ValueNotifier<double> _clock = ValueNotifier<double>(0);
  late final Ticker _ticker;
  late final AvatarHaloFxPainter _haloFxPainter = AvatarHaloFxPainter(_clock);
  late final AvatarPendantFxPainter _pendantFxPainter = AvatarPendantFxPainter(
    _clock,
  );

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _clock.value = elapsed.inMicroseconds / 1e6,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _avatarSize,
      height: _avatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 1. 外层磨砂玻璃光圈 (.gring)
          Positioned(
            left: _gringInset,
            top: _gringInset,
            width: _gringSize,
            height: _gringSize,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x29FFFFFF),
                  border: Border.all(
                    color: const Color(0xD9FFFFFF),
                    width: 0.6,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x999673FF),
                      blurRadius: 9,
                    ),
                    BoxShadow(
                      color: Color(0x38461EAA),
                      blurRadius: 7,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. 旋转幻彩流光环 (.cr) + 贴边白细环 (.cr2) + 静态高光弧 (.hl)
          Positioned(
            left: _fxInset,
            top: _fxInset,
            width: _fxSize,
            height: _fxSize,
            child: IgnorePointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(painter: _haloFxPainter),
                  ),
                  const RepaintBoundary(
                    child: CustomPaint(painter: AvatarHaloPainter()),
                  ),
                ],
              ),
            ),
          ),

          // 3. 核心圆形头像
          Container(
            width: _avatarSize,
            height: _avatarSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x4D461EAA),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: UserAvatar(
              avatarUrl: widget.avatarUrl,
              seed: widget.seed,
              radius: 18.5,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              fallback: const Icon(
                Icons.person_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),

          // 4. 外围挂件特效 (.pd：8s 旋转轨道+彗星点+6 星芒+3 气泡，无皇冠)
          Positioned(
            left: _fxInset,
            top: _fxInset,
            width: _fxSize,
            height: _fxSize,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _pendantFxPainter),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarMetricCell extends StatelessWidget {
  final String tooltip;
  final Widget icon;
  final String value;
  final String? unit;
  final Color valueColor;

  const _SidebarMetricCell({
    required this.tooltip,
    required this.icon,
    required this.value,
    this.unit,
    this.valueColor = const Color(0xFF1D1D1F),
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = value == '--'
        ? const Color(0xFF8E8EA9)
        : valueColor;

    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(height: 18, child: Center(child: icon)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: effectiveColor,
                  height: 1.15,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
              ),
            ),
            if (unit != null) ...[
              const SizedBox(height: 1),
              Text(
                unit!,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: effectiveColor.withValues(alpha: 0.85),
                  height: 1.15,
                ),
                maxLines: 1,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 精简矢量数据库图标（对应左列剩余流量标识）
class _DatabaseIcon extends StatelessWidget {
  final Color color;

  const _DatabaseIcon({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 15,
      height: 15,
      child: CustomPaint(painter: _DatabaseIconPainter(color)),
    );
  }
}

class _DatabaseIconPainter extends CustomPainter {
  final Color color;

  const _DatabaseIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final topRect = Rect.fromLTWH(w * 0.14, h * 0.12, w * 0.72, h * 0.28);
    canvas.drawOval(topRect, stroke);

    final leftX = w * 0.14;
    final rightX = w * 0.86;
    canvas.drawLine(Offset(leftX, h * 0.26), Offset(leftX, h * 0.78), stroke);
    canvas.drawLine(Offset(rightX, h * 0.26), Offset(rightX, h * 0.78), stroke);

    final midArc = Path()
      ..moveTo(leftX, h * 0.52)
      ..quadraticBezierTo(w * 0.5, h * 0.68, rightX, h * 0.52);
    canvas.drawPath(midArc, stroke);

    final botArc = Path()
      ..moveTo(leftX, h * 0.78)
      ..quadraticBezierTo(w * 0.5, h * 0.94, rightX, h * 0.78);
    canvas.drawPath(botArc, stroke);
  }

  @override
  bool shouldRepaint(covariant _DatabaseIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SidebarNavItem extends StatelessWidget {
  final NanoNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  static const _activeGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF6B2EE8), Color(0xFF8C67F7), Color(0xFFC8B5FF)],
    stops: [0.0, 0.45, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final icon = isSelected ? item.activeIcon : item.icon;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: isSelected ? _activeGradient : null,
          borderRadius: BorderRadius.circular(14),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: Color(0x406F32E8),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            hoverColor: isSelected
                ? Colors.transparent
                : const Color(0x0D6F32E8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 21,
                    color: isSelected ? Colors.white : const Color(0xFF7869A8),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF2A2550),
                        height: 1.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isSelected)
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Color(0xFF4F34A3),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 侧边栏底部半透明紫白色流动波浪装饰绘制器
class _SidebarWavePainter extends CustomPainter {
  const _SidebarWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 第一层：右下方较宽的柔紫波浪底影
    final waveBack = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.25, h * 0.48, w * 0.52, h * 0.20, w * 0.85, h * 0.08)
      ..quadraticBezierTo(w * 0.96, h * 0.04, w, h * 0.08)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      waveBack,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0x4DD2C2FF), Color(0x28E5DCFF), Color(0x14F4F0FF)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // 第二层：中景丝带弧面（顶部高光曲线与填充弧面共用同一条路径）
    final midTopCurve = Path()
      ..moveTo(0, h * 0.44)
      ..cubicTo(w * 0.26, h * 0.30, w * 0.44, h * 0.70, w * 0.72, h * 0.56)
      ..cubicTo(w * 0.88, h * 0.48, w * 0.94, h * 0.28, w, h * 0.26);

    final waveMid = Path.from(midTopCurve)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      waveMid,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x52C9B6FF), Color(0x36DDD1FF), Color(0x18F6F3FE)],
        ).createShader(Rect.fromLTWH(0, h * 0.2, w, h * 0.8)),
    );

    // 第三层：右下高光柔白叠浪
    final waveFront = Path()
      ..moveTo(w * 0.16, h)
      ..cubicTo(w * 0.38, h * 0.76, w * 0.58, h * 0.34, w * 0.90, h * 0.28)
      ..quadraticBezierTo(w * 0.96, h * 0.27, w, h * 0.32)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      waveFront,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x88FFFFFF), Color(0x44EAE3FF), Color(0x22F6F3FE)],
        ).createShader(Rect.fromLTWH(0, h * 0.25, w, h * 0.75)),
    );

    // 丝带顶部柔和镜面高光线
    canvas.drawPath(
      midTopCurve,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0x00FFFFFF), Color(0xAAFFFFFF), Color(0x33FFFFFF)],
        ).createShader(Rect.fromLTWH(0, h * 0.25, w, h * 0.5)),
    );
  }

  @override
  bool shouldRepaint(covariant _SidebarWavePainter oldDelegate) => false;
}
