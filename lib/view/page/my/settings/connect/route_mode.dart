import 'package:flutter/material.dart';
import 'package:phantom/data/settings.dart';

enum RouteMode {
  global('全局模式', '全局模式', '代理所有流量', true),
  rule('智能模式', '智能模式', '智能识别需要代理的流量', false);

  const RouteMode(
      this.displayName, this.title, this.description, this.isGlobal);

  final String displayName;
  final String title;
  final String description;
  final bool isGlobal;

  static RouteMode fromBool(bool isGlobal) {
    return isGlobal ? RouteMode.global : RouteMode.rule;
  }
}

class RouteModeDialog {
  /// 获取当前路由模式
  static RouteMode get currentRouteMode =>
      RouteMode.fromBool(AppSettings.isGlobalMode.value);

  /// 显示路由模式选择对话框
  static void show(BuildContext context, VoidCallback onChanged) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            '选择路由模式',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...RouteMode.values
                  .map((mode) => _buildRouteModeOptionForDialog(
                      mode, dialogContext, context, onChanged))
                  .toList(),
              const SizedBox(height: 8),
              const Text(
                '修改后需要重新连接才可生效！',
                textAlign: TextAlign.left,
                textWidthBasis: TextWidthBasis.longestLine,
              )
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: TextButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('取消'),
            ),
          ],
        );
      },
    );
  }

  /// 构建对话框中的路由模式选项
  static Widget _buildRouteModeOptionForDialog(
      RouteMode mode,
      BuildContext dialogContext,
      BuildContext context,
      VoidCallback onChanged) {
    final isSelected = currentRouteMode == mode;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
        color: isSelected
            ? Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3)
            : Colors.transparent,
      ),
      child: RadioListTile<RouteMode>(
        title: Text(
          mode.title,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        subtitle: Text(
          mode.description,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        value: mode,
        groupValue: currentRouteMode,
        activeColor: Theme.of(context).colorScheme.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        onChanged: (RouteMode? newMode) {
          if (newMode != null) {
            AppSettings.isGlobalMode.value = newMode.isGlobal;
            Navigator.of(dialogContext).pop();
            onChanged();
          }
        },
      ),
    );
  }
}
