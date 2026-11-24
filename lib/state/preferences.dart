import 'dart:convert';
import 'package:phantom/config/brand_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Storage port shared by session, settings and offline connections.
abstract interface class Preferences {
  T read<T>(String key, T fallback);
  Future<void> write<T>(String key, T value);
  Future<void> remove(String key);
}

class SharedPreferencesAdapter implements Preferences {
  final SharedPreferences preferences;
  SharedPreferencesAdapter(this.preferences);
  @override
  T read<T>(String key, T fallback) => preferences.get(key) as T? ?? fallback;
  @override
  Future<void> write<T>(String key, T value) async {
    final bool saved;
    if (value is String) {
      saved = await preferences.setString(key, value);
    } else if (value is bool) {
      saved = await preferences.setBool(key, value);
    } else if (value is int) {
      saved = await preferences.setInt(key, value);
    } else if (value is double) {
      saved = await preferences.setDouble(key, value);
    } else {
      throw ArgumentError.value(value);
    }
    if (!saved) throw StateError('Could not persist $key');
  }

  @override
  Future<void> remove(String key) async {
    if (!await preferences.remove(key)) {
      throw StateError('Could not remove $key');
    }
  }
}

class ConnectionSettings {
  final String proxyMode;
  final int listenPort;
  final bool isGlobalMode;
  final bool safeDns;
  const ConnectionSettings({
    this.proxyMode = 'mixed',
    this.listenPort = BrandConfig.fallbackListenPort,
    this.isGlobalMode = false,
    this.safeDns = true,
  });
  factory ConnectionSettings.read(
    Preferences p, {
    bool tunSupported = true,
  }) {
    final storedMode = p.read('proxyMode', 'mixed');
    return ConnectionSettings(
      proxyMode: tunSupported ? storedMode : 'mixed',
      listenPort: p.read('listenPort', BrandConfig.defaultListenPort),
      isGlobalMode: p.read('isGlobalMode', false),
      safeDns: p.read('safeDns', true),
    );
  }
  ConnectionSettings copyWith({
    String? proxyMode,
    int? listenPort,
    bool? isGlobalMode,
    bool? safeDns,
  }) => ConnectionSettings(
    proxyMode: proxyMode ?? this.proxyMode,
    listenPort: listenPort ?? this.listenPort,
    isGlobalMode: isGlobalMode ?? this.isGlobalMode,
    safeDns: safeDns ?? this.safeDns,
  );
}

class OfflineSubscriptionCache {
  final Preferences preferences;
  OfflineSubscriptionCache(this.preferences);
  String? read(String token) {
    if (token.isEmpty) return null;
    try {
      final data = jsonDecode(preferences.read('offline_encrypted_sub', ''));
      if (data is Map &&
          data['token'] == token &&
          data['raw'] is String &&
          (data['raw'] as String).isNotEmpty) {
        return data['raw'];
      }
    } catch (_) {
      /* Invalid or absent cache. */
    }
    return null;
  }

  Future<void> save(String raw, String token) async {
    if (raw.isEmpty || token.isEmpty || read(token) == raw) return;
    await preferences.write(
      'offline_encrypted_sub',
      jsonEncode({'token': token, 'raw': raw}),
    );
  }

  Future<void> clear() => preferences.remove('offline_encrypted_sub');
}
