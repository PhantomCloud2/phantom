import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:flutter/material.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/shared/presentation/ui_utils.dart';

/// 统一的节点延迟状态徽章组件
class NodeDelayBadge extends StatelessWidget {
  final int delay;

  const NodeDelayBadge({super.key, required this.delay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = getDelayColor(delay);
    final isTimeout = delay > maxDelay || delay == 0;
    final displayDelay = fakeDelay(delay);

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
            isTimeout
                ? Icons.signal_wifi_off
                : displayDelay > 120
                ? Icons.network_wifi_3_bar
                : Icons.signal_wifi_4_bar,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            getDelayText(delay),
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
