import 'dart:io';

import 'package:flutter/services.dart';

/// Per-app proxy matching mode for Android VpnService.
enum PerAppProxyMode {
  exclude('exclude'),
  include('include');

  const PerAppProxyMode(this.value);
  final String value;

  static PerAppProxyMode fromString(String? raw) {
    return raw == include.value ? include : exclude;
  }
}

/// Sort options for the installed application list.
enum PerAppSortMode {
  name,
  packageName,
  uid,
  installTime,
  updateTime,
}

/// Persisted per-app proxy configuration (single source of truth in Android Settings).
class PerAppProxyConfig {
  final bool enabled;
  final PerAppProxyMode mode;
  final Set<String> selectedPackages;
  final bool managedMode;
  final Set<String> managedPackages;
  final Set<String> managedOverrides;

  const PerAppProxyConfig({
    this.enabled = false,
    this.mode = PerAppProxyMode.exclude,
    this.selectedPackages = const {},
    this.managedMode = false,
    this.managedPackages = const {},
    this.managedOverrides = const {},
  });

  PerAppProxyMode get effectiveMode =>
      managedMode ? PerAppProxyMode.exclude : mode;

  Set<String> get effectivePackages => managedMode
      ? managedPackages.difference(managedOverrides)
      : selectedPackages;

  bool hasEffectiveDifference(PerAppProxyConfig other) {
    if (enabled != other.enabled) return true;
    if (!enabled) return false;
    if (effectiveMode != other.effectiveMode) return true;
    final a = effectivePackages;
    final b = other.effectivePackages;
    return a.length != b.length || !a.containsAll(b);
  }

  PerAppProxyConfig copyWith({
    bool? enabled,
    PerAppProxyMode? mode,
    Set<String>? selectedPackages,
    bool? managedMode,
    Set<String>? managedPackages,
    Set<String>? managedOverrides,
  }) {
    return PerAppProxyConfig(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      selectedPackages: selectedPackages ?? this.selectedPackages,
      managedMode: managedMode ?? this.managedMode,
      managedPackages: managedPackages ?? this.managedPackages,
      managedOverrides: managedOverrides ?? this.managedOverrides,
    );
  }

  factory PerAppProxyConfig.fromMap(Map<Object?, Object?> map) {
    Set<String> parseSet(Object? raw) {
      if (raw is Iterable) {
        return raw.whereType<String>().where((e) => e.isNotEmpty).toSet();
      }
      return const {};
    }

    return PerAppProxyConfig(
      enabled: map['enabled'] as bool? ?? false,
      mode: PerAppProxyMode.fromString(map['mode'] as String?),
      selectedPackages: parseSet(map['list']),
      managedMode: map['managedMode'] as bool? ?? false,
      managedPackages: parseSet(map['managedList']),
      managedOverrides: parseSet(map['managedOverrides']),
    );
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'mode': mode.value,
        'list': selectedPackages.toList(),
        'managedMode': managedMode,
        'managedList': managedPackages.toList(),
        'managedOverrides': managedOverrides.toList(),
      };
}

/// Metadata for an installed Android package.
class InstalledAppInfo {
  final String packageName;
  final String name;
  final int uid;
  final bool isSystemApp;
  final bool isOffline;
  final bool isDisabled;
  final int installTime;
  final int updateTime;

  const InstalledAppInfo({
    required this.packageName,
    required this.name,
    this.uid = 0,
    this.isSystemApp = false,
    this.isOffline = false,
    this.isDisabled = false,
    this.installTime = 0,
    this.updateTime = 0,
  });

  factory InstalledAppInfo.fromWireList(List<Object?> row) {
    final pkg = row[0] as String? ?? '';
    final rawName = row[1] as String?;
    return InstalledAppInfo(
      packageName: pkg,
      name: (rawName != null && rawName.isNotEmpty) ? rawName : pkg,
      uid: (row[2] as num?)?.toInt() ?? 0,
      isSystemApp: row[3] as bool? ?? false,
      isOffline: row[4] as bool? ?? false,
      isDisabled: row[5] as bool? ?? false,
      installTime: (row[6] as num?)?.toInt() ?? 0,
      updateTime: (row[7] as num?)?.toInt() ?? 0,
    );
  }
}

/// Progress reported during China app DEX scanning.
class PerAppScanProgress {
  final int current;
  final int total;

  const PerAppScanProgress({required this.current, required this.total});

  double get fraction => total <= 0 ? 0.0 : (current / total).clamp(0.0, 1.0);
}

/// Pure filter + sort helper for installed apps.
///
/// [pinnedPackages] pins a snapshot of selected packages to the top so tapping
/// switches does not cause rows to jump under the user's finger.
List<InstalledAppInfo> filterAndSortApps(
  List<InstalledAppInfo> apps, {
  bool hideSystemApps = false,
  bool hideOfflineApps = true,
  bool hideDisabledApps = true,
  String query = '',
  PerAppSortMode sortMode = PerAppSortMode.name,
  bool sortReverse = false,
  Set<String> pinnedPackages = const {},
}) {
  final normalizedQuery = query.trim().toLowerCase();
  final filtered = apps.where((app) {
    if (hideSystemApps && app.isSystemApp) return false;
    if (hideOfflineApps && app.isOffline) return false;
    if (hideDisabledApps && app.isDisabled) return false;
    if (normalizedQuery.isNotEmpty) {
      final matchesName = app.name.toLowerCase().contains(normalizedQuery);
      final matchesPkg =
          app.packageName.toLowerCase().contains(normalizedQuery);
      final matchesUid = app.uid.toString().contains(normalizedQuery);
      if (!matchesName && !matchesPkg && !matchesUid) return false;
    }
    return true;
  }).toList();

  final lowerNames = sortMode == PerAppSortMode.name
      ? <String, String>{
          for (final app in filtered) app.packageName: app.name.toLowerCase(),
        }
      : const <String, String>{};

  filtered.sort((a, b) {
    if (pinnedPackages.isNotEmpty) {
      final aPinned = pinnedPackages.contains(a.packageName);
      final bPinned = pinnedPackages.contains(b.packageName);
      if (aPinned != bPinned) return aPinned ? -1 : 1;
    }

    int cmp;
    switch (sortMode) {
      case PerAppSortMode.name:
        final aName = lowerNames[a.packageName] ?? '';
        final bName = lowerNames[b.packageName] ?? '';
        cmp = aName.compareTo(bName);
        if (cmp == 0) cmp = a.packageName.compareTo(b.packageName);
      case PerAppSortMode.packageName:
        cmp = a.packageName.compareTo(b.packageName);
      case PerAppSortMode.uid:
        cmp = a.uid.compareTo(b.uid);
      case PerAppSortMode.installTime:
        cmp = a.installTime.compareTo(b.installTime);
      case PerAppSortMode.updateTime:
        cmp = a.updateTime.compareTo(b.updateTime);
    }
    return sortReverse ? -cmp : cmp;
  });

  return filtered;
}

/// Parses compact wire-list payloads returned by `get_installed_packages`.
List<InstalledAppInfo> parseInstalledAppsPayload(List<Object?>? raw) {
  if (raw == null || raw.isEmpty) return const [];
  return raw
      .whereType<List<Object?>>()
      .where((row) => row.length >= 8)
      .map(InstalledAppInfo.fromWireList)
      .toList();
}

abstract interface class PerAppProxyService {
  Future<PerAppProxyConfig> getConfig();
  Future<void> saveConfig(PerAppProxyConfig config);
  Future<List<InstalledAppInfo>> getInstalledPackages();
  Future<Uint8List?> getPackageIcon(String packageName, {int size = 72});
  Stream<PerAppScanProgress> watchScanProgress();
  Future<List<String>> scanChinaApps({
    List<String>? packages,
    bool saveToManaged = false,
  });
  Future<bool> reloadVpn();
  Future<bool> requestInstalledAppsPermission();
  Future<bool> openAppSettings();
}

class AndroidPerAppProxyService implements PerAppProxyService {
  static const MethodChannel _channel = MethodChannel(
    'com.phantom.app/platform',
  );
  static const EventChannel _scanProgressChannel = EventChannel(
    'com.phantom.app/per_app_scan_progress',
  );

  bool get _isAndroid => Platform.isAndroid;

  @override
  Future<PerAppProxyConfig> getConfig() async {
    if (!_isAndroid) return const PerAppProxyConfig();
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'get_per_app_proxy_config',
    );
    if (raw == null) return const PerAppProxyConfig();
    return PerAppProxyConfig.fromMap(raw);
  }

  @override
  Future<void> saveConfig(PerAppProxyConfig config) async {
    if (!_isAndroid) return;
    await _channel.invokeMethod<bool>(
      'set_per_app_proxy_config',
      config.toMap(),
    );
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledPackages() async {
    if (!_isAndroid) return const [];
    final raw = await _channel.invokeMethod<List<Object?>>(
      'get_installed_packages',
    );
    return parseInstalledAppsPayload(raw);
  }

  @override
  Future<Uint8List?> getPackageIcon(
    String packageName, {
    int size = 72,
  }) async {
    if (!_isAndroid) return null;
    return _channel.invokeMethod<Uint8List>(
      'get_package_icon',
      {'packageName': packageName, 'size': size},
    );
  }

  @override
  Stream<PerAppScanProgress> watchScanProgress() {
    if (!_isAndroid) return const Stream.empty();
    return _scanProgressChannel.receiveBroadcastStream().map((event) {
      if (event is Map) {
        final current = (event['current'] as num?)?.toInt() ?? 0;
        final total = (event['total'] as num?)?.toInt() ?? 0;
        return PerAppScanProgress(current: current, total: total);
      }
      return const PerAppScanProgress(current: 0, total: 0);
    });
  }

  @override
  Future<List<String>> scanChinaApps({
    List<String>? packages,
    bool saveToManaged = false,
  }) async {
    if (!_isAndroid) return const [];
    final result = await _channel.invokeMethod<List<Object?>>(
      'scan_china_apps',
      {
        'packages': ?packages,
        'saveToManaged': saveToManaged,
      },
    );
    if (result == null) return const [];
    return result.whereType<String>().toList();
  }

  @override
  Future<bool> reloadVpn() async {
    if (!_isAndroid) return false;
    final reloaded = await _channel.invokeMethod<bool>('reload_vpn');
    return reloaded ?? false;
  }

  @override
  Future<bool> requestInstalledAppsPermission() async {
    if (!_isAndroid) return false;
    final granted = await _channel.invokeMethod<bool>(
      'request_installed_apps_permission',
    );
    return granted ?? false;
  }

  @override
  Future<bool> openAppSettings() async {
    if (!_isAndroid) return false;
    final opened = await _channel.invokeMethod<bool>('open_app_settings');
    return opened ?? false;
  }
}
