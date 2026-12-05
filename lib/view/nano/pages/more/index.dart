import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/shared/presentation/links.dart';

/// Nano 专属「更多 / 功能列表」页面（紫白高阶卡片风格，移动与桌面端自适应）
class NanoMorePage extends ConsumerWidget {
  const NanoMorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(globalStoreProvider);
    final p = NanoPalette.of(context);
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);

    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : p.bgCanvas,
      appBar: AppBar(
        title: Text(t.menu.more.title),
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leading: Navigator.of(context).canPop() ? const BackButton() : null,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 640;

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 680 : 540),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  isWide ? 24 : 16,
                  12,
                  isWide ? 24 : 16,
                  isWide
                      ? 40
                      : (MediaQuery.paddingOf(context).bottom + 20.0),
                ),
                children: [
                  // ── 功能专区 ──
                  _buildSectionTitle(p, t.menu.more.features.listTileTitle),
                  _buildSectionCard(p, [
                    _NanoMoreItem(
                      title: t.menu.more.features.applyAgent,
                      icon: Icons.handshake_rounded,
                      iconColor: const Color(0xFFE0357F),
                      iconBg: const Color(0x1FE0357F),
                      tag: t.my.recruitingTag,
                      onTap: () => context.push('/apply-agent'),
                    ),
                    _NanoMoreItem(
                      title: t.menu.more.features.officialWebsite,
                      icon: Icons.public_rounded,
                      iconColor: const Color(0xFF0A8FC9),
                      iconBg: const Color(0x210A8FC9),
                      onTap: () => openExternalLink(store.officialWebsiteUri),
                    ),
                  ]),

                  const SizedBox(height: 20),

                  // ── 财务专区 ──
                  _buildSectionTitle(p, t.menu.more.finance.listTileTitle),
                  _buildSectionCard(p, [
                    _NanoMoreItem(
                      title: t.menu.more.finance.order,
                      icon: Icons.receipt_long_rounded,
                      iconColor: p.isDark
                          ? p.brandPrimary
                          : const Color(0xFF6D3DF0),
                      iconBg: p.isDark
                          ? p.surfaceSoft
                          : const Color(0x216D3DF0),
                      onTap: () => context.push('/order'),
                    ),
                  ]),

                  const SizedBox(height: 20),

                  // ── 客户支持与服务 ──
                  _buildSectionTitle(p, t.menu.more.support.listTileTitle),
                  _buildSectionCard(p, [
                    _NanoMoreItem(
                      title: t.menu.more.support.cs,
                      icon: Icons.headset_mic_rounded,
                      iconColor: const Color(0xFF0F9D84),
                      iconBg: const Color(0x240F9D84),
                      onTap: () => openExternalLink(store.customerServiceUri),
                    ),
                    _NanoMoreItem(
                      title: t.menu.more.support.channel,
                      icon: Icons.campaign_rounded,
                      iconColor: const Color(0xFF2F7BF5),
                      iconBg: const Color(0x212F7BF5),
                      onTap: () => openExternalLink(store.telegramUri),
                    ),
                    _NanoMoreItem(
                      title: t.menu.more.support.ticket,
                      icon: Icons.support_agent_rounded,
                      iconColor: const Color(0xFFE08A00),
                      iconBg: const Color(0x24E08A00),
                      onTap: () => context.push('/ticket'),
                    ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(NanoPalette p, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: p.textSecondary,
          letterSpacing: -0.2,
        ),
      ),
    );
  }

  Widget _buildSectionCard(NanoPalette p, List<_NanoMoreItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: p.isDark
              ? p.borderSubtle
              : const Color(0xFF7C5CF5).withValues(alpha: 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: p.divider,
                  indent: 70,
                  endIndent: 16,
                ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: items[i].onTap,
                  hoverColor: p.surfaceSoft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    child: _buildItemContent(p, items[i]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemContent(NanoPalette p, _NanoMoreItem item) {
    return Row(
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (item.tag != null) ...[
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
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
    );
  }
}

class _NanoMoreItem {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String? tag;
  final VoidCallback onTap;

  const _NanoMoreItem({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.tag,
    required this.onTap,
  });
}
