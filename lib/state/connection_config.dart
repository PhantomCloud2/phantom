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

    // 如果关闭安全DNS，则使用本地DNS
    if (!settings.safeDns) {
      config['dns']["servers"] = [
        {"tag": "google_dns", "type": "udp", "server": "223.5.5.5"},
        {"tag": "ali_dns", "type": "udp", "server": "223.6.6.6"},
      ];
    }

    // 将修改后的配置转换回 JSON 字符串
    String modifiedConfig = jsonEncode(config);

    return modifiedConfig;
  } catch (e) {
    // Invalid configuration must never be passed to the native service.
    throw OperationException(FailureKind.invalidConfig, originalError: e);
  }
}
