import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';

enum ProxyMode {
  mixed('mixed'),
  tun('tun');

  const ProxyMode(this.value);

  final String value;

  /// 获取标题
  String get title {
    switch (this) {
      case ProxyMode.mixed:
        return t.settings.connection.proxyMode.mode.mixed.name;
      case ProxyMode.tun:
        return t.settings.connection.proxyMode.mode.tun.name;
    }
  }

  /// 获取描述
  String get description {
    switch (this) {
      case ProxyMode.mixed:
        return t.settings.connection.proxyMode.mode.mixed.desc;
      case ProxyMode.tun:
        return t.settings.connection.proxyMode.mode.tun.desc;
    }
  }

  static ProxyMode fromString(String value) {
    return ProxyMode.values.firstWhere(
      (mode) => mode.value == value,
      orElse: () => ProxyMode.mixed,
    );
  }
}

class ProxyModeDialog {
  static Future<ProxyMode?> show(
    BuildContext context, {
    required ProxyMode current,
    required bool tunSupported,
  }) {
    return showDialog<ProxyMode>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.settings.connection.proxyMode.dialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in ProxyMode.values)
              ListTile(
                title: Text(mode.title),
                subtitle: Text(mode.description),
                selected: mode == current,
                enabled: mode != ProxyMode.tun || tunSupported,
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
