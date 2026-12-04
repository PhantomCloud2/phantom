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
      // 桌面平台覆写规则
      final isTun = settings.proxyMode == "tun";

      if (isTun) {
        config['inbounds'] = [
          {
            "type": "tun",
            "tag": "tun-in",
            "stack": "system",
            "mtu": os == 'macos' ? 1500 : 9000,
            "interface_name": os == 'macos' ? "" : BrandConfig.appName,
            "address": ["172.19.0.1/30", "fdfe:dcba:9876::1/126"],
            "auto_route": true,
            "strict_route": true,
            "route_exclude_address": _extractTunRouteExcludeAddress(
              originalConfig,
            ),
          },
          {
            "type": "mixed",
            "tag": "mixed-in",
            "listen": "0.0.0.0",
            "listen_port": settings.listenPort,
            "set_system_proxy": false,
          },
        ];
      } else {
        // 遍历所有规则，移除 "tun-in"
        for (var rule in config["route"]["rules"]) {
          if (rule["inbound"] is List) {
            (rule["inbound"] as List).remove("tun-in");
          }
        }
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

const defaultTunRouteExcludeAddress = <String>[
  '10.0.0.0/8',
  '172.16.0.0/15',
  '172.18.0.0/16',
  '172.20.0.0/14',
  '172.24.0.0/13',
  '192.168.0.0/16',
];

List<String> _extractTunRouteExcludeAddress(
  Map<String, dynamic> originalConfig,
) {
  final inbounds = originalConfig['inbounds'];
  if (inbounds is List) {
    for (final inbound in inbounds) {
      if (inbound is Map && inbound['type'] == 'tun') {
        final raw = inbound['route_exclude_address'];
        if (raw is List) {
          final parsed = raw
              .whereType<String>()
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
          if (parsed.isNotEmpty) return parsed;
        } else if (raw is String && raw.trim().isNotEmpty) {
          return [raw.trim()];
        }
        break;
      }
    }
  }
  return List<String>.from(defaultTunRouteExcludeAddress);
}

