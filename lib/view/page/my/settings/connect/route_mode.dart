import 'package:flutter/material.dart';
import 'package:phantom/data/settings.dart';
import 'package:phantom/gen/translations.g.dart';

enum RouteMode {
  global(true),
  rule(false);

  const RouteMode(this.isGlobal);

  final bool isGlobal;

  /// 获取路由模式的名称
  String getName() {
    switch (this) {
      case RouteMode.global:
        return t.settings.connection.routeMode.mode.global.name;
      case RouteMode.rule:
        return t.settings.connection.routeMode.mode.auto.name;
    }
  }

  /// 获取路由模式的描述
  String getDescription() {
    switch (this) {
      case RouteMode.global:
        return t.settings.connection.routeMode.mode.global.desc;
      case RouteMode.rule:
        return t.settings.connection.routeMode.mode.auto.desc;
    }
  }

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
            t.settings.connection.routeMode.dialogTitle,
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
              Text(
                t.settings.reqReCon,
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
              child: Text(t.general.cancel),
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
          mode.getName(),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        subtitle: Text(
          mode.getDescription(),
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
