import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/checkin.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/my_effects.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_layout_helpers.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';
import 'package:phantom/view/nano/widgets/nano_traffic_progress_bar.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/view/shared/presentation/hero_backgrounds.dart';
import 'package:phantom/view/shared/presentation/links.dart';

typedef _MyPageSnapshot = ({
  bool isLogin,
  bool isOffline,
  bool isPermanent,
  bool hasValidSubscription,
  int? subRemainingDays,
  String displayPlanName,
  String? avatarUrl,
  String? userEmail,
  int? userExpiredAt,
  int? userPlanId,
  Subscribe? sub,
  double? totalFlow,
  double? usedFlow,
  double? remainFlow,
});

/// Nano 专属个人中心页面（与 用户中心.html 视觉完全对齐，并深度自适应移动端与桌面端）
class NanoMyInfoPage extends ConsumerStatefulWidget {
  @visibleForTesting
  final ImageProvider? heroBackgroundImageOverride;

  const NanoMyInfoPage({super.key, this.heroBackgroundImageOverride});

  @override
  ConsumerState<NanoMyInfoPage> createState() => _NanoMyInfoPageState();
}

class _NanoMyInfoPageState extends ConsumerState<NanoMyInfoPage> {
  /// 动效统一 20fps 共享节流时钟（秒）。各绘制器通过 `repaint:` 监听，仅重绘自身图层。
  late final NanoThrottledClock _clock;
  PlanEdgePainter? _planEdgePainter;
  late final QuickCardFxPainter _checkinFxPainter;
  late final QuickCardFxPainter _inviteFxPainter;
  ExpireDotFxPainter? _expireDotPainter;
  ExpireDotStatus? _expireDotStatus;
  bool? _expireDotIsDark;
  ProviderSubscription<(bool, bool)>? _authSubscription;
  ProviderSubscription<int>? _sessionEpochSubscription;
  String? _lastBaseHeroUrl;
  String? _fallbackHeroUrl;
  final Set<String> _failedHeroUrls = <String>{};
  int _heroFallbackCount = 0;

  static const int _maxHeroFallbacks = 3;

  static const _heroScrimDecoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0x66000000),
        Color(0x33000000),
        Colors.transparent,
      ],
    ),
  );

  static const _checkinFx = QuickCardStyle(
    c1: Color(0xFF2DD4B0),
    c2: Color(0xFFB4F1E6),
    sweepDelay: 0,
    watermark: QuickWatermark.calendar,
    watermarkColor: Color(0xFF0F9D84),
  );
  static const _inviteFx = QuickCardStyle(
    c1: Color(0xFF7C5CF5),
    c2: Color(0xFFD6C9FF),
    sweepDelay: 2.2,
    watermark: QuickWatermark.share,
    watermarkColor: Color(0xFF7C5CF5),
  );

  @override
  void initState() {
    super.initState();
    _clock = NanoThrottledClock(targetFps: 20);
    final c = _clock.listenable;
    _checkinFxPainter = QuickCardFxPainter(c, _checkinFx);
    _inviteFxPainter = QuickCardFxPainter(c, _inviteFx);

    _authSubscription = ref.listenManual(
      globalStoreProvider.select((s) => (s.isLogin, s.isOfflineMode)),
      (prev, next) {
        if (next.$1 && !next.$2 && (prev == null || !prev.$1 || prev.$2)) {
          _scheduleCheckinStatusRefresh();
        }
      },
    );
    _sessionEpochSubscription = ref.listenManual(sessionEpochProvider, (_, _) {
      _scheduleCheckinStatusRefresh();
    });
    _scheduleCheckinStatusRefresh();
  }

  void _scheduleCheckinStatusRefresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshCheckinStatus();
    });
  }

  Future<void> _refreshCheckinStatus() async {
    final store = ref.read(globalStoreProvider);
    if (!store.isLogin || store.isOfflineMode) return;
    if (ref.read(configurationControllerProvider).state.backendUrl.isEmpty) {
      return;
    }
    final controller = ref.read(checkinControllerProvider);
    if (controller.state.loading) return;
    try {
      await controller.refresh();
    } catch (_) {
      // 静默忽略网络异常，避免在个人中心弹出错误提示
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 系统开启「减少动态效果」、TickerMode 关闭或深色模式下停止所有装饰动效
    final isDark = NanoPalette.of(context).isDark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final tickersEnabled = TickerMode.valuesOf(context).enabled;
    _clock.setEnabled(!isDark && !disableAnimations && tickersEnabled);
  }

  @override
  void dispose() {
    _authSubscription?.close();
    _sessionEpochSubscription?.close();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(
      globalStoreProvider.select((s) {
        final f = s.flowData;
        return (
          isLogin: s.isLogin,
          isOffline: s.isOfflineMode,
          isPermanent: s.isSubPermanent,
          hasValidSubscription: s.hasValidSubscription,
          subRemainingDays: s.subRemainingDays,
          displayPlanName: s.displayPlanName,
          avatarUrl: s.displayAvatarUrl,
          userEmail: s.userInfo?.email,
          userExpiredAt: s.userInfo?.expiredAt,
          userPlanId: s.userInfo?.planId,
          sub: s.sub,
          totalFlow: f['totalFlow'],
          usedFlow: f['usedFlow'],
          remainFlow: f['remainFlow'],
        );
      }),
    );

    final checkStatus = snap.isLogin && !snap.isOffline
        ? ref.watch(checkinControllerProvider.select((c) => c.state.data))
        : null;
    final showCheckinDot = checkStatus != null && !checkStatus.isCheckedInToday();
    final randomBg = ref.watch(
      randomBackgroundControllerProvider.select(
        (c) => (enabled: c.state, imageUrl: c.imageUrl),
      ),
    );
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);

    final p = NanoPalette.of(context);
    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : p.bgCanvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 640;
          final bottomNavPadding = isWide
              ? 48.0
              : getFloatingBottomNavPadding(context);

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 680 : 430),
                child: NanoAutoBottomSpacing(
                  viewportHeight: constraints.maxHeight,
                  bottomNavPadding: bottomNavPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── 顶部紫白梦幻渐变 Hero 用户信息区 ──
                      _buildHeroHeader(
                        context,
                        snap,
                        isWide: isWide,
                        showMobileHeroBg:
                            randomBg.enabled && !isWide && !showDesktopBg,
                        randomBgUrl: randomBg.imageUrl,
                      ),

                      // ── 浮动订阅套餐卡片（与 Hero 底部自然重叠融合，真实消除幽灵占位） ──
                      NanoOverlapShift(
                        offsetY: -38.0,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 20 : 16,
                          ),
                          child: Column(
                            children: [
                              _buildPlanCard(context, snap),
                              const SizedBox(height: 10),

                              // ── 快捷功能入口（每日签到 & 邀请赚钱） ──
                              _buildQuickCards(
                                context,
                                showCheckinDot: showCheckinDot,
                              ),
                              const SizedBox(height: 10),

                              // ── 下半部分功能列表（桌面与移动统一：单卡片，一行一个） ──
                              _buildFunctionList(
                                context,
                                isLogin: snap.isLogin,
                                isWide: isWide,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 1. Hero 头部（对齐 HTML 中的 .hero、.user、.av、.rg 光环、.crown 王冠与 .exp2 到期胶囊）
  // ===========================================================================
  Widget _buildHeroHeader(
    BuildContext context,
    _MyPageSnapshot snap, {
    required bool isWide,
    required bool showMobileHeroBg,
    required String randomBgUrl,
  }) {
    final topInset = MediaQuery.paddingOf(context).top;
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final heroRadius = isWide
        ? BorderRadius.circular(28)
        : const BorderRadius.vertical(bottom: Radius.circular(40));

    return Container(
      margin: isWide
          ? const EdgeInsets.fromLTRB(20, 16, 20, 0)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        borderRadius: heroRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF1E1348),
                  Color(0xFF2B1C63),
                  Color(0xFF372478),
                ]
              : const [
                  Color(0xFF7C5CF5),
                  Color(0xFF8F6CF8),
                  Color(0xFFA78BFA),
                ],
        ),
        boxShadow: isWide
            ? [
                BoxShadow(
                  color: isDark
                      ? const Color(0x47000000)
                      : const Color(0xFF7C5CF5).withValues(alpha: 0.18),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          // 装饰背景柔光渐变覆盖层（深色模式底部渐隐融入 #0E0B1C，避免白光洗亮）
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: heroRadius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [
                          Color(0x14A78BFF),
                          Color(0x6B0E0B1C),
                        ]
                      : const [
                          Color(0x0AFFFFFF),
                          Color(0x3DFFFFFF),
                        ],
                ),
              ),
            ),
          ),

          // 浅色模式 + 移动端 + 开启随机背景：加载旧版 Nano 随机背景头图，加载中或失败时自动回退显示下方渐变背景
          if (showMobileHeroBg && !isDark)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: heroRadius,
                    child: _buildMobileHeroBackground(p, randomBgUrl),
                  ),
                ),
              ),
            ),

          // 用户主体信息 Row
          Padding(
            padding: EdgeInsets.fromLTRB(
              isWide ? 28 : 22,
              topInset + (isWide ? 34 : 22),
              isWide ? 28 : 22,
              62,
            ),
            child: Row(
              children: [
                // 头像区（复用统一 NanoAvatarHalo，共享本页时钟零额外 Ticker）
                NanoAvatarHalo(
                  avatarUrl: snap.avatarUrl,
                  seed: snap.userEmail,
                  avatarSize: 84.0,
                  showCrown: true,
                  clock: _clock.listenable,
                ),
                const SizedBox(width: 20),

                // 用户邮箱与到期信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        snap.isOffline
                            ? t.splash.offlineMode
                            : (snap.isLogin
                                  ? (snap.userEmail ?? t.auth.notLogin)
                                  : t.menu.needLogin),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.2,
                          shadows: [
                            Shadow(
                              color: Color(0x4D1E0564),
                              offset: Offset(0, 2),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),

                      // 到期时间胶囊（.exp2）
                      _buildExpirePill(context, snap),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 浅色模式移动端随机头图背景层：
  /// - 使用按屏宽降采样的 [ResizeImage] 防止 5MB+ 原图在移动端解码 OOM / 超纹理上限；
  /// - 仅在首帧解码成功后显示图片与遮罩；
  /// - 失败时主动淘汰失效缓存并自动跨域名切换到图池下一张图（最多 3 次），全部失败后静默回退紫色渐变。
  Widget _buildMobileHeroBackground(NanoPalette p, String randomBgUrl) {
    if (_lastBaseHeroUrl != randomBgUrl) {
      _lastBaseHeroUrl = randomBgUrl;
      _fallbackHeroUrl = null;
      _failedHeroUrls.clear();
      _heroFallbackCount = 0;
    }

    final activeUrl = _fallbackHeroUrl ?? randomBgUrl;
    final ImageProvider provider;
    if (widget.heroBackgroundImageOverride != null) {
      provider = widget.heroBackgroundImageOverride!;
    } else {
      final logicalWidth = MediaQuery.sizeOf(context).width;
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final targetWidth = (logicalWidth * dpr).round().clamp(480, 1280);
      provider = ResizeImage.resizeIfNeeded(
        targetWidth,
        null,
        NetworkImage(activeUrl),
      );
    }

    return Image(
      image: provider,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) {
        if (widget.heroBackgroundImageOverride == null &&
            !_failedHeroUrls.contains(activeUrl)) {
          _failedHeroUrls.add(activeUrl);
          PaintingBinding.instance.imageCache.evict(provider);
          PaintingBinding.instance.imageCache.evict(NetworkImage(activeUrl));
          if (_heroFallbackCount < _maxHeroFallbacks) {
            final nextUrl = pickFallbackHeroBackgroundUrl(
              _failedHeroUrls,
              lastFailedUrl: activeUrl,
            );
            if (nextUrl != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted || _lastBaseHeroUrl != randomBgUrl) return;
                setState(() {
                  _heroFallbackCount++;
                  _fallbackHeroUrl = nextUrl;
                });
              });
            }
          }
        }
        return const SizedBox.shrink();
      },
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (!wasSynchronouslyLoaded && frame == null) {
          return const SizedBox.shrink();
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            child,
            // 顶部暗色可读性遮罩，确保亮色插画上白色状态栏、邮箱和头像光环依然清晰
            const DecoratedBox(decoration: _heroScrimDecoration),
            // 底部渐变融入页面浅色背景，还原旧版 Nano 个人中心头图融合效果
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 80,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      p.bgCanvas,
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 到期时间药丸胶囊（.exp2：动态外放着火 / 呼吸扩散光环 + 到期变红）
  Widget _buildExpirePill(
    BuildContext context,
    _MyPageSnapshot snap,
  ) {
    final bool isLogin = snap.isLogin;
    final bool isOffline = snap.isOffline;
    final bool isPermanent = snap.isPermanent;
    final bool hasValid = snap.hasValidSubscription;
    final sub = snap.sub;

    final int? rawExpiredAt = sub?.expiredAt ?? snap.userExpiredAt;
    final bool hasPlan = (sub?.plan?.name.isNotEmpty ?? false) ||
        (sub?.planId ?? 0) > 0 ||
        (snap.userPlanId ?? 0) > 0;
    final bool hasPositiveExpiredAt = rawExpiredAt != null && rawExpiredAt > 0;

    // 仅当存在历史正向到期时间戳已过期，或已持有套餐但 expiredAt <= 0 时才视为「已到期」；
    // 避免未购买任何套餐且 expiredAt == 0 的新用户被误判为已到期。
    final bool isExpired = !isOffline &&
        isLogin &&
        !isPermanent &&
        rawExpiredAt != null &&
        (hasPositiveExpiredAt
            ? rawExpiredAt * 1000 <= DateTime.now().millisecondsSinceEpoch
            : hasPlan);

    final String labelText;
    final String valueText;
    final ExpireDotStatus dotStatus;

    String formatExpDate(int sec) =>
        DateTime.fromMillisecondsSinceEpoch(sec * 1000).toString().split(' ')[0];

    if (isOffline) {
      labelText = t.splash.offlineMode;
      valueText = '';
      dotStatus = ExpireDotStatus.inactive;
    } else if (!isLogin) {
      labelText = t.auth.login.pageTitle;
      valueText = ' ›';
      dotStatus = ExpireDotStatus.inactive;
    } else if (isPermanent) {
      labelText = '${t.my.expTime} ';
      valueText = t.my.permanentValid;
      dotStatus = ExpireDotStatus.active;
    } else if (isExpired) {
      // 已到期：改红色动态外放光
      dotStatus = ExpireDotStatus.expired;
      if (hasPositiveExpiredAt) {
        labelText = '${t.my.expTime} ';
        valueText = formatExpDate(rawExpiredAt);
      } else {
        labelText = t.my.expired;
        valueText = '';
      }
    } else if (hasValid) {
      // 正常有效：绿色动态外放光
      dotStatus = ExpireDotStatus.active;
      labelText = '${t.my.expTime} ';
      valueText = hasPositiveExpiredAt
          ? formatExpDate(rawExpiredAt)
          : t.my.permanentValid;
    } else {
      labelText = t.my.noBuy;
      valueText = '';
      dotStatus = ExpireDotStatus.inactive;
    }

    final isDark = NanoPalette.of(context).isDark;

    if (_expireDotPainter == null ||
        _expireDotStatus != dotStatus ||
        _expireDotIsDark != isDark) {
      _expireDotStatus = dotStatus;
      _expireDotIsDark = isDark;
      _expireDotPainter = ExpireDotFxPainter(
        clock: _clock.listenable,
        status: dotStatus,
        isDark: isDark,
      );
    }

    return NanoFocusable(
      focusBorderRadius: BorderRadius.circular(99),
      focusRingColor: Colors.white,
      onTap: !isLogin ? () => context.push('/auth/login') : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isExpired
              ? const Color(0x424A1020)
              : (isDark ? const Color(0x750E0B1C) : const Color(0x57401CA0)),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: isExpired
                ? const Color(0x66EF4444)
                : (isDark
                      ? const Color(0x47A78BFF)
                      : Colors.white.withValues(alpha: 0.28)),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size(14, 14),
                painter: _expireDotPainter,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: labelText,
                      style: TextStyle(
                        color: isExpired
                            ? const Color(0xFFFFD6D6)
                            : const Color(0xFFE8DEFE),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (valueText.isNotEmpty)
                      TextSpan(
                        text: valueText,
                        style: TextStyle(
                          color: isExpired
                              ? const Color(0xFFFFB4B4)
                              : const Color(0xFFE8DEFE),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. 订阅套餐卡片（对齐 HTML 中的 .plan、.pbadge、.bar 渐变流光条与 .stats 四列网格）
  // ===========================================================================
  Widget _buildPlanCard(
    BuildContext context,
    _MyPageSnapshot snap,
  ) {
    final isOffline = snap.isOffline;
    final sub = snap.sub;
    final planName = isOffline
        ? t.home.offlinePlan
        : (snap.isLogin
              ? (sub?.plan?.name ?? snap.displayPlanName)
              : t.my.notPurchased);
    final constellation = NanoPlanMeta.resolveIconChar(sub?.plan, planName);
    final catalogPlans = ref.read(catalogControllerProvider.exists)
        ? ref.read(catalogControllerProvider).state.data
        : null;
    final int? deviceCount = NanoPlanMeta.resolveDevices(
      sub?.plan,
      isLogin: snap.isLogin,
      isOffline: isOffline,
      planId: sub?.planId,
      catalogPlans: catalogPlans,
    );

    // 流量统计值（与首页订阅卡一致：离线或无总量时归零）
    final bool hasTotalFlow =
        !isOffline && snap.totalFlow != null && snap.totalFlow! > 0;
    final double totalFlow = hasTotalFlow ? snap.totalFlow! : 0.0;
    final double usedFlow = hasTotalFlow ? (snap.usedFlow ?? 0.0) : 0.0;
    final double remainFlow = hasTotalFlow
        ? (snap.remainFlow != null && snap.remainFlow! >= 0
              ? snap.remainFlow!
              : 0.0)
        : 0.0;
    // 进度条与首页一致：按剩余流量 ÷ 总量计算（至少保留最小可见宽度）；离线模式展示空条 (0.0)
    final double remainingFraction = hasTotalFlow
        ? trafficRemainingFraction({
            'totalFlow': totalFlow,
            'remainFlow': remainFlow,
          })
        : 0.0;

    // 重置天数文本（如：11天后 / 今日）
    final int? resetDay = sub?.resetDay;
    final String resetText;
    if (resetDay != null && resetDay >= 0) {
      resetText = resetDay == 0
          ? t.my.today
          : t.my.daysLater(days: resetDay);
    } else {
      final days = snap.subRemainingDays;
      if (days != null && days >= 0) {
        resetText = '$days ${t.my.days}';
      } else {
        resetText = '--';
      }
    }

    String formatFlow(double val) {
      return '${val.toStringAsFixed(val == val.roundToDouble() ? 0 : 1)} GB';
    }

    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final card = Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF211A3B), Color(0xFF1C1732), Color(0xFF281F4A)]
              : const [Colors.white, Color(0xFFFBF9FF), Color(0xFFF0EAFF)],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: isDark ? Border.all(color: p.border, width: 1) : null,
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x2E7C5CF5),
                  blurRadius: 26,
                  offset: Offset(0, 10),
                ),
                BoxShadow(
                  color: Color(0x147C5CF5),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 头部行：套餐徽标 + 套餐名 + 设备数标签 + 立即购买按钮
          Row(
            children: [
              NanoPlanIconCard(
                iconChar: constellation,
                size: 36,
                iconSize: 20,
                borderRadius: 12,
                isSelected: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        planName,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: p.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (deviceCount != null) ...[
                      const SizedBox(width: 7),
                      NanoPlanTagPill(
                        label: t.my.deviceCount(count: deviceCount),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: isDark
                      ? NanoColors.storeBtnGradientDark
                      : NanoColors.storeBtnGradient,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: isDark
                      ? null
                      : const [
                          BoxShadow(
                            color: NanoColors.storeBtnShadow,
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.go('/store'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6.5,
                      ),
                      child: Text(
                        t.store.buyNow,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // 进度条（对齐 用户中心.html .bar：斜纹流光、末端光晕与粒子特效）
          NanoTrafficProgressBar(factor: remainingFraction),

          const SizedBox(height: 6),

          // 四列流量数据网格（.stats：居中对齐、列间 1px 竖线分割）
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildStatColumn(
                    context: context,
                    label: t.connection.totalTraffic,
                    value: formatFlow(totalFlow),
                    valueColor: p.textPrimary,
                    showLeftDivider: false,
                  ),
                ),
                Expanded(
                  child: _buildStatColumn(
                    context: context,
                    label: t.connection.usedTraffic,
                    value: formatFlow(usedFlow),
                    valueColor: isDark
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFFE08A00),
                  ),
                ),
                Expanded(
                  child: _buildStatColumn(
                    context: context,
                    label: t.connection.remainingTraffic,
                    value: formatFlow(remainFlow),
                    valueColor: isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF0F9D84),
                  ),
                ),
                Expanded(
                  child: _buildStatColumn(
                    context: context,
                    label: t.my.trafficReset,
                    value: resetText,
                    valueColor: isDark
                        ? p.brandPrimary
                        : const Color(0xFF7C5CF5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isDark) return card;

    _planEdgePainter ??= PlanEdgePainter(_clock.listenable);

    // 流光描边（.plan::before：5s 旋转 conic-gradient，复用缓存绘制器）
    return Stack(
      children: [
        card,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _planEdgePainter),
            ),
          ),
        ),
      ],
    );
  }

  /// 统计单列展示项（对齐 HTML `.stats>div`：居中、2px 上下内边距、左侧 1px 分割线）
  Widget _buildStatColumn({
    required BuildContext context,
    required String label,
    required String value,
    required Color valueColor,
    bool showLeftDivider = true,
  }) {
    final p = NanoPalette.of(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              color: p.textMuted,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valueColor,
              letterSpacing: -0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (!showLeftDivider) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: p.isDark ? const Color(0xFF332B54) : const Color(0xFFEEEBF7),
            width: 1,
          ),
        ),
      ),
      child: content,
    );
  }

  // ===========================================================================
  // 3. 快捷卡片（对齐 HTML 中的 .quick、.q.a 每日签到与 .q.b 邀请赚钱）
  // ===========================================================================
  Widget _buildQuickCards(
    BuildContext context, {
    required bool showCheckinDot,
  }) {
    final isDark = NanoPalette.of(context).isDark;
    return Row(
      children: [
        // 每日签到卡片（.q.a）
        Expanded(
          child: _buildQuickCardItem(
            context: context,
            title: t.menu.dailyCheckIn,
            subtitle: t.my.dailyCheckinSubtitle,
            icon: Icons.event_available_rounded,
            fx: _checkinFx,
            fxPainter: _checkinFxPainter,
            badgeGradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2DD4B0), Color(0xFF0F9D84)],
            ),
            badgeShadow: const Color(0x4D0F9D84),
            tint: isDark ? const Color(0xFF172C34) : const Color(0x1F14B896),
            cardShadow: isDark
                ? const Color(0x40000000)
                : const Color(0x140F9D84),
            showDot: showCheckinDot,
            onTap: () => context.push('/account/daily-checkIn'),
          ),
        ),

        const SizedBox(width: 10),

        // 邀请赚钱卡片（.q.b）
        Expanded(
          child: _buildQuickCardItem(
            context: context,
            title: t.menu.invite,
            subtitle: t.my.inviteSubtitle,
            icon: Icons.share_rounded,
            fx: _inviteFx,
            fxPainter: _inviteFxPainter,
            badgeGradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFA78BFA), Color(0xFF7C5CF5)],
            ),
            badgeShadow: const Color(0x597C5CF5),
            tint: isDark ? const Color(0xFF271F48) : const Color(0x1F7C5CF5),
            cardShadow: isDark
                ? const Color(0x40000000)
                : const Color(0x1F7C5CF5),
            showDot: false,
            onTap: () => context.push('/account/invite'),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCardItem({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required QuickCardStyle fx,
    required QuickCardFxPainter fxPainter,
    required Gradient badgeGradient,
    required Color badgeShadow,
    required Color tint,
    required Color cardShadow,
    required bool showDot,
    required VoidCallback onTap,
  }) {
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        // .quick .q.x：linear-gradient(135deg, card 40%, tint)
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.surface, tint],
          stops: const [0.40, 1.0],
        ),
        border: isDark ? Border.all(color: p.borderSubtle, width: 1) : null,
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: cardShadow,
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Stack(
            children: [
              // 静态渐变描边 + 水印图标（.wm）位于内容之下
              CustomPaint(
                painter: QuickCardBackdropPainter(fx),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      // 图标徽标（.qi：带顶部高光）
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          gradient: badgeGradient,
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: badgeShadow,
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 17,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0x73FFFFFF),
                                        Color(0x00FFFFFF),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Icon(icon, color: Colors.white, size: 18),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // 文本区
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: p.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 11,
                                color: p.textMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),

                      // 箭头指示器
                      Icon(
                        Icons.chevron_right_rounded,
                        color: p.textMuted,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),

              // 动态斜向扫光（深色模式下取消）
              if (!isDark)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: fxPainter),
                    ),
                  ),
                ),

              // 右上角红点提示（.dot：top:9 right:10 8×8）
              if (showDot)
                Positioned(
                  top: 9,
                  right: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFFF5A7A),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. 下半部分功能列表（对齐 HTML 中的 .group 与六大行项；一行一个）
  // ===========================================================================
  Widget _buildFunctionList(
    BuildContext context, {
    required bool isLogin,
    bool isWide = false,
  }) {
    final List<_NanoFunctionItemData> items = isLogin
        ? [
            _NanoFunctionItemData(
              title: t.menu.more.finance.order,
              icon: Icons.receipt_long_rounded,
              iconColor: const Color(0xFF6D3DF0),
              iconBg: const Color(0x216D3DF0),
              onTap: () => context.push('/order'),
            ),
            _NanoFunctionItemData(
              title: t.my.menu.changePassword,
              icon: Icons.lock_outline_rounded,
              iconColor: const Color(0xFF2F7BF5),
              iconBg: const Color(0x212F7BF5),
              onTap: () => context.push('/change-pwd'),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.support.ticket,
              icon: Icons.confirmation_number_rounded,
              iconColor: const Color(0xFFF05A28),
              iconBg: const Color(0x21F05A28),
              onTap: () => context.push('/ticket'),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.support.cs,
              icon: Icons.support_agent_rounded,
              iconColor: const Color(0xFF0F9D84),
              iconBg: const Color(0x240F9D84),
              onTap: () =>
                  openExternalLink(ref.read(globalStoreProvider).customerServiceUri),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.features.applyAgent,
              icon: Icons.handshake_rounded,
              iconColor: const Color(0xFFE0357F),
              iconBg: const Color(0x1FE0357F),
              tag: t.my.recruitingTag,
              onTap: () => context.push('/apply-agent'),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.features.officialWebsite,
              icon: Icons.public_rounded,
              iconColor: const Color(0xFF0A8FC9),
              iconBg: const Color(0x210A8FC9),
              onTap: () =>
                  openExternalLink(ref.read(globalStoreProvider).officialWebsiteUri),
            ),
            _NanoFunctionItemData(
              title: t.my.menu.appSettings,
              icon: Icons.settings_outlined,
              iconColor: const Color(0xFFE08A00),
              iconBg: const Color(0x24E08A00),
              onTap: () => context.push('/account/settings'),
            ),
          ]
        : [
            _NanoFunctionItemData(
              title: t.my.menu.login,
              icon: Icons.login_rounded,
              iconColor: const Color(0xFF2F7BF5),
              iconBg: const Color(0x212F7BF5),
              onTap: () => context.push('/auth/login'),
            ),
            _NanoFunctionItemData(
              title: t.my.menu.register,
              icon: Icons.person_add_outlined,
              iconColor: const Color(0xFF0F9D84),
              iconBg: const Color(0x240F9D84),
              onTap: () => context.push('/auth/register'),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.support.cs,
              icon: Icons.headset_mic_rounded,
              iconColor: const Color(0xFF0A8FC9),
              iconBg: const Color(0x210A8FC9),
              onTap: () =>
                  openExternalLink(ref.read(globalStoreProvider).customerServiceUri),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.support.channel,
              icon: Icons.campaign_rounded,
              iconColor: const Color(0xFF6D3DF0),
              iconBg: const Color(0x216D3DF0),
              onTap: () =>
                  openExternalLink(ref.read(globalStoreProvider).telegramUri),
            ),
            _NanoFunctionItemData(
              title: t.menu.more.features.officialWebsite,
              icon: Icons.public_rounded,
              iconColor: const Color(0xFFE0357F),
              iconBg: const Color(0x1FE0357F),
              onTap: () =>
                  openExternalLink(ref.read(globalStoreProvider).officialWebsiteUri),
            ),
            _NanoFunctionItemData(
              title: t.my.menu.appSettings,
              icon: Icons.settings_outlined,
              iconColor: const Color(0xFFE08A00),
              iconBg: const Color(0x24E08A00),
              onTap: () => context.push('/account/settings'),
            ),
          ];

    final p = NanoPalette.of(context);
    final isDark = p.isDark;

    // 桌面与移动统一：对齐 HTML .group 单卡片列表（一行一个）与 70px 左缩进分割线
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? p.border
              : const Color(0xFF7C5CF5).withValues(alpha: 0.16),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x40000000) : const Color(0x145A37BE),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: isDark
                      ? const Color(0xFF2D254D)
                      : const Color(0xFFEEEBF7),
                  indent: 70,
                  endIndent: 16,
                ),
              _buildFunctionTile(context, items[i], isWide: isWide),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFunctionTile(
    BuildContext context,
    _NanoFunctionItemData item, {
    bool isWide = false,
  }) {
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        hoverColor: isDark
            ? const Color(0x148E65F7)
            : const Color(0xFFF7F5FE),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: isWide ? 11 : 7.0,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: item.iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: item.iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: p.textPrimary,
                  ),
                ),
              ),
              if (item.tag != null) ...[
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceSoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    item.tag!,
                    style: TextStyle(
                      color: p.brandPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NanoFunctionItemData {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String? tag;
  final VoidCallback onTap;

  const _NanoFunctionItemData({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.tag,
    required this.onTap,
  });
}
