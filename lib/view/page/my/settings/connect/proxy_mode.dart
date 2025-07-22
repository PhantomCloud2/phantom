import 'package:flutter/material.dart';
import 'package:phantom/data/settings.dart';

enum ProxyMode {
  mixed('默认', '默认', '仅接管该设备上浏览器的流量，并同时开启一条本地 HTTP/SOCKS5 隧道', 'mixed'),
  tun('虚拟网卡', '虚拟网卡', '接管该设备上的所有应用流量，隐私性更强，玩游戏首选', 'tun');

  const ProxyMode(this.displayName, this.title, this.description, this.value);

  final String displayName;
  final String title;
  final String description;
  final String value;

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
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            '选择代理模式',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...ProxyMode.values
                  .map((mode) => _buildProxyModeOptionForDialog(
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

  /// 构建对话框中的代理模式选项
  static Widget _buildProxyModeOptionForDialog(
      ProxyMode mode,
      BuildContext dialogContext,
      BuildContext context,
      VoidCallback onChanged) {
    final isSelected = currentProxyMode == mode;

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
      child: RadioListTile<ProxyMode>(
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
        groupValue: currentProxyMode,
        activeColor: Theme.of(context).colorScheme.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        onChanged: (ProxyMode? newMode) {
          if (newMode != null) {
            AppSettings.proxyMode.value = newMode.value;
            Navigator.of(dialogContext).pop();
            onChanged();
          }
        },
      ),
    );
  }
}
