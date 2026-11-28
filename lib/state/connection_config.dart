import 'dart:convert';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/errors/app_exception.dart';

String patchConnectionConfig(
  Map<String, dynamic> originalConfig,
  ConnectionSettings settings,
  String os,
) {
  try {
    // 解析 JSON 配置
    final config =
        jsonDecode(jsonEncode(originalConfig)) as Map<String, dynamic>;

    if (settings.isGlobalMode) {
      config['experimental']['clash_api']['default_mode'] = '全局代理';

      // 老配置
      // config['route'].remove('rule_set');
      // config['route']['rules'] = (config['route']['rules'] as List)
      //     .where((rule) =>
      //         rule['rule_set'] != 'geoip-cn' &&
      //         rule['rule_set'] != 'geosite-cn')
      //     .toList();
    }

    // 根据平台设置不同的 inbounds
    if (os == 'android' || os == 'ios') {
      // 移动平台覆写规则
    } else {
      // 桌面平台覆写规则（macOS 固定使用默认混合/系统代理模式）
      final isTun = os != 'macos' && settings.proxyMode == "tun";

      if (!isTun) {
        // 遍历所有规则
        for (var rule in config["route"]["rules"]) {
          if (rule["inbound"] is List) {
            // 移除 "tun-in"
            (rule["inbound"] as List).remove("tun-in");
          }
        }
      }

      if (isTun) {
        config['inbounds'] = [
          {
            "type": "tun",
            "tag": "tun-in",
            "stack": "system",
            "mtu": 9000,
            "interface_name": os == 'macos' ? "" : BrandConfig.appName,
            "address": ["172.19.0.0/30", "fdfe:dcba:9876::0/126"],
            "auto_route": true,
            "strict_route": true,
            "platform": {
              "http_proxy": {
                "enabled": true,
                "server": "0.0.0.0",
                "server_port": settings.listenPort,
              },
            },
          },
        ];
      } else {
        config['inbounds'] = [
          {
            "type": "mixed",
            "tag": "mixed-in",
            "listen": "0.0.0.0",
            "listen_port": settings.listenPort,
            "set_system_proxy": true,
          },
        ];
      }
    }

    // 如果关闭安全DNS，则将外部上游DNS原地替换为本地UDP DNS，保留 fakeip/local 等特殊服务与原有 tag
    if (!settings.safeDns) {
      _patchLocalDns(config);
    }

    // 将修改后的配置转换回 JSON 字符串
    String modifiedConfig = jsonEncode(config);

    return modifiedConfig;
  } catch (e) {
    // Invalid configuration must never be passed to the native service.
    throw OperationException(FailureKind.invalidConfig, originalError: e);
  }
}

const _preservedDnsServerTypes = {'fakeip', 'local', 'hosts', 'dhcp'};
const _defaultLocalDnsServers = [
  (tag: 'google_dns', server: '223.5.5.5'),
  (tag: 'ali_dns', server: '223.6.6.6'),
];

bool _isPreservedDnsServer(Map<String, dynamic> server) {
  final type = server['type']?.toString().toLowerCase();
  final tag = server['tag']?.toString().toLowerCase();
  return (type != null && _preservedDnsServerTypes.contains(type)) ||
      tag == 'fakeip';
}

Map<String, dynamic> _udpDnsServer(String tag, String server) => {
  'tag': tag,
  'type': 'udp',
  'server': server,
};

String _resolveLocalDnsIp(String tag, int upstreamIndex) {
  for (final entry in _defaultLocalDnsServers) {
    if (entry.tag == tag) return entry.server;
  }
  return _defaultLocalDnsServers[upstreamIndex % _defaultLocalDnsServers.length]
      .server;
}

/// 将上游加密 DNS 原地替换为本地明文 UDP DNS，保留服务器 tag 及 fakeip 等内部服务。
void _patchLocalDns(Map<String, dynamic> config) {
  final dns = config['dns'];
  if (dns is! Map<String, dynamic>) return;
  final rawServers = dns['servers'];
  if (rawServers is! List) return;

  final patchedServers = <dynamic>[];
  var upstreamIndex = 0;

  for (final item in rawServers) {
    final serverMap = Map<String, dynamic>.from(item as Map);
    if (_isPreservedDnsServer(serverMap)) {
      patchedServers.add(serverMap);
      continue;
    }

    final existingTag = serverMap['tag']?.toString();
    final fallbackTag =
        _defaultLocalDnsServers[upstreamIndex % _defaultLocalDnsServers.length]
            .tag;
    final tag = (existingTag != null && existingTag.isNotEmpty)
        ? existingTag
        : fallbackTag;

    patchedServers.add(_udpDnsServer(tag, _resolveLocalDnsIp(tag, upstreamIndex)));
    upstreamIndex++;
  }

  if (upstreamIndex == 0) {
    final existingTags = patchedServers
        .map((s) => (s as Map)['tag']?.toString())
        .whereType<String>()
        .toSet();
    for (final entry in _defaultLocalDnsServers) {
      if (!existingTags.contains(entry.tag)) {
        patchedServers.add(_udpDnsServer(entry.tag, entry.server));
      }
    }
  }

  dns['servers'] = patchedServers;
}
