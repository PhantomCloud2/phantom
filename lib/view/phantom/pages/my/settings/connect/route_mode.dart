import 'package:material_ui/material_ui.dart';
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
  static Future<RouteMode?> show(
    BuildContext context, {
    required RouteMode current,
  }) {
    return showDialog<RouteMode>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.settings.connection.routeMode.dialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in RouteMode.values)
              ListTile(
                title: Text(mode.getName()),
                subtitle: Text(mode.getDescription()),
                selected: mode == current,
                enabled: true,
                trailing: mode == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(dialogContext).pop(mode),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(t.general.cancel),
          ),
        ],
      ),
    );
  }
}
