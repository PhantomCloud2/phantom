import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/types/index.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final String? currentVersion;
  final String? newVersion;
  final String? minVersion;
  final String? downloadUrl;
  final bool hasUpdate;
  final bool forceUpdate;

  UpdateInfo({
    this.currentVersion,
    this.newVersion,
    this.minVersion,
    this.downloadUrl,
    this.hasUpdate = false,
    this.forceUpdate = false,
  });
}

class UpdateService {
  static Future<bool> checkAndShowUpdateDialog(
      BuildContext context, GlobalStore store,
      [bool force = true]) async {
    final updateInfo = await checkForUpdates(store, force);
    if (updateInfo.forceUpdate && context.mounted) {
      showForceUpdateDialog(context, store, updateInfo);
      return true;
    }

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

    final versions = store.v;
    AppVersion? versionInfo;
    if (versions != null && versions.isNotEmpty) {
      versionInfo = versions.firstWhere(
        (element) => element.name.toLowerCase() == os.toLowerCase(),
        orElse: () => versions.first,
      );
    }

    String? downloadUrl;
    String? newVersion;
    String? minVersion;

    if (versionInfo != null) {
      newVersion = versionInfo.version;
      minVersion = versionInfo.minVersion;
      downloadUrl = _resolveDownloadUrl(versionInfo, info, store);
    }

    final hasUpdate = newVersion != null &&
        _compareVersion(currentVersion, newVersion) < 0;

    final forceUpdate = minVersion != null &&
        _compareVersion(currentVersion, minVersion) < 0;

    return UpdateInfo(
      currentVersion: currentVersion,
      newVersion: newVersion,
      minVersion: minVersion,
      downloadUrl: downloadUrl,
      hasUpdate: hasUpdate,
      forceUpdate: forceUpdate,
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
      useRootNavigator: false,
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

  static void showForceUpdateDialog(
    BuildContext context,
    GlobalStore store,
    UpdateInfo info,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: Text(t.settings.support.update.forceUpdateTitle),
          content: Text(t.settings.support.update.forceUpdateContent),
          actions: [
            FilledButton(
              onPressed: () async {
                final targetUrl = Platform.isIOS
                    ? store.storeUrl
                    : info.downloadUrl ?? store.owUrl;
                if (targetUrl.isNotEmpty) {
                  final uri = Uri.parse(targetUrl);
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: Text(t.settings.support.update.updateNow),
            ),
          ],
        );
      },
    );
  }

  static String? _resolveDownloadUrl(
    AppVersion versionInfo,
    BaseDeviceInfo deviceInfo,
    GlobalStore store,
  ) {
    if (Platform.isAndroid) {
      final abis = (deviceInfo.data['supportedAbis'] as List?)?.cast<String>();
      final arch = abis != null && abis.isNotEmpty ? abis.first : null;
      return _findUrlByArch(versionInfo.links, arch);
    }

    if (Platform.isWindows) {
      return _findUrlByArch(versionInfo.links, null);
    }

    if (Platform.isMacOS) {
      final arch = deviceInfo.data['arch']?.toString();
      return _findUrlByArch(versionInfo.links, arch);
    }

    if (Platform.isIOS) {
      // iOS 强制引导到 App Store 或官网
      if (store.iosUrl.isNotEmpty) return store.iosUrl;
      if (store.owUrl.isNotEmpty) return store.owUrl;
    }

    return null;
  }

  static String? _findUrlByArch(List<DownloadLink> links, String? arch) {
    if (links.isEmpty) return null;
    if (arch != null) {
      try {
        return links
            .firstWhere(
              (l) => l.architecture.toLowerCase() == arch.toLowerCase(),
            )
            .url;
      } catch (_) {
        // ignore and fallback to first link
      }
    }
    return links.first.url;
  }

  static int _compareVersion(String a, String b) {
    final aParts = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final bParts = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final maxLen = max(aParts.length, bParts.length);

    for (var i = 0; i < maxLen; i++) {
      final av = i < aParts.length ? aParts[i] : 0;
      final bv = i < bParts.length ? bParts[i] : 0;
      if (av > bv) return 1;
      if (av < bv) return -1;
    }
    return 0;
  }
}
