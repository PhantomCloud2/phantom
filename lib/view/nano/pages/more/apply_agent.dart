import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_floating_toast.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// 代理申请与合作页面专属设计规范色彩（对齐明暗主题规范）
@immutable
class _AgentPalette {
  final bool isDark;
  final Color bg;
  final List<Color> topGradColors;
  final Color card;
  final Color cardSoft;
  final Color p1;
  final Color p4;
  final Color line;
  final Color text;
  final Color muted;

  final Color mint;
  final Color mintBg;
  final Color mintBorder;
  final Color mintDark;
  final Color mintSub;
  final List<Color> mintUnlockGrad;
  final Color mintUnlockOrbBg;
  final Color mintTrackBg;

  final Color amber;
  final Color amberBg;
  final Color amberBorder;
  final Color amberDeep;
  final List<Color> amberBannerGrad;

  final Color pink;
  final Color pinkBg;
  final Color pinkBorder;

  final Color lockedApplyFill;
  final Color lockedApplyTrack;
  final Color lockedApplyBorder;
  final Color lockedApplyText;

  final Color lockedResetFill;
  final Color lockedResetTrack;
  final Color lockedResetBorder;
  final Color lockedResetText;

  final Color tier1Bg;
  final Color tier1Fg;
  final Color tier2Bg;
  final Color tier2Fg;
  final Color tier3Bg;
  final Color tier3Fg;

  const _AgentPalette({
    required this.isDark,
    required this.bg,
    required this.topGradColors,
    required this.card,
    required this.cardSoft,
    required this.p1,
    required this.p4,
    required this.line,
    required this.text,
    required this.muted,
    required this.mint,
    required this.mintBg,
    required this.mintBorder,
    required this.mintDark,
    required this.mintSub,
    required this.mintUnlockGrad,
    required this.mintUnlockOrbBg,
    required this.mintTrackBg,
    required this.amber,
    required this.amberBg,
    required this.amberBorder,
    required this.amberDeep,
    required this.amberBannerGrad,
    required this.pink,
    required this.pinkBg,
    required this.pinkBorder,
    required this.lockedApplyFill,
    required this.lockedApplyTrack,
    required this.lockedApplyBorder,
    required this.lockedApplyText,
    required this.lockedResetFill,
    required this.lockedResetTrack,
    required this.lockedResetBorder,
    required this.lockedResetText,
    required this.tier1Bg,
    required this.tier1Fg,
    required this.tier2Bg,
    required this.tier2Fg,
    required this.tier3Bg,
    required this.tier3Fg,
  });

  static const light = _AgentPalette(
    isDark: false,
    bg: Color(0xFFFAF9FF),
    topGradColors: [Color(0xFFEFEAFD), Color(0xFFFAF9FF), Color(0xFFFAF9FF)],
    card: Colors.white,
    cardSoft: Color(0xFFFAF9FF),
    p1: Color(0xFF7C5CF0),
    p4: Color(0xFFF1EDFF),
    line: Color(0xFFEBE7F8),
    text: Color(0xFF241D47),
    muted: Color(0xFF7B7599),
    mint: Color(0xFF18B089),
    mintBg: Color(0xFFE3F7F0),
    mintBorder: Color(0xFFBFE8DA),
    mintDark: Color(0xFF0E6B52),
    mintSub: Color(0xFF4D7D6E),
    mintUnlockGrad: [Color(0xFFE6F8F1), Color(0xFFD2F0E6)],
    mintUnlockOrbBg: Colors.white,
    mintTrackBg: Color(0xD9FFFFFF),
    amber: Color(0xFFF08A12),
    amberBg: Color(0xFFFFF2DC),
    amberBorder: Color(0xFFF5D98F),
    amberDeep: Color(0xFF8A6A2F),
    amberBannerGrad: [Color(0xFFFFF1D6), Color(0xFFFFE3B3)],
    pink: Color(0xFFEC5B9A),
    pinkBg: Color(0xFFFFE8F2),
    pinkBorder: Color(0xFFF6B9C3),
    lockedApplyFill: Color(0xFFD3C7FD),
    lockedApplyTrack: Color(0xFFF0ECFD),
    lockedApplyBorder: Color(0xFFD9D0F6),
    lockedApplyText: Color(0xFF5A4A9E),
    lockedResetFill: Color(0xFFBFEAD9),
    lockedResetTrack: Color(0xFFEAF8F2),
    lockedResetBorder: Color(0xFFC6E8DA),
    lockedResetText: Color(0xFF2B7A63),
    tier1Bg: Color(0xFFE3F7F0),
    tier1Fg: Color(0xFF14A37F),
    tier2Bg: Color(0xFFFFF3D4),
    tier2Fg: Color(0xFFD98A06),
    tier3Bg: Color(0xFFFFE5E9),
    tier3Fg: Color(0xFFE5546B),
  );

  static const dark = _AgentPalette(
    isDark: true,
    bg: Color(0xFF0E0B1C),
    topGradColors: [Color(0xFF1C1438), Color(0xFF0E0B1C), Color(0xFF0E0B1C)],
    card: Color(0xFF1C1732),
    cardSoft: Color(0xFF241D42),
    p1: Color(0xFFA78BFF),
    p4: Color(0xFF2A2246),
    line: Color(0xFF332B54),
    text: Color(0xFFF4F1FF),
    muted: Color(0xFFACA6C8),
    mint: Color(0xFF34D399),
    mintBg: Color(0xFF12332B),
    mintBorder: Color(0xFF1E5C4B),
    mintDark: Color(0xFF5EEAD4),
    mintSub: Color(0xFF8CD9C6),
    mintUnlockGrad: [Color(0xFF13372E), Color(0xFF0F2B24)],
    mintUnlockOrbBg: Color(0xFF1C473C),
    mintTrackBg: Color(0xFF0B211C),
    amber: Color(0xFFF59E0B),
    amberBg: Color(0xFF332512),
    amberBorder: Color(0xFF66481F),
    amberDeep: Color(0xFFFCD34D),
    amberBannerGrad: [Color(0xFF382714), Color(0xFF2A1D0E)],
    pink: Color(0xFFF472B6),
    pinkBg: Color(0xFF36172B),
    pinkBorder: Color(0xFF6E2852),
    lockedApplyFill: Color(0xFF473780),
    lockedApplyTrack: Color(0xFF261E45),
    lockedApplyBorder: Color(0xFF3A3063),
    lockedApplyText: Color(0xFFC4B5FD),
    lockedResetFill: Color(0xFF1B5242),
    lockedResetTrack: Color(0xFF12332B),
    lockedResetBorder: Color(0xFF1E5C4B),
    lockedResetText: Color(0xFF6EE7B7),
    tier1Bg: Color(0xFF12332B),
    tier1Fg: Color(0xFF34D399),
    tier2Bg: Color(0xFF332512),
    tier2Fg: Color(0xFFFBBF24),
    tier3Bg: Color(0xFF36172B),
    tier3Fg: Color(0xFFF472B6),
  );
}

class _AgentUiColors {
  const _AgentUiColors._();

  static _AgentPalette of(BuildContext context) {
    return NanoPalette.of(context).isDark
        ? _AgentPalette.dark
        : _AgentPalette.light;
  }

  static const LinearGradient heroGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8B6CF5), Color(0xFFB39DFB)],
  );

  static const LinearGradient heroGradDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF21154A), Color(0xFF352375)],
  );

  static const LinearGradient mintBtnGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF12A37E), Color(0xFF3CD0A6)],
  );
}

/// Nano 专属代理申请页面（完美对齐 代理合作申请.html 视觉与交互规范）
class NanoApplyAgentPage extends ConsumerStatefulWidget {
  const NanoApplyAgentPage({super.key});

  @override
  ConsumerState<NanoApplyAgentPage> createState() =>
      _NanoApplyAgentPageState();
}

class _NanoApplyAgentPageState extends ConsumerState<NanoApplyAgentPage>
    with TickerProviderStateMixin {
  InviteController get _controller => ref.read(inviteControllerProvider);
  bool get _isLoading => _controller.state.loading;
  bool get _isApplying => _controller.state.busy;
  String? get _errorMessage => _controller.state.error == null
      ? null
      : describeError(_controller.state.error);

  final int _goal = AgentPolicy.requiredReferrals; // 50 人
  final int _ratio = AgentPolicy.commissionPercent; // 40%
  final int _month = AgentPolicy.requiredMonths; // 3 个月

  // 流量重置阶梯阈值（200, 500, 1000）
  static const List<int> _resetTiers = [200, 500, 1000];

  // 状态变量
  bool _isPendingReview = false;
  bool _isPendingRenew = false;
  bool _isResetting = false;
  bool _resetSuccessFlash = false;

  // 浮动 Toast 提示
  final NanoFloatingToastController _toastController =
      NanoFloatingToastController();
  Timer? _flashTimer;

  // 按钮抖动动画
  late final AnimationController _applyShakeAnim;
  late final AnimationController _resetShakeAnim;

  @override
  void initState() {
    super.initState();
    _applyShakeAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _resetShakeAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadData();
      }
    });
  }

  @override
  void dispose() {
    _toastController.dispose();
    _flashTimer?.cancel();
    _applyShakeAnim.dispose();
    _resetShakeAnim.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      await _controller.refreshEligibility();
    } catch (_) {}

    // 检查是否有审核中的代理申请或续费工单
    try {
      final ticketService = ref.read(ticketServiceProvider);
      final list = await ticketService.getTicketList();
      final hasPendingApply = list.data.any(
        (t) => t.subject.contains('代理申请') && t.isOpen,
      );
      final hasPendingRenew = list.data.any(
        (t) => t.subject.contains('代理续费') && t.isOpen,
      );
      if (mounted) {
        setState(() {
          _isPendingReview = hasPendingApply;
          _isPendingRenew = hasPendingRenew;
        });
      }
    } catch (_) {}
  }

  int get _invited => _controller.validInviteCount;

  bool get _isMeetGoal => _invited >= _goal;

  /// 计算解锁的总重置次数 (200->1, 500->2, 1000->3)
  int _calcTotalReset(int count) {
    if (count >= _resetTiers[2]) return 3;
    if (count >= _resetTiers[1]) return 2;
    if (count >= _resetTiers[0]) return 1;
    return 0;
  }

  void _showToast(String message) {
    _toastController.show(
      message,
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _triggerShake(AnimationController controller) {
    controller.forward(from: 0.0);
  }

  void _handleApplyOrRenewNotMet() {
    final user = ref.read(globalStoreProvider).userInfo;
    _triggerShake(_applyShakeAnim);
    if (user == null) {
      _showToast(t.applyAgent.notMeetCondition);
      return;
    }
    if (user.isAgent && user.isExpiredAt()) {
      _showToast(
        t.applyAgent.progress.notMetRenewToast(
          remaining: math.max(_goal - _invited, 0),
        ),
      );
      return;
    }
    if (!user.isAgent && !user.canApplyCommissionType) {
      _showToast(t.applyAgent.commissionTypeNotEligible);
      return;
    }
    _showToast(
      t.applyAgent.progress.notMetToast(
        remaining: math.max(_goal - _invited, 0),
      ),
    );
  }

  Future<void> _handleApply() async {
    final user = ref.read(globalStoreProvider).userInfo;
    if (user == null) {
      _triggerShake(_applyShakeAnim);
      _showToast(t.applyAgent.notMeetCondition);
      return;
    }
    if (user.isAgent) {
      _showToast(t.applyAgent.alreadyAgent);
      return;
    }
    if (!user.canApplyCommissionType) {
      _triggerShake(_applyShakeAnim);
      _showToast(t.applyAgent.commissionTypeNotEligible);
      return;
    }
    if (_isPendingReview) {
      _showToast(t.applyAgent.applicationSubmitted);
      return;
    }
    if (!_isMeetGoal) {
      _triggerShake(_applyShakeAnim);
      _showToast(
        t.applyAgent.progress.notMetToast(
          remaining: math.max(_goal - _invited, 0),
        ),
      );
      return;
    }
    if (_isApplying) return;

    try {
      await _controller.applyForAgent();
      if (mounted) {
        setState(() => _isPendingReview = true);
        _showToast(t.applyAgent.progress.submittedToast);
      }
    } catch (error) {
      if (mounted) {
        showErrorDialog(context, error: error);
      }
    }
  }

  Future<void> _handleRenew() async {
    final user = ref.read(globalStoreProvider).userInfo;
    if (user == null || !user.isAgent) {
      _triggerShake(_applyShakeAnim);
      _showToast(t.applyAgent.notMeetCondition);
      return;
    }
    if (_isPendingRenew) {
      _showToast(t.applyAgent.renewSubmitted);
      return;
    }
    if (!_isMeetGoal) {
      _triggerShake(_applyShakeAnim);
      _showToast(
        t.applyAgent.progress.notMetRenewToast(
          remaining: math.max(_goal - _invited, 0),
        ),
      );
      return;
    }
    if (!user.isExpiredAt()) {
      _showToast(t.applyAgent.agentActive);
      return;
    }
    if (_isApplying) return;

    try {
      await _controller.renewAgent();
      if (mounted) {
        setState(() => _isPendingRenew = true);
        _showToast(t.applyAgent.progress.renewSubmittedToast);
      }
    } catch (error) {
      if (mounted) {
        showErrorDialog(context, error: error);
      }
    }
  }

  Future<void> _handleResetTraffic() async {
    final store = ref.read(globalStoreProvider);
    final user = store.userInfo;
    final isAgent = user?.isAgent ?? false;
    final isExpired = user?.isExpiredAt() ?? false;
    final total = _calcTotalReset(_invited);
    final resetUsed = user?.resetTrafficTimes ?? 0;
    final left = math.max(total - resetUsed, 0);

    if (total == 0) {
      _triggerShake(_resetShakeAnim);
      _showToast(
        t.applyAgent.trafficReset.needMoreToast(
          need: _resetTiers[0] - _invited,
        ),
      );
      return;
    }
    if (!isAgent) {
      _triggerShake(_resetShakeAnim);
      _showToast(t.applyAgent.trafficReset.agentOnly);
      return;
    }
    if (isExpired) {
      _triggerShake(_resetShakeAnim);
      _showToast(t.applyAgent.trafficReset.renewRequiredToast);
      return;
    }
    if (left <= 0) {
      _triggerShake(_resetShakeAnim);
      _showToast(t.applyAgent.trafficReset.exhaustedToast);
      return;
    }
    final sub = store.sub;
    if (sub != null && sub.u + sub.d <= 0) {
      _triggerShake(_resetShakeAnim);
      _showToast(t.applyAgent.trafficReset.noUsedTrafficToast);
      return;
    }
    if (_isResetting) return;

    setState(() => _isResetting = true);
    try {
      final remaining = await _controller.resetTraffic();
      if (mounted) {
        setState(() {
          _resetSuccessFlash = true;
          _isResetting = false;
        });
        final updatedUsed =
            ref.read(globalStoreProvider).userInfo?.resetTrafficTimes ??
            resetUsed;
        final newLeft = remaining ?? math.max(total - updatedUsed, 0);
        _showToast(t.applyAgent.trafficReset.resetSuccessToast(left: newLeft));

        _flashTimer?.cancel();
        _flashTimer = Timer(const Duration(milliseconds: 1400), () {
          if (mounted) {
            setState(() => _resetSuccessFlash = false);
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isResetting = false);
        showErrorDialog(context, error: error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(inviteControllerProvider);
    final store = ref.watch(globalStoreProvider);
    final ap = _AgentUiColors.of(context);
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);
    final topGrad = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const [0.0, 0.28, 1.0],
      colors: ap.topGradColors,
    );

    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : ap.bg,
      appBar: AppBar(
        title: Text(
          t.applyAgent.pageTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: ap.text,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // 优雅渐变背景
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: showDesktopBg
                    ? nanoTranslucentGradient(topGrad)
                    : topGrad,
              ),
            ),
          ),

          // 主体内容区
          if (_isLoading)
            Center(
              child: CircularProgressIndicator(color: ap.p1),
            )
          else if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 56,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage ?? t.general.serverErr,
                      style: const TextStyle(color: Colors.redAccent),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loadData,
                      style: FilledButton.styleFrom(
                        backgroundColor: NanoColors.storePrimary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(t.general.retry),
                    ),
                  ],
                ),
              ),
            )
          else
            RefreshIndicator(
              color: ap.p1,
              onRefresh: _loadData,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // 对齐商城/局域网共享双栏阈值（640），确保大屏手机横屏扣除 240px 侧栏后仍能进入双列布局。
                  final isDesktop = constraints.maxWidth >= 640;
                  final isCompact = isDesktop && constraints.maxWidth < 860;
                  final contentPadding = isDesktop
                      ? EdgeInsets.symmetric(
                          horizontal: isCompact ? 16.0 : 24.0,
                          vertical: isCompact ? 18.0 : 24.0,
                        )
                      : const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 16.0,
                        );

                  final isAgent = store.userInfo?.isAgent ?? false;
                  final resetUsed = store.userInfo?.resetTrafficTimes ?? 0;

                  return SafeArea(
                    top: false,
                    bottom: false,
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: contentPadding.copyWith(bottom: 56.0),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1040),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 头部 Hero 卡片
                              _buildHeroHeader(
                                ap: ap,
                                isDesktop: isDesktop,
                                isCompact: isCompact,
                                isAgent: isAgent,
                              ),
                              const SizedBox(height: 14),

                              // 主体卡片布局：宽屏双列，窄屏单列
                              if (isDesktop)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // 左列：申请进度 + 流量重置
                                    Expanded(
                                      child: Column(
                                        children: [
                                          _buildProgressCard(
                                            ap: ap,
                                            isCompact: isCompact,
                                          ),
                                          SizedBox(height: isCompact ? 14 : 18),
                                          _buildTrafficResetCard(
                                            ap: ap,
                                            resetUsed: resetUsed,
                                            isCompact: isCompact,
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(width: isCompact ? 14 : 18),
                                    // 右列：代理专属权益 + 代理权益说明
                                    Expanded(
                                      child: Column(
                                        children: [
                                          _buildExclusiveBenefitsCard(
                                            ap: ap,
                                            isCompact: isCompact,
                                          ),
                                          SizedBox(height: isCompact ? 14 : 18),
                                          _buildInstructionsCard(
                                            ap: ap,
                                            isCompact: isCompact,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Column(
                                  children: [
                                    _buildProgressCard(ap: ap),
                                    const SizedBox(height: 14),
                                    _buildExclusiveBenefitsCard(ap: ap),
                                    const SizedBox(height: 14),
                                    _buildTrafficResetCard(
                                      ap: ap,
                                      resetUsed: resetUsed,
                                    ),
                                    const SizedBox(height: 14),
                                    _buildInstructionsCard(ap: ap),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // 底部悬浮 Toast（完全对齐 .toast 规范）
          NanoFloatingToast(
            controller: _toastController,
            bottomPadding: 24.0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            animationDuration: const Duration(milliseconds: 240),
            boxShadow: const [
              BoxShadow(
                color: Color(0x662D2358),
                blurRadius: 24,
                offset: Offset(0, 10),
                spreadRadius: -8,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 1. 头部 Hero 卡片 (对应 .hero)
  // ─────────────────────────────────────────────────────────────
  Widget _buildHeroHeader({
    required _AgentPalette ap,
    required bool isDesktop,
    bool isCompact = false,
    required bool isAgent,
  }) {
    final title = isAgent
        ? t.applyAgent.becomeAgent
        : t.applyAgent.pageTitle;
    final subtitle = t.applyAgent.heroSubtitle(count: _goal);

    return _buildCardBase(
      ap: ap,
      padding: EdgeInsets.zero,
      gradient:
          ap.isDark ? _AgentUiColors.heroGradDark : _AgentUiColors.heroGrad,
      border: ap.isDark
          ? Border.all(color: const Color(0x3DA78BFF), width: 1)
          : Border.all(color: Colors.transparent),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // 右上角半透明柔光圆盘光效（裁切在卡片圆角内，避免溢出暗色背景）
            Positioned(
              right: -40,
              top: -55,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ap.isDark
                      ? const Color(0x12A78BFF)
                      : const Color(0x1FFFFFFF),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? (isCompact ? 24 : 34) : 22,
                vertical: isDesktop ? (isCompact ? 22 : 30) : 22,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: isDesktop ? (isCompact ? 24 : 28) : 22,
                            fontWeight: FontWeight.w800,
                            color: ap.isDark
                                ? const Color(0xFFF4F1FF)
                                : Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: ap.isDark
                                ? const Color(0xFFD6CCF7)
                                : const Color(0xEBFFFFFF),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // 圆形握手徽章
                  Container(
                    width: isDesktop ? (isCompact ? 72 : 84) : 70,
                    height: isDesktop ? (isCompact ? 72 : 84) : 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ap.isDark
                          ? const Color(0x52120B2B)
                          : const Color(0x3DFFFFFF),
                      border: ap.isDark
                          ? Border.all(
                              color: const Color(0x38A78BFF),
                              width: 1,
                            )
                          : null,
                    ),
                    child: Icon(
                      Icons.handshake_rounded,
                      color: ap.isDark
                          ? const Color(0xFFD8CEFF)
                          : Colors.white,
                      size: isCompact ? 34 : 40,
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

  // ─────────────────────────────────────────────────────────────
  // 2. 申请进度卡片 (对应 html 的申请进度 section)
  // ─────────────────────────────────────────────────────────────
  Widget _buildProgressCard({
    required _AgentPalette ap,
    bool isCompact = false,
  }) {
    final invited = _invited;
    final need = math.max(_goal - invited, 0);
    final progress = (invited / _goal).clamp(0.0, 1.0);

    return _buildCardBase(
      ap: ap,
      padding: EdgeInsets.all(isCompact ? 16.0 : 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(
            ap: ap,
            icon: Icons.group_rounded,
            iconColor: ap.p1,
            iconBgColor: ap.p4,
            title: t.applyAgent.progress.title,
          ),
          SizedBox(height: isCompact ? 12 : 14),

          // 数值行：左侧已邀请，右侧还需邀请
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.applyAgent.progress.invitedLabel,
                    style: TextStyle(
                      fontSize: 13,
                      color: ap.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$invited',
                        style: TextStyle(
                          fontSize: isCompact ? 30 : 36,
                          fontWeight: FontWeight.w800,
                          color: ap.p1,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        ' / $_goal ${t.applyAgent.progress.people}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: ap.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    t.applyAgent.progress.needMore,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: ap.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$need',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: ap.amber,
                        ),
                      ),
                      Text(
                        ' ${t.applyAgent.progress.people}',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: ap.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 进度条
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 10,
              width: double.infinity,
              color: ap.p4,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: _AgentUiColors.heroGrad,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 准入条件核对项 1
          _buildCheckItem(
            ap: ap,
            text: t.applyAgent.progress.req1(count: _goal),
          ),
          const SizedBox(height: 10),

          // 准入条件核对项 2
          _buildCheckItem(
            ap: ap,
            text: t.applyAgent.progress.req2,
          ),
          const SizedBox(height: 16),

          // 申请按钮
          _buildApplyButton(
            ap: ap,
            isMeet: _isMeetGoal,
            progress: progress,
          ),
        ],
      ),
    );
  }

  Widget _buildCheckItem({
    required _AgentPalette ap,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: ap.mintBg,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check_rounded,
            size: 14,
            color: ap.mint,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: ap.text,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildApplyButton({
    required _AgentPalette ap,
    required bool isMeet,
    required double progress,
  }) {
    final store = ref.watch(globalStoreProvider);
    final user = store.userInfo;
    final bool isAgent = user?.isAgent ?? false;
    final bool canApplyCommissionType = user?.canApplyCommissionType ?? false;
    final bool isExpired = user?.isExpiredAt() ?? false;

    // 状态判定：
    // 1. 续费代理商：有效人数 >= 50 && 循环返利 (1) && 已到期
    final bool canRenew = isMeet && isAgent && isExpired;
    // 2. 申请代理商：有效人数 >= 50 && 根据系统 (0)
    final bool canApply = isMeet && canApplyCommissionType;
    // 3. 代理商有效中：循环返利 (1) && 未到期
    final bool isAgentActive = isAgent && !isExpired;

    final String btnText;
    final VoidCallback onTapAction;
    final bool isActionable;
    final bool isSuccessStyle;

    if (canRenew) {
      if (_isPendingRenew) {
        btnText = t.applyAgent.progress.renewInReview;
        onTapAction = () => _showToast(t.applyAgent.renewSubmitted);
        isActionable = false;
        isSuccessStyle = true;
      } else {
        btnText = t.applyAgent.renewButton;
        onTapAction = _handleRenew;
        isActionable = true;
        isSuccessStyle = false;
      }
    } else if (canApply) {
      if (_isPendingReview) {
        btnText = t.applyAgent.progress.inReview;
        onTapAction = () => _showToast(t.applyAgent.applicationSubmitted);
        isActionable = false;
        isSuccessStyle = true;
      } else {
        btnText = t.applyAgent.applyButton;
        onTapAction = _handleApply;
        isActionable = true;
        isSuccessStyle = false;
      }
    } else if (isAgentActive) {
      btnText = t.applyAgent.agentActive;
      onTapAction = () => _showToast(t.applyAgent.becomeAgent);
      isActionable = false;
      isSuccessStyle = true;
    } else {
      btnText = t.applyAgent.notMeetCondition;
      onTapAction = _handleApplyOrRenewNotMet;
      isActionable = false;
      isSuccessStyle = false;
    }

    return AnimatedBuilder(
      animation: _applyShakeAnim,
      builder: (context, child) {
        final offset = math.sin(_applyShakeAnim.value * math.pi * 4) * 6.0;
        return Transform.translate(
          offset: Offset(offset, 0),
          child: child,
        );
      },
      child: NanoScaleTap(
        scale: 0.97,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeInOut,
        focusBorderRadius: BorderRadius.circular(999),
        onTap: onTapAction,
        child: Container(
          width: double.infinity,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: isSuccessStyle
                ? _AgentUiColors.mintBtnGrad
                : isActionable
                    ? (ap.isDark
                          ? NanoColors.storeBtnGradientDark
                          : NanoColors.storeBtnGradient)
                    : LinearGradient(
                        stops: [progress, progress],
                        colors: [
                          ap.lockedApplyFill,
                          ap.lockedApplyTrack,
                        ],
                      ),
            border: (!isActionable && !isSuccessStyle)
                ? Border.all(color: ap.lockedApplyBorder, width: 1.5)
                : null,
            boxShadow: (isActionable || isSuccessStyle)
                ? [
                    BoxShadow(
                      color: isSuccessStyle
                          ? const Color(0x6612A37E)
                          : (ap.isDark
                                ? NanoColors.storeBtnShadowDark
                                : NanoColors.storeBtnShadow),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                      spreadRadius: -4,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: ap.isDark
                          ? const Color(0x3305030D)
                          : const Color(0x1A7C5CF0),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: _isApplying
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!isActionable && !isSuccessStyle) ...[
                          _SvgLockIcon(
                            size: 16,
                            color: ap.lockedApplyText,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            btnText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: (isActionable || isSuccessStyle)
                                  ? Colors.white
                                  : ap.lockedApplyText,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        if (isActionable) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.26),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              t.applyAgent.progress.readyTag,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 3. 代理专属权益卡片 (对应 html 的代理专属权益 section)
  // ─────────────────────────────────────────────────────────────
  Widget _buildExclusiveBenefitsCard({
    required _AgentPalette ap,
    bool isCompact = false,
  }) {
    return _buildCardBase(
      ap: ap,
      padding: EdgeInsets.all(isCompact ? 16.0 : 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(
            ap: ap,
            icon: Icons.star_rounded,
            iconColor: ap.amber,
            iconBgColor: ap.amberBg,
            title: t.applyAgent.exclusiveBenefits.title,
          ),
          SizedBox(height: isCompact ? 12 : 14),

          // 核心高光横幅 (40% 循环佣金)
          Container(
            padding: EdgeInsets.all(isCompact ? 12 : 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: ap.amberBannerGrad,
              ),
              border: ap.isDark
                  ? Border.all(color: ap.amberBorder)
                  : null,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Text(
                  '$_ratio%',
                  style: TextStyle(
                    fontSize: isCompact ? 34 : 42,
                    fontWeight: FontWeight.w800,
                    color: ap.amber,
                    height: 1.0,
                  ),
                ),
                SizedBox(width: isCompact ? 12 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.applyAgent.exclusiveBenefits.recurringCommission,
                        style: TextStyle(
                          fontSize: isCompact ? 15 : 16,
                          fontWeight: FontWeight.w800,
                          color: ap.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.applyAgent.exclusiveBenefits.recurringDesc,
                        style: TextStyle(
                          fontSize: isCompact ? 12.5 : 13,
                          color: ap.amberDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isCompact ? 10 : 12),

          // 权益网格：2 列小卡片 + 1 个跨行卡片
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildBenefitMiniCard(
                    ap: ap,
                    icon: Icons.card_giftcard_rounded,
                    iconColor: ap.p1,
                    iconBg: ap.p4,
                    title: t.applyAgent.exclusiveBenefits.freePlan,
                    desc: t.applyAgent.exclusiveBenefits.freePlanDesc,
                    isCompact: isCompact,
                  ),
                ),
                SizedBox(width: isCompact ? 8 : 10),
                Expanded(
                  child: _buildBenefitMiniCard(
                    ap: ap,
                    icon: Icons.notifications_active_rounded,
                    iconColor: ap.mint,
                    iconBg: ap.mintBg,
                    title: t.applyAgent.exclusiveBenefits.botNotification,
                    desc: t.applyAgent.exclusiveBenefits.botNotificationDesc,
                    isCompact: isCompact,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isCompact ? 8 : 10),

          // 审核周期跨全宽小卡片
          Container(
            padding: EdgeInsets.all(isCompact ? 11 : 14),
            decoration: BoxDecoration(
              color: ap.cardSoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ap.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: ap.pinkBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.history_rounded,
                    color: ap.pink,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.applyAgent.exclusiveBenefits.reviewPeriod,
                        style: TextStyle(
                          fontSize: isCompact ? 13.5 : 14.5,
                          fontWeight: FontWeight.w700,
                          color: ap.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.applyAgent.exclusiveBenefits.reviewPeriodDesc(
                          month: _month,
                        ),
                        style: TextStyle(
                          fontSize: isCompact ? 12 : 12.5,
                          color: ap.muted,
                        ),
                      ),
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

  Widget _buildBenefitMiniCard({
    required _AgentPalette ap,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String desc,
    bool isCompact = false,
  }) {
    return Container(
      padding: EdgeInsets.all(isCompact ? 11 : 14),
      decoration: BoxDecoration(
        color: ap.cardSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ap.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          SizedBox(height: isCompact ? 8 : 10),
          Text(
            title,
            style: TextStyle(
              fontSize: isCompact ? 13.5 : 14.5,
              fontWeight: FontWeight.w700,
              color: ap.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            desc,
            style: TextStyle(
              fontSize: isCompact ? 12 : 12.5,
              color: ap.muted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 4. 流量重置卡片 (对应 html 的流量重置 section)
  // ─────────────────────────────────────────────────────────────
  Widget _buildTrafficResetCard({
    required _AgentPalette ap,
    required int resetUsed,
    bool isCompact = false,
  }) {
    final invited = _invited;
    final totalQuota = _calcTotalReset(invited);
    final leftQuota = math.max(totalQuota - resetUsed, 0);

    // 计算解锁条文字与进度比例
    final String unlockTitle;
    final String unlockSub;
    final double unlockProgress;

    if (totalQuota == 0) {
      final need = 200 - invited;
      unlockTitle = t.applyAgent.trafficReset.unlockNeed(need: need);
      unlockSub = t.applyAgent.trafficReset.unlockNeedSub;
      unlockProgress = (invited / 200).clamp(0.0, 1.0);
    } else if (totalQuota < 3) {
      final nextReq = _resetTiers[totalQuota];
      final prevReq = _resetTiers[totalQuota - 1];
      final need = nextReq - invited;
      unlockTitle = t.applyAgent.trafficReset.upgradeNeed(
        need: need,
        next: totalQuota + 1,
      );
      unlockSub = t.applyAgent.trafficReset.upgradeCurrent(
        current: totalQuota,
      );
      unlockProgress =
          ((invited - prevReq) / (nextReq - prevReq)).clamp(0.0, 1.0);
    } else {
      unlockTitle = t.applyAgent.trafficReset.maxUnlocked;
      unlockSub = t.applyAgent.trafficReset.maxUnlockedSub;
      unlockProgress = 1.0;
    }

    return _buildCardBase(
      ap: ap,
      padding: EdgeInsets.all(isCompact ? 16.0 : 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(
            ap: ap,
            icon: Icons.sync_rounded,
            iconColor: ap.mint,
            iconBgColor: ap.mintBg,
            title: t.applyAgent.trafficReset.title,
          ),
          const SizedBox(height: 4),
          Text(
            t.applyAgent.trafficReset.desc,
            style: TextStyle(
              fontSize: 13.5,
              color: ap.muted,
            ),
          ),
          const SizedBox(height: 14),

          // 渐变解锁提示条 (.unlock)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: ap.mintUnlockGrad,
              ),
              border: ap.isDark ? Border.all(color: ap.mintBorder) : null,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                // 左侧圆形闪电标志 (.ui)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: ap.mintUnlockOrbBg,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x5512A37E),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                        spreadRadius: -3,
                      ),
                    ],
                  ),
                  child: Center(
                    child: _SvgBoltIcon(
                      size: 20,
                      color: ap.mint,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unlockTitle,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: ap.mintDark,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        unlockSub,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: ap.mintSub,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 解锁进度小胶囊条 (.ubar)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          height: 8,
                          width: double.infinity,
                          color: ap.mintTrackBg,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: unlockProgress,
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF12A37E),
                                    Color(0xFF3CD0A6),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3 档阶梯卡片展示 (.tiers)
          Row(
            children: [
              Expanded(
                child: _buildTierBox(
                  ap: ap,
                  tierIndex: 0,
                  requirement: 200,
                  label: t.applyAgent.trafficReset.tier1,
                  times: 1,
                  invited: invited,
                  currentQuota: totalQuota,
                  tbg: ap.tier1Bg,
                  tbd: ap.mintBorder,
                  tc: ap.tier1Fg,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTierBox(
                  ap: ap,
                  tierIndex: 1,
                  requirement: 500,
                  label: t.applyAgent.trafficReset.tier2,
                  times: 2,
                  invited: invited,
                  currentQuota: totalQuota,
                  tbg: ap.tier2Bg,
                  tbd: ap.amberBorder,
                  tc: ap.tier2Fg,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTierBox(
                  ap: ap,
                  tierIndex: 2,
                  requirement: 1000,
                  label: t.applyAgent.trafficReset.tier3,
                  times: 3,
                  invited: invited,
                  currentQuota: totalQuota,
                  tbg: ap.tier3Bg,
                  tbd: ap.pinkBorder,
                  tc: ap.tier3Fg,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 本月剩余次数横幅 (.now)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 16,
              vertical: isCompact ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: ap.cardSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ap.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.applyAgent.trafficReset.remainingThisMonth,
                        style: TextStyle(
                          fontSize: 14,
                          color: ap.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.applyAgent.trafficReset.quotaSub(
                          total: totalQuota,
                          used: resetUsed,
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: ap.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$leftQuota',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: ap.mint,
                      ),
                    ),
                    Text(
                      ' ${t.applyAgent.trafficReset.timesUnit}',
                      style: TextStyle(
                        fontSize: 14,
                        color: ap.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 重置套餐流量按钮
          _buildResetButton(
            ap: ap,
            totalQuota: totalQuota,
            leftQuota: leftQuota,
            invited: invited,
          ),
          const SizedBox(height: 10),

          // 底部说明文字 (.note)
          Text(
            t.applyAgent.trafficReset.note,
            style: TextStyle(
              fontSize: 12.5,
              color: ap.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTierBox({
    required _AgentPalette ap,
    required int tierIndex,
    required int requirement,
    required String label,
    required int times,
    required int invited,
    required int currentQuota,
    required Color tbg,
    required Color tbd,
    required Color tc,
  }) {
    final bool isUnlocked = invited >= requirement;
    final bool isCurrentTier = currentQuota == (tierIndex + 1);

    final String statusText;
    if (isUnlocked) {
      statusText = isCurrentTier
          ? t.applyAgent.trafficReset.currentTier
          : t.applyAgent.trafficReset.unlocked;
    } else {
      statusText = t.applyAgent.trafficReset.needMorePeople(
        need: requirement - invited,
      );
    }

    final Color bgColor;
    final Border border;
    final List<BoxShadow>? boxShadow;
    final Color countColor;
    final double iconOpacity;
    final bool isLock = !isUnlocked;

    if (isLock) {
      // .tier.lock: background 40% tint, border 1.5px solid var(--tbd)
      bgColor = Color.lerp(ap.card, tbg, 0.40)!;
      border = Border.all(color: tbd, width: 1.5);
      boxShadow = null;
      countColor = tc.withValues(alpha: 0.60);
      iconOpacity = 0.55;
    } else if (isCurrentTier) {
      // .tier.on: background var(--tbg), border 1.5px solid var(--tc), aura ring
      bgColor = tbg;
      border = Border.all(color: tc, width: 1.5);
      boxShadow = [
        BoxShadow(
          color: tc.withValues(alpha: 0.18),
          spreadRadius: 3,
          blurRadius: 0,
        ),
      ];
      countColor = tc;
      iconOpacity = 0.80;
    } else {
      // .tier.ok: background 55% tint, border 1.5px solid var(--tbd)
      bgColor = Color.lerp(ap.card, tbg, 0.55)!;
      border = Border.all(color: tbd, width: 1.5);
      boxShadow = null;
      countColor = tc;
      iconOpacity = 0.80;
    }

    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(top: 14, bottom: 12, left: 4, right: 4),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: border,
            boxShadow: boxShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部人数标签 (.p)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: ap.muted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 2),

              // 中间次数 (.c)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$times',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: countColor,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    ' ${t.applyAgent.trafficReset.timesUnit}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: countColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),

              // 底部解锁状态 (.u)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tc,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),

        // 右上角状态角标 (top: 7, right: 7, 14x14)
        Positioned(
          top: 7,
          right: 7,
          child: isLock
              ? _SvgLockIcon(
                  size: 14,
                  color: tc.withValues(alpha: iconOpacity),
                )
              : _SvgCheckIcon(
                  size: 14,
                  color: tc.withValues(alpha: iconOpacity),
                ),
        ),
      ],
    );
  }

  Widget _buildResetButton({
    required _AgentPalette ap,
    required int totalQuota,
    required int leftQuota,
    required int invited,
  }) {
    final store = ref.watch(globalStoreProvider);
    final user = store.userInfo;
    final isAgent = user?.isAgent ?? false;
    final isExpired = user?.isExpiredAt() ?? false;
    final bool canReset =
        isAgent && !isExpired && totalQuota > 0 && leftQuota > 0;
    final String btnText;
    if (_resetSuccessFlash) {
      btnText = t.applyAgent.trafficReset.resetSuccess;
    } else if (totalQuota == 0) {
      btnText = t.applyAgent.trafficReset.resetButtonLocked(
        need: 200 - invited,
      );
    } else if (!isAgent) {
      btnText = t.applyAgent.trafficReset.agentOnly;
    } else if (isExpired) {
      btnText = t.applyAgent.trafficReset.renewRequired;
    } else if (leftQuota == 0) {
      btnText = t.applyAgent.trafficReset.resetButtonExhausted;
    } else {
      btnText = t.applyAgent.trafficReset.resetButton;
    }

    final double progress = (!isAgent || totalQuota == 0)
        ? (invited / 200).clamp(0.0, 1.0)
        : 1.0;

    return AnimatedBuilder(
      animation: _resetShakeAnim,
      builder: (context, child) {
        final offset = math.sin(_resetShakeAnim.value * math.pi * 4) * 6.0;
        return Transform.translate(
          offset: Offset(offset, 0),
          child: child,
        );
      },
      child: NanoScaleTap(
        scale: 0.97,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeInOut,
        focusBorderRadius: BorderRadius.circular(999),
        onTap: _handleResetTraffic,
        child: Container(
          width: double.infinity,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: (canReset || _resetSuccessFlash)
                ? _AgentUiColors.mintBtnGrad
                : LinearGradient(
                    stops: [progress, progress],
                    colors: [
                      ap.lockedResetFill,
                      ap.lockedResetTrack,
                    ],
                  ),
            border: !canReset && !_resetSuccessFlash
                ? Border.all(color: ap.lockedResetBorder, width: 1.5)
                : null,
            boxShadow: (canReset || _resetSuccessFlash)
                ? const [
                    BoxShadow(
                      color: Color(0x6612A37E),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                      spreadRadius: -4,
                    ),
                  ]
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: _isResetting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!canReset && !_resetSuccessFlash) ...[
                          _SvgLockIcon(
                            size: 16,
                            color: ap.lockedResetText,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            btnText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: (canReset || _resetSuccessFlash)
                                  ? Colors.white
                                  : ap.lockedResetText,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 5. 代理权益说明卡片 (对应 html 的代理权益说明 section)
  // ─────────────────────────────────────────────────────────────
  Widget _buildInstructionsCard({
    required _AgentPalette ap,
    bool isCompact = false,
  }) {
    final stepGap = isCompact ? 12.0 : 14.0;
    return _buildCardBase(
      ap: ap,
      padding: EdgeInsets.all(isCompact ? 16.0 : 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(
            ap: ap,
            icon: Icons.article_rounded,
            iconColor: ap.pink,
            iconBgColor: ap.pinkBg,
            title: t.applyAgent.instructions.title,
          ),
          SizedBox(height: stepGap),

          // 步骤 1：代理权限申请
          _buildInstructionStep(
            ap: ap,
            dotNumber: '1',
            dotColor: ap.p1,
            title: t.applyAgent.instructions.step1Title,
            desc: t.applyAgent.instructions.step1Desc,
          ),
          SizedBox(height: stepGap),

          // 步骤 2：代理资格续费
          _buildInstructionStep(
            ap: ap,
            dotNumber: '2',
            dotColor: ap.mint,
            title: t.applyAgent.instructions.step2Title,
            desc: t.applyAgent.instructions.step2Desc(
              month: _month,
              count: _goal,
            ),
          ),
          const SizedBox(height: 14),

          // 步骤 3：代理权益调整
          _buildAdjustmentStep(ap: ap),
          const SizedBox(height: 16),

          // 温馨提示条
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: ap.p4,
              borderRadius: BorderRadius.circular(14),
            ),
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 13,
                  color: ap.muted,
                  height: 1.5,
                ),
                children: [
                  TextSpan(
                    text: t.applyAgent.instructions.warmTip,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: ap.p1,
                    ),
                  ),
                  TextSpan(
                    text: t.applyAgent.instructions.warmTipContent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionStep({
    required _AgentPalette ap,
    required String dotNumber,
    required Color dotColor,
    required String title,
    required String desc,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              dotNumber,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ap.text,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                desc,
                style: TextStyle(
                  fontSize: 13.5,
                  color: ap.muted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdjustmentStep({required _AgentPalette ap}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: ap.amber,
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: Text(
              '3',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.applyAgent.instructions.step3Title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ap.text,
                ),
              ),
              const SizedBox(height: 8),

              // 绿色规则：≥ 50 人
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ap.mintBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ap.mint,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        t.applyAgent.instructions.rule1Tag(count: _goal),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t.applyAgent.instructions.rule1Desc(
                          ratio: _ratio,
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          color: ap.text,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // 橙色规则：< 50 人
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ap.amberBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ap.amber,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        t.applyAgent.instructions.rule2Tag(count: _goal),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t.applyAgent.instructions.rule2Desc,
                        style: TextStyle(
                          fontSize: 13,
                          color: ap.text,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 通用组件构建函数
  // ─────────────────────────────────────────────────────────────
  Widget _buildCardBase({
    required _AgentPalette ap,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
    Gradient? gradient,
    BoxBorder? border,
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? ap.card : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        border: border ?? Border.all(color: ap.line, width: 1),
        boxShadow: [
          BoxShadow(
            color: ap.isDark
                ? const Color(0x4005030D)
                : const Color(0x145032B4),
            blurRadius: ap.isDark ? 12 : 2,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: ap.isDark
                ? const Color(0x2805030D)
                : const Color(0x335032B4),
            blurRadius: 24,
            offset: const Offset(0, 10),
            spreadRadius: -14,
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildCardHeader({
    required _AgentPalette ap,
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
  }) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: iconBgColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: ap.text,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

/// SVG Lock Icon (对齐 html 中 --lk SVG: rect 16x10 rx=3 + path M8 11V8a4 4 0 018 0v3)
class _SvgLockIcon extends StatelessWidget {
  final double size;
  final Color color;

  const _SvgLockIcon({this.size = 14, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SvgLockPainter(color: color),
      ),
    );
  }
}

class _SvgLockPainter extends CustomPainter {
  final Color color;
  const _SvgLockPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 锁体: <rect x='4' y='11' width='16' height='10' rx='3'/>
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 11, 16, 10),
        const Radius.circular(3),
      ),
      paint,
    );

    // 锁梁: <path d='M8 11V8a4 4 0 018 0v3'/>
    final path = Path()
      ..moveTo(8, 11)
      ..lineTo(8, 8)
      ..arcToPoint(
        const Offset(16, 8),
        radius: const Radius.circular(4),
      )
      ..lineTo(16, 11);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SvgLockPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// SVG Checkmark Icon (对齐 html 中 --ck SVG: path M5 12.5l4.5 4.5L19 7.5)
class _SvgCheckIcon extends StatelessWidget {
  final double size;
  final Color color;

  const _SvgCheckIcon({this.size = 14, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SvgCheckPainter(color: color),
      ),
    );
  }
}

class _SvgCheckPainter extends CustomPainter {
  final Color color;
  const _SvgCheckPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(5, 12.5)
      ..lineTo(9.5, 17)
      ..lineTo(19, 7.5);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SvgCheckPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// SVG Lightning Bolt Icon (对齐 html 中 .unlock .ui: path M13 2L4 14h6l-1 8 9-12h-6z)
class _SvgBoltIcon extends StatelessWidget {
  final double size;
  final Color color;

  const _SvgBoltIcon({this.size = 20, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SvgBoltPainter(color: color),
      ),
    );
  }
}

class _SvgBoltPainter extends CustomPainter {
  final Color color;
  const _SvgBoltPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(13, 2)
      ..lineTo(4, 14)
      ..lineTo(10, 14)
      ..lineTo(9, 22)
      ..lineTo(18, 10)
      ..lineTo(12, 10)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SvgBoltPainter oldDelegate) =>
      oldDelegate.color != color;
}
