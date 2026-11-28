import 'dart:math';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/models/index.dart';

class UpdateInfo {
  final String? currentVersion, newVersion, minVersion, downloadUrl;
  final Uri? targetUri;
  final bool hasUpdate, forceUpdate;
  const UpdateInfo({
    this.currentVersion,
    this.newVersion,
    this.minVersion,
    this.downloadUrl,
    this.targetUri,
    this.hasUpdate = false,
    this.forceUpdate = false,
  });
}

/// Platform-neutral version selection; all device / network data is supplied.
class UpdateService {
  static UpdateInfo evaluate({
    required List<AppVersion> versions,
    required AppDeviceInfo device,
    required String officialUrl,
    required String iosUrl,
    required String storeUrl,
  }) {
    final version = versions.isEmpty
        ? null
        : versions.firstWhere(
            (item) => item.name.toLowerCase() == device.os.toLowerCase(),
            orElse: () => versions.first,
          );
    final download = device.os == 'ios'
        ? (iosUrl.isNotEmpty
              ? iosUrl
              : (officialUrl.isNotEmpty
                    ? officialUrl
                    : (version == null
                          ? null
                          : _findUrlByArch(
                              version.links,
                              device.architecture,
                            ))))
        : version == null
        ? null
        : _findUrlByArch(version.links, device.architecture);
    final target = device.os == 'ios'
        ? (storeUrl.isNotEmpty ? storeUrl : (download ?? officialUrl))
        : download ?? officialUrl;
    return UpdateInfo(
      currentVersion: device.version,
      newVersion: version?.version,
      minVersion: version?.minVersion,
      downloadUrl: download,
      targetUri: target.isEmpty ? null : Uri.tryParse(target),
      hasUpdate:
          version != null &&
          _compareVersion(device.version, version.version) < 0,
      forceUpdate:
          version?.minVersion != null &&
          _compareVersion(device.version, version!.minVersion!) < 0,
    );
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
