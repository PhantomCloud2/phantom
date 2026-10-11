import 'dart:convert';

import 'package:phantom/data/settings.dart';

/// 离线订阅缓存：保存最近一次连接成功时的未解密订阅密文，并与账号 token 绑定。
/// 登出 / 改密 / 换号后 token 变化，旧缓存自动失效，无需在各处登出逻辑中手动清理。
class OfflineSubStorage {
  /// 保存密文；内容与已有缓存一致时不重复写入。
  static void save({required String rawConfig, required String token}) {
    if (rawConfig.isEmpty || token.isEmpty) return;
    if (read(token) == rawConfig) return;
    AppSettings.offlineEncryptedSub.value = jsonEncode({
      'token': token,
      'raw': rawConfig,
    });
  }

  /// 读取与当前 token 匹配的密文，不存在、已损坏或账号不一致时返回 null。
  static String? read(String currentToken) {
    if (currentToken.isEmpty) return null;
    final value = AppSettings.offlineEncryptedSub.value;
    if (value.isEmpty) return null;
    try {
      final map = jsonDecode(value);
      if (map is! Map<String, dynamic>) return null;
      if (map['token'] != currentToken) return null;
      final raw = map['raw'];
      return raw is String && raw.isNotEmpty ? raw : null;
    } catch (_) {
      return null;
    }
  }

  static void clear() => AppSettings.offlineEncryptedSub.value = '';
}
