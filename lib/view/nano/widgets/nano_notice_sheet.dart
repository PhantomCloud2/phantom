import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// Nano 专属待处理通知抽屉/弹窗 (未支付订单 / 客服回复工单)
///
/// 视觉与 NanoFaqSheet 保持同级别的高质感紫白体系，自适应桌面卡片 Dialog
/// 与移动端底部 BottomSheet 交互。
/// 采用精细化状态选择器（Fine-grained selector），避免网络流量刷新时引发无谓重绘。
class NanoNoticeSheet extends ConsumerWidget {
  final bool isDialog;

  const NanoNoticeSheet({super.key, this.isDialog = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 精细化选择器：仅当未支付订单数或回复工单数发生变化时才触发重绘
    final unpaid = ref.watch(
      globalStoreProvider.select((s) => s.unpaidOrdersCount),
    );
    final replied = ref.watch(
      globalStoreProvider.select((s) => s.repliedTicketsCount),
    );
    final int totalCount = unpaid + replied;
    final p = NanoPalette.of(context);
    final isDark = p.isDark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * (isDialog ? 0.75 : 0.65),
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: isDialog
            ? BorderRadius.circular(24)
            : const BorderRadius.vertical(top: Radius.circular(28)),
        border: isDark ? Border.all(color: p.border, width: 1) : null,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF231C3E), Color(0xFF17122B)]
              : const [Color(0xFFFAF8FF), Colors.white],
          stops: const [0.0, 0.4],
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x80000000) : const Color(0x29342569),
            blurRadius: 40,
            offset: const Offset(0, -12),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isDialog) ...[
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(
                      colors: isDark
                          ? const [
                              Color(0xFF3E3466),
                              Color(0xFF7B5EE8),
                              Color(0xFF3E3466),
                            ]
                          : const [
                              Color(0xFFDED5F6),
                              Color(0xFFAA93EC),
                              Color(0xFFDED5F6),
                            ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ] else
              const SizedBox(height: 20),

            // 头部 Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? const [Color(0xFF33285C), Color(0xFF281F4A)]
                                : const [Color(0xFFEEE8FF), Color(0xFFE1D7FF)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF4B3D80)
                                : const Color(0xE5D5C7F8),
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1A6542FF),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.notifications_active_rounded,
                          size: 22,
                          color: p.brandPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.home.notify,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            t.stats.pendingCount(count: totalCount.toString()),
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textMuted,
                              letterSpacing: 0.2,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  NanoFocusable(
                    focusShape: BoxShape.circle,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark
                            ? const Color(0xFF2A2248)
                            : Colors.white.withValues(alpha: 0.85),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF3E3368)
                              : const Color(0xFFE9E3F3),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 通知卡片列表
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (unpaid > 0)
                      _NoticeItemCard(
                        icon: Icons.receipt_long_rounded,
                        iconBgColors: isDark
                            ? const [Color(0xFF421C27), Color(0xFF34151E)]
                            : const [Color(0xFFFFEEF0), Color(0xFFFFDDE1)],
                        iconBorderColor: isDark
                            ? const Color(0xFF6B2B3D)
                            : const Color(0xFFFFCCD2),
                        iconColor: isDark
                            ? const Color(0xFFFB7185)
                            : const Color(0xFFE5484D),
                        title: t.stats.unpaid,
                        subtitle: t.stats.unpaidDesc,
                        badgeText: t.stats.goPay,
                        badgeBg: isDark
                            ? const Color(0xFF3E1924)
                            : const Color(0xFFFFECEF),
                        badgeTextColor: isDark
                            ? const Color(0xFFFB7185)
                            : const Color(0xFFE5484D),
                        onTap: () {
                          final store = ref.read(globalStoreProvider);
                          Navigator.of(context).pop();
                          context.push('/order').then((_) => store.fetchStat());
                        },
                      ),
                    if (replied > 0) ...[
                      if (unpaid > 0) const SizedBox(height: 10),
                      _NoticeItemCard(
                        icon: Icons.support_agent_rounded,
                        iconBgColors: isDark
                            ? const [Color(0xFF3D2C16), Color(0xFF312210)]
                            : const [Color(0xFFFFF6E6), Color(0xFFFFECC8)],
                        iconBorderColor: isDark
                            ? const Color(0xFF66481D)
                            : const Color(0xFFFFE0A3),
                        iconColor: isDark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFF59E0B),
                        title: t.stats.ticket(count: replied.toString()),
                        subtitle: t.stats.ticketDesc,
                        badgeText: t.stats.goView,
                        badgeBg: isDark
                            ? const Color(0xFF3A2914)
                            : const Color(0xFFFFF4E5),
                        badgeTextColor: isDark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFD97706),
                        onTap: () {
                          final store = ref.read(globalStoreProvider);
                          Navigator.of(context).pop();
                          context
                              .push('/ticket')
                              .then((_) => store.fetchStat());
                        },
                      ),
                    ],
                    if (totalCount == 0) const _NoticeEmptyState(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeEmptyState extends StatelessWidget {
  const _NoticeEmptyState();

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.surfaceSoft,
              border: Border.all(color: p.border, width: 1),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.check_rounded,
              color: p.brandPrimary,
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t.stats.allDone,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 纯无状态条目卡片，性能高且天然拥有原生 hover 与点击反馈
class _NoticeItemCard extends StatelessWidget {
  final IconData icon;
  final List<Color> iconBgColors;
  final Color iconBorderColor;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeBg;
  final Color badgeTextColor;
  final VoidCallback onTap;

  const _NoticeItemCard({
    required this.icon,
    required this.iconBgColors,
    required this.iconBorderColor,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeBg,
    required this.badgeTextColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: p.isDark ? const Color(0x33000000) : const Color(0x0A4F378A),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: iconColor.withValues(alpha: 0.04),
          splashColor: iconColor.withValues(alpha: 0.08),
          highlightColor: iconColor.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // 左侧渐变图标容器
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: iconBgColors,
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: iconBorderColor, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 22, color: iconColor),
                ),
                const SizedBox(width: 12),

                // 中间文案
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: p.textMuted,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // 右侧胶囊动作标签
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: badgeTextColor,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 9.5,
                        color: badgeTextColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
