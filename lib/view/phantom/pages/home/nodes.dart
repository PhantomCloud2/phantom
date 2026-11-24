import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/shared/widgets/country_flag_icon.dart';
import 'package:phantom/view/shared/widgets/node_delay_badge.dart';

class NodesPage extends ConsumerStatefulWidget {
  const NodesPage({super.key});

  @override
  ConsumerState<NodesPage> createState() => _NodesPageState();
}

class _NodesPageState extends ConsumerState<NodesPage> {
  Widget _buildNodeCard(
    List<SingboxOutboundGroup> currentGroups,
    String selected,
    dynamic item,
    int index,
  ) {
    final isSelected = selected == item.tag;
    final theme = Theme.of(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Card(
        elevation: isSelected ? 8 : 0,
        shadowColor: isSelected
            ? theme.colorScheme.primary.withValues(alpha: 0.3)
            : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isSelected
              ? BorderSide(color: theme.colorScheme.primary, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            try {
              await ref.read(singboxStateProvider).selectNode(item.tag);
              if (mounted) Navigator.of(context).pop();
            } catch (error) {
              if (mounted) showErrorDialog(context, error: error);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 选中状态指示器
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      width: 2,
                    ),
                    color: isSelected
                        ? theme.colorScheme.primary
                        : Colors.transparent,
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          size: 16,
                          color: theme.colorScheme.onPrimary,
                        )
                      : null,
                ),
                const SizedBox(width: 16),

                // 国旗图标
                if (!isAutoSelectNodeTag(item.tag))
                  CountryFlagIcon(nodeTag: item.tag, height: 24, width: 24)
                else
                  CircleAvatar(
                    key: ValueKey(item.tag),
                    backgroundColor: theme.colorScheme.primaryContainer,
                    radius: 14,
                    child: Icon(
                      Icons.webhook,
                      size: 16,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),

                const SizedBox(width: 12),

                // 节点名称
                Expanded(
                  child: Text(
                    removeFlagEmojis(item.tag),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: isSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                // 延迟信息
                NodeDelayBadge(delay: item.urlTestDelay),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sb = ref.watch(singboxStateProvider);
    // 获取业务层排序好的节点列表
    final groups = sb.groups
        .where((group) => group.type != ProxyType.urltest)
        .toList();
    final selected = groups.isNotEmpty ? groups.first.selected : null;
    final items = sb.sortedOutboundItems;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(t.nodes.pageTitle),
        backgroundColor: theme.colorScheme.surface,
        surfaceTintColor: theme.colorScheme.surfaceTint,
        elevation: 0,
        scrolledUnderElevation: 4,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          // 节点统计信息
          if (items.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(
                  alpha: 0.3,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    t.nodes.count(count: items.length),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (selected != null)
                    Text(
                      '${t.nodes.selected}: ${removeFlagEmojis(selected)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          // 节点列表
          Expanded(
            child: items.isEmpty
                ? (sb.status == const SingboxStatus.started() ||
                        sb.status == const SingboxStatus.starting()
                    ? const Center(child: CircularProgressIndicator())
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 64,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              t.nodes.empty,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              t.nodes.plsLaunch,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ))
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      return _buildNodeCard(
                        groups,
                        selected ?? '',
                        items[index],
                        index,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
