import 'package:phantom/state/updates.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:url_launcher/url_launcher.dart';

/// 全局通用的应用版本更新提示对话框
void showAppUpdateDialog(
  BuildContext context,
  String currentVersion,
  String newVersion,
  String downloadUrl,
) {
  showDialog(
    context: context,
    useRootNavigator: false,
    builder: (context) {
      return AlertDialog(
        title: Text(
          t.settings.support.update.dialogTitle,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.system_update,
                    color: Theme.of(context).colorScheme.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t.settings.support.update.newVersion,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${t.settings.support.update.currentVersion}：$currentVersion',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${t.settings.support.update.latestVersion}：$newVersion',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t.settings.support.update.clickToDownload,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.general.cancel),
          ),
          FilledButton(
            onPressed: () {
              launchUrl(
                Uri.parse(downloadUrl),
                mode: LaunchMode.externalApplication,
              );
              Navigator.of(context).pop();
            },
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(t.settings.support.update.download),
          ),
        ],
      );
    },
  );
}

void showForceUpdateDialog(BuildContext context, UpdateInfo info) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(t.settings.support.update.forceUpdateTitle),
        content: Text(t.settings.support.update.forceUpdateContent),
        actions: [
          FilledButton(
            onPressed: info.targetUri == null
                ? null
                : () async {
                    await launchUrl(
                      info.targetUri!,
                      mode: LaunchMode.externalApplication,
                    );
                  },
            child: Text(t.settings.support.update.updateNow),
          ),
        ],
      ),
    ),
  );
}
