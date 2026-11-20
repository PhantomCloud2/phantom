import 'dart:io';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/state/providers.dart';

/// 局域网物理接口类型
enum LanInterfaceType {
  wifi,
  ethernet,
  hotspot,
  other,
}

/// 局域网候选 IP 实体
class LanCandidate {
  final String ip;
  final String interfaceName;
  final LanInterfaceType type;
  final int priority;

  const LanCandidate({
    required this.ip,
    required this.interfaceName,
    required this.type,
    required this.priority,
  });

  @override
  String toString() =>
      'LanCandidate($ip, iface: $interfaceName, type: $type, priority: $priority)';
}

/// 局域网 IP 与候选状态封装（支持单次接口枚举与 Riverpod 共享缓存）
class LanIpResult {
  final String bestIp;
  final List<LanCandidate> candidates;

  const LanIpResult({
    required this.bestIp,
    required this.candidates,
  });
}

/// 局域网 IP 解析服务
class LanIpService {
  const LanIpService._();

  static final RegExp _enEthernetRegex = RegExp(r'^en[1-9]\d*$');

  /// RFC 6598 运营商级 NAT (Carrier-Grade NAT / CGNAT)，地址块 100.64.0.0/10
  /// 范围：100.64.0.0 ~ 100.127.255.255，常被运营商用于移动蜂窝数据，不能作为局域网 IP
  static bool isCgnatIPv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    if (a == null || b == null) return false;
    return a == 100 && b >= 64 && b <= 127;
  }

  /// sing-box 默认使用的 TUN 内部虚拟地址集合（参见 connection_config.dart）
  ///
  /// - `172.19.0.0/30` → 可用主机位仅 172.19.0.1 和 172.19.0.2，不能用前缀 `172.19.` 匹配
  ///   否则会误过滤企业/家庭路由器合法分配的 172.19.x.x 局域网 IP。
  /// - `198.18.0.0/15`（198.18.x.x, 198.19.x.x）是 RFC 2544 Benchmarking 保留段，
  ///   sing-box 在某些平台也会使用该段作为内部地址。
  /// - RFC 6598 CGNAT（100.64.0.0/10）。
  static bool isTunOrVirtualIp(String ip) {
    if (ip == '172.19.0.1' || ip == '172.19.0.2') return true;
    if (ip.startsWith('198.18.') || ip.startsWith('198.19.')) return true;
    if (isCgnatIPv4(ip)) return true;
    return false;
  }

  /// 判定网络接口是否为移动蜂窝网络（Cellular WAN）
  ///
  /// 移动蜂窝接口连接的是运营商基带，分配的 IP（常为 10.x.x.x 或 CGNAT 100.64.x.x）
  /// 无法在局域网内被其他设备访问，绝对不可作为局域网共享 IP。
  static bool isCellularInterface(String name) {
    final lower = name.toLowerCase();
    return lower.startsWith('pdp_ip') || // iOS 移动蜂窝数据 (pdp_ip0, pdp_ip1...)
        lower.startsWith('rmnet') || // Android 高通移动蜂窝数据 (rmnet0, rmnet_data0...)
        lower.startsWith('ccmni') || // Android 联发科移动蜂窝数据 (ccmni0, ccmni1...)
        lower.startsWith('wwan') || // 通用无线广域网
        lower.startsWith('cellular') || // 通用蜂窝接口
        lower.startsWith('radio') || // Android 基带无线电
        lower.startsWith('clat') || // Android 464XLAT 转换接口
        lower.startsWith('v4-') || // Android 464XLAT 前缀 (v4-rmnet, v4-pdp)
        lower.startsWith('ppp') || // 点对点拨号
        lower.startsWith('modem'); // 调制解调器
  }

  /// 判定网络接口名称是否为虚拟、隧道、容器或特定系统内部接口
  static bool isVirtualInterface(String name, [String? appName]) {
    final lower = name.toLowerCase();
    if (appName != null &&
        appName.isNotEmpty &&
        lower.contains(appName.toLowerCase())) {
      return true; // 过滤 Windows/macOS 下以 App 品牌名（如 Nano, Phantom）命名的 TUN 适配器
    }
    return lower.contains('virtual') ||
        lower.contains('vethernet') || // Windows Hyper-V 虚拟交换机网卡
        lower.contains('hyper-v') ||
        lower.contains('vmware') ||
        lower.contains('vbox') ||
        lower.contains('wsl') ||
        lower.contains('docker') ||
        lower.contains('tailscale') ||
        lower.contains('sing-box') ||
        lower.contains('wireguard') ||
        lower.contains('wintun') ||
        lower.contains('npcap') || // Npcap 抓包/回环适配器
        lower.contains('*') || // Windows 虚拟小端口适配器（如 "本地连接* 1"）
        lower.startsWith('utun') ||
        lower.startsWith('tun') ||
        lower.startsWith('tap') ||
        lower.startsWith('veth') ||
        lower.startsWith('br-') || // Docker 网桥
        lower.startsWith('ipsec') ||
        lower.startsWith('gif') ||
        lower.startsWith('stf') ||
        lower.startsWith('anpi') ||
        lower.startsWith('pktap') ||
        lower.startsWith('awdl') || // Apple 点对点链路
        lower.startsWith('llw') || // Apple 低延迟链路
        lower.startsWith('p2p') || // Wi-Fi Direct 点对点
        lower.startsWith('dummy') ||
        lower.startsWith('lo');
  }

  /// 判定接口是否为 Wi-Fi 接口
  static bool isWifiInterface(String name) {
    final lower = name.toLowerCase();
    return lower.contains('wlan') ||
        lower.contains('wifi') ||
        lower.contains('wi-fi') ||
        lower.contains('wireless') ||
        lower.startsWith('wlp') ||
        lower.startsWith('wlx') ||
        lower == 'en0';
  }

  /// 判定接口是否为以太网（有线网络）接口
  static bool isEthernetInterface(String name) {
    final lower = name.toLowerCase();
    // Windows 下含 '*' 的多为 Wi-Fi Direct 或移动热点虚拟适配器，如 "本地连接* 1"
    if (lower.contains('*')) return false;

    if (lower.startsWith('eth') ||
        lower.startsWith('eno') ||
        lower.startsWith('ens') ||
        lower.startsWith('enp') ||
        lower.contains('ethernet') ||
        lower.contains('以太网') ||
        lower.contains('本地连接')) {
      return true;
    }
    // macOS / iOS 上除 en0 外的有线网卡 (en1, en2 等)
    return _enEthernetRegex.hasMatch(lower);
  }

  /// 判定接口是否为个人热点 / 局域网 AP 模式接口
  static bool isHotspotInterface(String name, [String? ip]) {
    final lower = name.toLowerCase();
    if (lower.startsWith('bridge100') ||
        lower.startsWith('ap0') ||
        lower.startsWith('softap') ||
        lower.startsWith('swlan')) {
      return true;
    }
    // iOS 个人热点网关 IP 默认处于 172.20.10.0/28 网段
    if (lower.startsWith('bridge') && ip != null && ip.startsWith('172.20.10.')) {
      return true;
    }
    return false;
  }

  /// 计算接口优先级评分
  ///
  /// - Wi-Fi: 100
  /// - Ethernet: 80
  /// - Hotspot AP: 60
  /// - Other Physical: 40
  /// - Generic Bridge: 30
  /// - Cellular / Virtual: -1 (排除)
  static int calculatePriority({
    required String name,
    required String ip,
    String? appName,
  }) {
    if (isCellularInterface(name)) return -1;
    if (isVirtualInterface(name, appName)) return -1;
    if (isTunOrVirtualIp(ip)) return -1;

    if (isWifiInterface(name)) return 100;
    if (isEthernetInterface(name)) return 80;
    if (isHotspotInterface(name, ip)) return 60;
    if (name.toLowerCase().startsWith('bridge')) return 30;

    return 40;
  }

  /// 判断 IPv4 是否属于 RFC 1918 私网网段
  static bool isPrivateIPv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    final c = int.tryParse(parts[2]);
    final d = int.tryParse(parts[3]);
    if (a == null || b == null || c == null || d == null) return false;
    if (a < 0 || a > 255 || b < 0 || b > 255 || c < 0 || c > 255 || d < 0 || d > 255) {
      return false;
    }
    if (a == 10) return true; // 10.0.0.0/8
    if (a == 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12
    if (a == 192 && b == 168) return true; // 192.168.0.0/16
    return false;
  }

  /// 获取所有可用局域网候选 IP，按优先级降序排列
  static List<LanCandidate> getAvailableLanCandidates(
    Iterable<NetworkInterface> interfaces, [
    String? appName,
  ]) {
    final candidates = <LanCandidate>[];

    for (final iface in interfaces) {
      final lowerName = iface.name.toLowerCase();
      // 快速前置判断：蜂窝网卡和虚拟网卡整卡跳过
      if (isCellularInterface(lowerName) || isVirtualInterface(lowerName, appName)) {
        continue;
      }

      final isWifi = isWifiInterface(lowerName);
      final isEth = !isWifi && isEthernetInterface(lowerName);

      for (final addr in iface.addresses) {
        if (addr.type != InternetAddressType.IPv4 ||
            addr.isLoopback ||
            addr.isLinkLocal) {
          continue;
        }
        final ip = addr.address;
        if (!isPrivateIPv4(ip) || isTunOrVirtualIp(ip)) {
          continue;
        }

        final int priority;
        final LanInterfaceType type;

        if (isWifi) {
          priority = 100;
          type = LanInterfaceType.wifi;
        } else if (isEth) {
          priority = 80;
          type = LanInterfaceType.ethernet;
        } else if (isHotspotInterface(lowerName, ip)) {
          priority = 60;
          type = LanInterfaceType.hotspot;
        } else if (lowerName.startsWith('bridge')) {
          priority = 30;
          type = LanInterfaceType.other;
        } else {
          priority = 40;
          type = LanInterfaceType.other;
        }

        candidates.add(
          LanCandidate(
            ip: ip,
            interfaceName: iface.name,
            type: type,
            priority: priority,
          ),
        );
      }
    }

    candidates.sort((a, b) => b.priority.compareTo(a.priority));
    return candidates;
  }

  /// 从网络接口列表中挑选最优物理私网 IPv4
  static String pickBestLanIp(
    Iterable<NetworkInterface> interfaces, [
    String? appName,
  ]) {
    final candidates = getAvailableLanCandidates(interfaces, appName);
    if (candidates.isNotEmpty) {
      return candidates.first.ip;
    }

    // 回退层 1：无高分候选时，回退到虚拟接口上的私网 IPv4（例如 Docker/测试容器环境）
    for (final iface in interfaces) {
      if (isCellularInterface(iface.name)) continue;

      for (final addr in iface.addresses) {
        if (addr.type == InternetAddressType.IPv4 &&
            !addr.isLoopback &&
            !addr.isLinkLocal) {
          final ip = addr.address;
          if (isPrivateIPv4(ip) && !isTunOrVirtualIp(ip)) {
            return ip;
          }
        }
      }
    }

    // 回退层 2：非回环、非链路本地、非虚拟接口的任意 IPv4（覆盖公网 IP 测试场景）
    for (final iface in interfaces) {
      if (isCellularInterface(iface.name)) continue;
      if (isVirtualInterface(iface.name, appName)) continue;
      for (final addr in iface.addresses) {
        if (addr.type == InternetAddressType.IPv4 &&
            !addr.isLoopback &&
            !addr.isLinkLocal &&
            !addr.address.startsWith('169.254.') &&
            !isTunOrVirtualIp(addr.address)) {
          return addr.address;
        }
      }
    }

    return '127.0.0.1';
  }

  /// 异步枚举物理网卡，获取本机在局域网中的 IP 地址
  static Future<String> getLocalIpAddress({
    String? appName,
    Future<List<NetworkInterface>> Function()? listInterfaces,
  }) async {
    try {
      final interfaces = listInterfaces != null
          ? await listInterfaces()
          : await NetworkInterface.list(
              includeLoopback: false,
              type: InternetAddressType.IPv4,
            );
      return pickBestLanIp(interfaces, appName);
    } catch (_) {
      return '127.0.0.1';
    }
  }
}

/// 局域网状态共享 Provider（执行单次 NetworkInterface.list，供候选列表与最优 IP 共享，杜绝重复调用）
final lanStateProvider = FutureProvider.autoDispose<LanIpResult>((ref) async {
  final brand = ref.watch(brandConfigProvider);
  try {
    final interfaces = await NetworkInterface.list(
      includeLoopback: false,
      type: InternetAddressType.IPv4,
    );
    final candidates =
        LanIpService.getAvailableLanCandidates(interfaces, brand.appName);
    final bestIp = candidates.isNotEmpty
        ? candidates.first.ip
        : LanIpService.pickBestLanIp(interfaces, brand.appName);
    return LanIpResult(bestIp: bestIp, candidates: candidates);
  } catch (_) {
    return const LanIpResult(bestIp: '127.0.0.1', candidates: []);
  }
});

/// 局域网候选 IP 列表 Provider（带网卡类型与优先级）
final lanCandidatesProvider =
    FutureProvider.autoDispose<List<LanCandidate>>((ref) async {
  final state = await ref.watch(lanStateProvider.future);
  return state.candidates;
});

/// 用户手动选择的局域网 IP 控制器
class SelectedLanIpNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? ip) => state = ip;
}

/// 用户手动选择的局域网 IP（多网卡时使用，默认 null 即使用最高评分 IP）
final selectedLanIpProvider =
    NotifierProvider<SelectedLanIpNotifier, String?>(
  SelectedLanIpNotifier.new,
);

/// 局域网 IP Provider（自动关联当前品牌名以过滤专属 TUN 接口，页面进入后带 Future 缓存）
final lanIpProvider = FutureProvider.autoDispose<String>((ref) async {
  final manualIp = ref.watch(selectedLanIpProvider);
  if (manualIp != null && manualIp.isNotEmpty) {
    return manualIp;
  }
  final state = await ref.watch(lanStateProvider.future);
  return state.bestIp;
});
