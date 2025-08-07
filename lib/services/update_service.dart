import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final String? currentVersion;
  final String? newVersion;
  final String? downloadUrl;
  final bool hasUpdate;

  UpdateInfo({
    this.currentVersion,
    this.newVersion,
    this.downloadUrl,
    this.hasUpdate = false,
  });
}

class UpdateService {
  static Future<bool> checkAndShowUpdateDialog(
      BuildContext context, GlobalStore store,
      [bool force = true]) async {
    final updateInfo = await checkForUpdates(store, force);
    if (updateInfo.hasUpdate && context.mounted) {
      showUpdateDialog(
        context,
        updateInfo.currentVersion ?? '',
        updateInfo.newVersion ?? '',
        updateInfo.downloadUrl ?? '',
      );
      return true;
    }
    return false;
  }

  static Future<UpdateInfo> checkForUpdates(GlobalStore store,
      [bool force = true]) async {
    if (force || store.v == null) await store.fetchVersion();
    final cur = await PackageInfo.fromPlatform();
    final currentVersion = cur.version;

    final info = await DeviceInfoPlugin().deviceInfo;
    // 判断当前系统
    final os = Platform.operatingSystem;
    final v = store.v?.firstWhere(
      (element) => element.name.toLowerCase() == os.toLowerCase(),
    );

    String? downloadUrl;
    if (Platform.isAndroid) {
      var architecture = info.data['supportedAbis'].first;
      downloadUrl =
          v?.links.firstWhere((l) => l.architecture == architecture).url;
    } else if (Platform.isWindows) {
      downloadUrl = v?.links.first.url;
    } else if (Platform.isMacOS) {
      var architecture = info.data['arch'];
      downloadUrl =
          v?.links.firstWhere((l) => l.architecture == architecture).url;
    } else if (Platform.isIOS) {
      // TODO: 引导去 AppStore
    }

    final newVersion = v?.version;
    if (downloadUrl == null) {
      return UpdateInfo(
        currentVersion: currentVersion,
        newVersion: newVersion,
        hasUpdate: false,
      );
    }

    // 比较版本
    final hasUpdate = newVersion != null && newVersion != cur.version;

    return UpdateInfo(
      currentVersion: currentVersion,
      newVersion: newVersion,
      downloadUrl: downloadUrl,
      hasUpdate: hasUpdate,
    );
  }

  static void showUpdateDialog(
    BuildContext context,
    String currentVersion,
    String newVersion,
    String downloadUrl,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            t.settings.support.update.dialogTitle,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withOpacity(0.3),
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
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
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
                // 跳转到下载链接
                launchUrl(Uri.parse(downloadUrl),
                    mode: LaunchMode.externalApplication);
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
}
