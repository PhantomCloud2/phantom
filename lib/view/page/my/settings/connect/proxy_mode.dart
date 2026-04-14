import 'package:flutter/material.dart';
import 'package:phantom/data/settings.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/utils/platform_utils.dart';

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
  /// 获取当前代理模式
  static ProxyMode get currentProxyMode =>
      ProxyMode.fromString(AppSettings.proxyMode.value);

  /// 显示代理模式选择对话框
  static void show(BuildContext context, VoidCallback onChanged) {
    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            t.settings.connection.proxyMode.dialogTitle,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w500),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...ProxyMode.values.map(
                (mode) => _buildProxyModeOptionForDialog(
                  mode,
                  dialogContext,
                  context,
                  onChanged,
                ),
              ),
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

  /// 构建对话框中的代理模式选项
  static Widget _buildProxyModeOptionForDialog(
    ProxyMode mode,
    BuildContext dialogContext,
    BuildContext context,
    VoidCallback onChanged,
  ) {
    final isSelected = currentProxyMode == mode;
    final isDisabled = mode == ProxyMode.tun && PlatformUtils.isMacOS26OrAbove;

    return Opacity(
      opacity: isDisabled ? 0.4 : 1.0,
      child: Container(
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
              ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3)
              : Colors.transparent,
        ),
        child: RadioGroup<ProxyMode>(
          groupValue: currentProxyMode,
          onChanged: (ProxyMode? newMode) {
            if (!isDisabled && newMode != null) {
              AppSettings.proxyMode.value = newMode.value;
              Navigator.of(dialogContext).pop();
              onChanged();
            }
          },
          child: RadioListTile<ProxyMode>(
            title: Text(
              mode.title,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              mode.description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            value: mode,
            enabled: !isDisabled,
            activeColor: Theme.of(context).colorScheme.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }
}
