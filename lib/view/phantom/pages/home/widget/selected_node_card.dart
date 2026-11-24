import 'package:phantom/gen/translations.g.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/shared/widgets/country_flag_icon.dart';
import 'package:phantom/view/shared/widgets/node_delay_badge.dart';

/// 首页选中的节点卡片展示（从 Store 剥离为独立的 Presentational Widget）
class SelectedNodeCard extends ConsumerWidget {
  const SelectedNodeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sb = ref.watch(singboxStateProvider);
    final isStarted = sb.status == const SingboxStatus.started();
    final tokens = PhantomTokens.of(context);
    final borderRadius = tokens.cardRadius;
    final selected = sb.selected;
    final nodeDelay = sb.nodeDelay;

    return Card(
      shadowColor: theme.colorScheme.shadow.withValues(alpha: 0.08),
      elevation: tokens.cardElevation,
      color: theme.colorScheme.onPrimary.withValues(alpha: 0.8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(
          color: theme.colorScheme.outline.withValues(
            alpha: tokens.cardBorderOpacity,
          ),
          width: tokens.cardBorderWidth,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        onTap: () {
          if (!isStarted) return;
          if (sb.groups.isEmpty) return;
          context.push('/nodes');
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (!isAutoSelectNodeTag(selected))
                CountryFlagIcon(nodeTag: selected, height: 24, width: 24)
              else
                CircleAvatar(
                  key: ValueKey(selected),
                  backgroundColor: theme.colorScheme.primaryContainer,
                  radius: 14,
                  child: Icon(
                    Icons.webhook,
                    size: 16,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  selected.isEmpty
                      ? t.proxies.unSelect
                      : removeFlagEmojis(selected),
                  style: TextStyle(
                    fontSize: theme.textTheme.titleMedium?.fontSize,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                ),
              ),
              NodeDelayBadge(delay: nodeDelay),
              const SizedBox(width: 6),
              CircleAvatar(
                backgroundColor: theme.colorScheme.secondary.withValues(
                  alpha: 0.1,
                ),
                radius: 14,
                child: Icon(
                  Icons.keyboard_arrow_right,
                  size: 16,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
