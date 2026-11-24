import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/shared/presentation/ui_utils.dart';

/// 统一的节点延迟状态徽章组件
class NodeDelayBadge extends StatelessWidget {
  final int delay;

  const NodeDelayBadge({super.key, required this.delay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = resolveDelay(delay);
    final color = getDelayColorForLevel(info.level);
    final iconData = switch (info.level) {
      DelayLevel.timeout => Icons.signal_wifi_off,
      DelayLevel.slow => Icons.network_wifi_2_bar,
      DelayLevel.medium => Icons.network_wifi_3_bar,
      DelayLevel.good => Icons.signal_wifi_4_bar,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            iconData,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            formatDelayText(info),
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
