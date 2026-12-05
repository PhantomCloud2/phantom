import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/bouncing_button.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_painters.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_theme.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/nano_transfer_sheet.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/nano_withdraw_sheet.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/timeline_step_item.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_floating_toast.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 专属邀请推广页面（完全对齐 邀请好友.html 视觉规范）
class NanoInvitePage extends ConsumerStatefulWidget {
  const NanoInvitePage({super.key});

  @override
  ConsumerState<NanoInvitePage> createState() => _NanoInvitePageState();
}

class _NanoInvitePageState extends ConsumerState<NanoInvitePage> {
  InviteController get _controller => ref.read(inviteControllerProvider);
  List<InviteCode> get codes => _controller.state.data?.codes ?? [];
  List<int> get stat => _controller.state.data?.stat ?? [];

  int _selectedTab = 0; // 0: 网页邀请 (Web), 1: App 邀请 (App)

  String? _inviteCode;
  String? _inviteLink;
  String? _downloadLink;

  final NanoFloatingToastController _toastController =
      NanoFloatingToastController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        fetchData();
      }
    });
  }

  @override
  void dispose() {
    _toastController.dispose();
    super.dispose();
  }

  Future<void> fetchData() async {
    try {
      await _controller.refresh();
      final code = await _controller.inviteCode();
      final link = await _controller.inviteLink();
      String? dl;
      try {
        dl = await _controller.downloadLink();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _inviteCode = code;
          _inviteLink = link;
          _downloadLink = dl;
        });
      }
    } catch (e) {
      if (mounted) {
        showNanoSnackBar(context, describeError(e), isError: true);
      }
    }
  }

  void _showToast(String message) {
    _toastController.show(
      message,
      duration: const Duration(milliseconds: 1600),
    );
  }

  Future<void> _copyToClipboard({
    required String? currentVal,
    required String successMessage,
    required Future<String?> Function() fetcher,
    required void Function(String val) onFetched,
    String? failureMessage,
  }) async {
    try {
      String? text = currentVal;
      if (text == null || text.isEmpty) {
        text = await fetcher();
        if (text != null && text.isNotEmpty && mounted) {
          onFetched(text);
        }
      }
      if (text != null && text.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: text));
        HapticFeedback.lightImpact();
        _showToast(successMessage);
      } else if (failureMessage != null) {
        _showToast(failureMessage);
      }
    } catch (e) {
      if (mounted) {
        showNanoSnackBar(context, describeError(e), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(inviteControllerProvider);
    final GlobalStore store = ref.watch(globalStoreProvider);
    final u = store.userInfo;
    final uC = store.uC;

    final colors = InviteThemeColors.of(context);
    final rate = stat.commissionRatePercent;
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);

    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : colors.bg,
      appBar: AppBar(
        toolbarHeight: 52,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Navigator.of(context).canPop()
            ? Container(
                margin: const EdgeInsets.only(left: 6),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 19,
                    color: colors.ink,
                  ),
                  onPressed: () => Navigator.maybePop(context),
                ),
              )
            : null,
        title: Text(
          t.invite.pageTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: colors.ink,
          ),
        ),
      ),
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // 对齐商城/局域网共享双栏阈值（640），并在 SafeArea 外测量内容区宽度，
              // 避免手机横屏刘海/圆角安全区边距导致未能进入双列布局。
              final isDesktop = constraints.maxWidth >= 640;
              final isCompact = isDesktop && constraints.maxWidth < 860;
              final maxContentWidth = isDesktop ? 1040.0 : 480.0;
              final horizontalPadding = isDesktop
                  ? (isCompact ? 16.0 : 24.0)
                  : 16.0;
              final colGap = isCompact ? 14.0 : 20.0;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              final bottomPadding = isDesktop ? 40.0 : (safeBottom + 24.0);

              return SafeArea(
                top: false,
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxContentWidth),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        isDesktop ? 12.0 : 0.0,
                        horizontalPadding,
                        bottomPadding,
                      ),
                      child: isDesktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 左列：Hero 推广主卡片
                                Expanded(
                                  flex: 11,
                                  child: _buildHeroCard(
                                    colors,
                                    rate,
                                    isDesktop: true,
                                    isCompact: isCompact,
                                  ),
                                ),
                                SizedBox(width: colGap),
                                // 右列：佣金钱包卡片 + 规则说明卡片
                                Expanded(
                                  flex: 9,
                                  child: Column(
                                    children: [
                                      _buildWalletCard(
                                        context,
                                        colors,
                                        u,
                                        uC,
                                        isDesktop: true,
                                        isCompact: isCompact,
                                      ),
                                      SizedBox(height: isCompact ? 12 : 16),
                                      _buildRulesCard(
                                        colors,
                                        rate,
                                        isCompact: isCompact,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                _buildHeroCard(colors, rate, isDesktop: false),
                                _buildWalletCard(
                                  context,
                                  colors,
                                  u,
                                  uC,
                                  isDesktop: false,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
          // 悬浮 Toast 提示，严格对齐 .toast 视觉与动效
          NanoFloatingToast(
            controller: _toastController,
            bottomPadding: 24.0,
            horizontalMargin: 0.0,
            backgroundColor: colors.ink,
            textColor: colors.bg,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 顶部 Hero 卡片（金猪插画 + 佣金比例 + 网页/App邀请选项卡）
  Widget _buildHeroCard(
    InviteThemeColors colors,
    int rate, {
    bool isDesktop = false,
    bool isCompact = false,
  }) {
    final pad = (isDesktop && !isCompact) ? 22.0 : 18.0;
    final bottomPad = isDesktop ? (isCompact ? 20.0 : 24.0) : 22.0;

    return Container(
      margin: EdgeInsets.only(top: isDesktop ? 0 : 4),
      padding: EdgeInsets.fromLTRB(pad, pad, pad, bottomPad),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.heroTop, colors.surface],
          stops: const [0.0, 0.46],
        ),
        border: Border.all(color: colors.line, width: 1),
        boxShadow: [
          BoxShadow(
            color: colors.brand.withValues(alpha: 0.10),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头部 Row: 金猪矢量插画 + 返利标题和说明
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: isCompact ? 112 : 136,
                height: isCompact ? 89 : 108,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: PiggyBankPainter(
                      rebateRate: rate,
                      rebateText: t.invite.rebate,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.invite.heroTitle,
                      style: TextStyle(
                        fontSize: isCompact ? 16.5 : 18,
                        fontWeight: FontWeight.w800,
                        color: colors.brandDark,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.invite.heroSubtitle(rate: rate),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: colors.mute,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 选项卡切换: 网页邀请 vs App 邀请
          _buildSegmentTabs(colors),
          const SizedBox(height: 16),
          // 对应选项卡内容
          if (_selectedTab == 0)
            _buildWebPanel(colors, rate)
          else
            _buildAppPanel(colors, rate),
        ],
      ),
    );
  }

  /// 选项卡组件
  Widget _buildSegmentTabs(InviteThemeColors colors) {
    return Row(
      children: [
        Expanded(
          child: _buildTabButton(
            tab: 0,
            title: t.invite.tabWeb,
            subtitle: t.invite.tabWebSub,
            iconBuilder: (selected) => GlobeOutlineIcon(
              size: 19,
              color: selected ? Colors.white : colors.brandDark,
            ),
            colors: colors,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildTabButton(
            tab: 1,
            title: t.invite.tabApp,
            subtitle: t.invite.tabAppSub,
            iconBuilder: (selected) => SmartphoneOutlineIcon(
              size: 19,
              color: selected ? Colors.white : colors.brandDark,
            ),
            colors: colors,
          ),
        ),
      ],
    );
  }

  Widget _buildTabButton({
    required int tab,
    required String title,
    required String subtitle,
    required Widget Function(bool isSelected) iconBuilder,
    required InviteThemeColors colors,
  }) {
    final isSelected = _selectedTab == tab;
    return BouncingButton(
      onTap: () {
        if (_selectedTab != tab) {
          setState(() => _selectedTab = tab);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: isSelected ? null : colors.surface,
          gradient: isSelected
              ? LinearGradient(
                  begin: const Alignment(-0.8, -0.6),
                  end: const Alignment(0.8, 0.6),
                  colors: [colors.soft, colors.surface],
                )
              : null,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.brand : colors.line,
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: colors.brand.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isSelected ? null : colors.soft,
                gradient: isSelected ? colors.btnGrad : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: colors.brand.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: iconBuilder(isSelected),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colors.mute,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 网页邀请面板
  Widget _buildWebPanel(InviteThemeColors colors, int rate) {
    final link = _inviteLink ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 虚线链接输入框容器 (foregroundPainter 确保虚线边框绘制在渐变底色之上)
        RepaintBoundary(
          child: CustomPaint(
            foregroundPainter: DashedRRectPainter(color: colors.brand),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.soft, colors.surface],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.invite.myInviteLink,
                    style: TextStyle(fontSize: 12, color: colors.mute),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    link.isNotEmpty ? link : t.invite.loading,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // 复制邀请链接大按钮
        BouncingButton(
          onTap: () => _copyToClipboard(
            currentVal: link,
            successMessage: t.invite.inviteLinkCopied,
            fetcher: () => _controller.inviteLink(),
            onFetched: (val) => setState(() => _inviteLink = val),
          ),
          child: Container(
            height: 48,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: colors.btnGrad,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: colors.brand.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LinkOutlineIcon(size: 19, color: Colors.white),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    t.invite.copyInviteLink,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        // 3 步流程展示
        TimelineStepItem(
          step: 1,
          title: t.invite.stepWeb1Title,
          description: t.invite.stepWeb1Desc,
          isLast: false,
          colors: colors,
        ),
        TimelineStepItem(
          step: 2,
          title: t.invite.stepWeb2Title,
          description: t.invite.stepWeb2Desc,
          isLast: false,
          colors: colors,
        ),
        TimelineStepItem(
          step: 3,
          title: t.invite.step3Title,
          description: t.invite.step3Desc(rate: rate),
          isLast: true,
          colors: colors,
        ),
      ],
    );
  }

  /// App 邀请面板
  Widget _buildAppPanel(InviteThemeColors colors, int rate) {
    final code = _inviteCode ?? (codes.isNotEmpty ? codes.first.code : '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 虚线邀请码容器 (foregroundPainter 确保虚线边框绘制在渐变底色之上)
        RepaintBoundary(
          child: CustomPaint(
            foregroundPainter: DashedRRectPainter(color: colors.brand),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.soft, colors.surface],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.invite.myInviteCode,
                          style: TextStyle(fontSize: 12, color: colors.mute),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          code.isNotEmpty ? code : t.invite.loading,
                          style: TextStyle(
                            fontFamily: 'SF Mono',
                            fontFamilyFallback: const [
                              'ui-monospace',
                              'Menlo',
                              'Monaco',
                              'Cascadia Mono',
                              'Roboto Mono',
                              'Consolas',
                              'monospace',
                            ],
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            // 根据邀请码长度动态调整字距：6位以下保持2.0，8位及以上收敛至1.5，避免字形宽散
                            letterSpacing: code.length > 6 ? 1.5 : 2.0,
                            height: 1.25,
                            color: colors.brandDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  BouncingButton(
                    onTap: () => _copyToClipboard(
                      currentVal: code,
                      successMessage: t.invite.inviteCodeCopied,
                      fetcher: () => _controller.inviteCode(),
                      onFetched: (val) => setState(() => _inviteCode = val),
                    ),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        gradient: colors.btnGrad,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        t.invite.copy,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // 复制软件下载链接按钮（严格对齐 .btn.soft，全宽紫色渐变大圆角按钮）
        BouncingButton(
          onTap: () => _copyToClipboard(
            currentVal: _downloadLink,
            successMessage: t.invite.downloadLinkCopied,
            fetcher: () => _controller.downloadLink(),
            onFetched: (val) => setState(() => _downloadLink = val),
            failureMessage: t.invite.downloadLinkFailed,
          ),
          child: Container(
            height: 48,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: colors.btnGrad,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: colors.brand.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const DownloadOutlineIcon(size: 19, color: Colors.white),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    t.invite.copyDownloadLink,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        // 3 步流程展示
        TimelineStepItem(
          step: 1,
          title: t.invite.stepApp1Title,
          description: t.invite.stepApp1Desc,
          isLast: false,
          colors: colors,
        ),
        TimelineStepItem(
          step: 2,
          title: t.invite.stepApp2Title,
          description: t.invite.stepApp2Desc,
          isLast: false,
          colors: colors,
        ),
        TimelineStepItem(
          step: 3,
          title: t.invite.step3Title,
          description: t.invite.step3Desc(rate: rate),
          isLast: true,
          colors: colors,
        ),
      ],
    );
  }

  /// 底部钱包卡片（我的佣金 + 划转/提现 + 成功推荐/累计佣金统计）
  Widget _buildWalletCard(
    BuildContext context,
    InviteThemeColors colors,
    UserInfo? u,
    UserCommonConfig? uC, {
    bool isDesktop = false,
    bool isCompact = false,
  }) {
    final commissionBalance = ((u?.commissionBalance ?? 0) / 100)
        .toStringAsFixed(2);
    final currency = (uC != null && uC.currency.isNotEmpty)
        ? uC.currency
        : 'CNY';

    return Container(
      margin: EdgeInsets.only(top: isDesktop ? 0 : 14),
      padding: EdgeInsets.all(isDesktop ? (isCompact ? 16 : 22) : 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.surface, colors.heroTop],
          stops: const [0.30, 1.0],
        ),
        border: Border.all(color: colors.line, width: 1),
        boxShadow: [
          BoxShadow(
            color: colors.brand.withValues(alpha: 0.10),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头部标题 + 金币堆矢量图
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: isCompact ? 32 : 36,
                      height: isCompact ? 32 : 36,
                      decoration: BoxDecoration(
                        gradient: colors.btnGrad,
                        borderRadius: BorderRadius.circular(isCompact ? 10 : 12),
                        boxShadow: [
                          BoxShadow(
                            color: colors.brand.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: WalletHeaderOutlineIcon(
                        size: isCompact ? 17 : 19,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t.invite.myCommission,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isCompact ? 14 : 15,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: isCompact ? 54 : 66,
                height: isCompact ? 38 : 46,
                child: const RepaintBoundary(
                  child: CustomPaint(painter: CoinsPainter()),
                ),
              ),
            ],
          ),
          SizedBox(height: isCompact ? 8 : 10),
          // 佣金金额
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: commissionBalance,
                    style: TextStyle(
                      fontSize: isCompact ? 34 : 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: colors.brandDark,
                    ),
                  ),
                  TextSpan(
                    text: ' $currency',
                    style: TextStyle(
                      fontSize: isCompact ? 13 : 14,
                      fontWeight: FontWeight.w600,
                      color: colors.mute,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: isCompact ? 12 : 16),
          // 操作按钮: 划转 & 提现
          Row(
            children: [
              Expanded(
                child: BouncingButton(
                  onTap: () {
                    showNanoTransferSheet(
                      context,
                      availableBalance: (u?.commissionBalance ?? 0) / 100,
                    );
                  },
                  child: Container(
                    height: isCompact ? 42 : 46,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      gradient: colors.btnGrad,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: colors.brand.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TransferOutlineIcon(
                          size: isCompact ? 17 : 19,
                          color: Colors.white,
                        ),
                        SizedBox(width: isCompact ? 6 : 8),
                        Flexible(
                          child: Text(
                            t.invite.transfer.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isCompact ? 13.5 : 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: isCompact ? 8 : 10),
              Expanded(
                child: BouncingButton(
                  onTap: () {
                    if (uC?.withdrawClose == 1) {
                      _showToast(t.invite.withdraw.closed);
                      return;
                    }
                    showNanoWithdrawSheet(
                      context,
                      availableBalance: (u?.commissionBalance ?? 0) / 100,
                    );
                  },
                  child: Container(
                    height: isCompact ? 42 : 46,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.brand, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        WithdrawOutlineIcon(
                          size: isCompact ? 17 : 19,
                          color: colors.brandDark,
                        ),
                        SizedBox(width: isCompact ? 6 : 8),
                        Flexible(
                          child: Text(
                            t.invite.withdraw.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isCompact ? 13.5 : 15,
                              fontWeight: FontWeight.w600,
                              color: colors.brandDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isCompact ? 10 : 14),
          // 统计数据 (成功推荐 + 累计获得佣金)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 10 : 14,
                    vertical: isCompact ? 10 : 12,
                  ),
                  decoration: BoxDecoration(
                    color: colors.soft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.invite.successfulRecommendations,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isCompact ? 11.5 : 12,
                          color: colors.mute,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '${stat.referralCount}',
                                style: TextStyle(
                                  fontSize: isCompact ? 19 : 21,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink,
                                ),
                              ),
                              TextSpan(
                                text: ' ${t.invite.people}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: colors.mute,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: isCompact ? 8 : 10),
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 10 : 14,
                    vertical: isCompact ? 10 : 12,
                  ),
                  decoration: BoxDecoration(
                    color: colors.soft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.invite.totalCommission,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isCompact ? 11.5 : 12,
                          color: colors.mute,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: stat.totalCommissionAmount
                                    .toStringAsFixed(2),
                                style: TextStyle(
                                  fontSize: isCompact ? 19 : 21,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink,
                                ),
                              ),
                              TextSpan(
                                text: ' $currency',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: colors.mute,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 桌面端规则说明卡片（优雅对齐主题卡片设计）
  Widget _buildRulesCard(
    InviteThemeColors colors,
    int rate, {
    bool isCompact = false,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isCompact ? 16 : 22),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: colors.line, width: 1),
        boxShadow: [
          BoxShadow(
            color: colors.brand.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: isCompact ? 32 : 36,
                height: isCompact ? 32 : 36,
                decoration: BoxDecoration(
                  color: colors.soft,
                  borderRadius: BorderRadius.circular(isCompact ? 10 : 12),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.menu_book_rounded,
                  size: isCompact ? 18 : 20,
                  color: colors.brandDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t.invite.rulesTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isCompact ? 15 : 16,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isCompact ? 10 : 14),
          Text(
            '${t.invite.description} $rate% ${t.invite.commissionRate}',
            style: TextStyle(
              fontSize: isCompact ? 12.5 : 13,
              height: 1.6,
              color: colors.mute,
            ),
          ),
        ],
      ),
    );
  }
}
