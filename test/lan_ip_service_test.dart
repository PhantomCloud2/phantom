import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/services/lan_ip_service.dart';

class _FakeNetworkInterface implements NetworkInterface {
  @override
  final String name;
  @override
  final List<InterfaceAddress> addresses;

  _FakeNetworkInterface({
    required this.name,
    required this.addresses,
  });

  @override
  int get index => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeInternetAddress implements InterfaceAddress {
  @override
  final String address;

  _FakeInternetAddress(this.address);

  @override
  InternetAddressType get type => InternetAddressType.IPv4;

  @override
  bool get isLoopback => false;

  @override
  bool get isLinkLocal => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('LanIpService', () {
    test('isPrivateIPv4 validates RFC 1918 subnets', () {
      expect(LanIpService.isPrivateIPv4('192.168.1.100'), isTrue);
      expect(LanIpService.isPrivateIPv4('10.0.0.5'), isTrue);
      expect(LanIpService.isPrivateIPv4('172.16.0.1'), isTrue);
      expect(LanIpService.isPrivateIPv4('172.31.255.254'), isTrue);

      expect(LanIpService.isPrivateIPv4('172.32.0.1'), isFalse);
      expect(LanIpService.isPrivateIPv4('8.8.8.8'), isFalse);
      expect(LanIpService.isPrivateIPv4('127.0.0.1'), isFalse);
      expect(LanIpService.isPrivateIPv4('invalid'), isFalse);
    });

    test('isCgnatIPv4 validates RFC 6598 100.64.0.0/10 block', () {
      expect(LanIpService.isCgnatIPv4('100.64.0.1'), isTrue);
      expect(LanIpService.isCgnatIPv4('100.100.50.25'), isTrue);
      expect(LanIpService.isCgnatIPv4('100.127.255.254'), isTrue);

      expect(LanIpService.isCgnatIPv4('100.63.255.255'), isFalse);
      expect(LanIpService.isCgnatIPv4('100.128.0.1'), isFalse);
      expect(LanIpService.isCgnatIPv4('192.168.1.1'), isFalse);
    });

    test('isCellularInterface identifies mobile data interfaces', () {
      expect(LanIpService.isCellularInterface('pdp_ip0'), isTrue);
      expect(LanIpService.isCellularInterface('pdp_ip1'), isTrue);
      expect(LanIpService.isCellularInterface('rmnet0'), isTrue);
      expect(LanIpService.isCellularInterface('rmnet_data0'), isTrue);
      expect(LanIpService.isCellularInterface('ccmni0'), isTrue);
      expect(LanIpService.isCellularInterface('clat'), isTrue);
      expect(LanIpService.isCellularInterface('v4-rmnet_data0'), isTrue);
      expect(LanIpService.isCellularInterface('cellular0'), isTrue);
      expect(LanIpService.isCellularInterface('radio0'), isTrue);
      expect(LanIpService.isCellularInterface('wwan0'), isTrue);

      expect(LanIpService.isCellularInterface('en0'), isFalse);
      expect(LanIpService.isCellularInterface('wlan0'), isFalse);
      expect(LanIpService.isCellularInterface('eth0'), isFalse);
      expect(LanIpService.isCellularInterface('bridge100'), isFalse);
    });

    test('pickBestLanIp selects Wi-Fi IP over cellular IP (iOS reproduction)', () {
      // 现场还原：iOS pdp_ip0 蜂窝分配 10.71.115.162，en0 Wi-Fi 分配 172.20.10.5
      // 蜂窝接口排在前面
      final interfaces = [
        _FakeNetworkInterface(
          name: 'pdp_ip0',
          addresses: [_FakeInternetAddress('10.71.115.162')],
        ),
        _FakeNetworkInterface(
          name: 'en0',
          addresses: [_FakeInternetAddress('172.20.10.5')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('172.20.10.5'));
    });

    test('pickBestLanIp selects Wi-Fi IP over cellular IP (Android reproduction)', () {
      // 现场还原：Android 高通 rmnet_data0 分配 10.71.115.162，wlan0 分配 172.20.10.5
      final interfaces = [
        _FakeNetworkInterface(
          name: 'rmnet_data0',
          addresses: [_FakeInternetAddress('10.71.115.162')],
        ),
        _FakeNetworkInterface(
          name: 'wlan0',
          addresses: [_FakeInternetAddress('172.20.10.5')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('172.20.10.5'));
    });

    test('pickBestLanIp selects Wi-Fi IP over MediaTek Android cellular IP', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'ccmni0',
          addresses: [_FakeInternetAddress('10.88.99.100')],
        ),
        _FakeNetworkInterface(
          name: 'wlan0',
          addresses: [_FakeInternetAddress('192.168.31.50')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('192.168.31.50'));
    });

    test('pickBestLanIp selects iOS personal hotspot IP when on mobile hotspot', () {
      // 手机开启热点，仅有蜂窝和 bridge100 热点网关
      final interfaces = [
        _FakeNetworkInterface(
          name: 'pdp_ip0',
          addresses: [_FakeInternetAddress('10.71.115.162')],
        ),
        _FakeNetworkInterface(
          name: 'bridge100',
          addresses: [_FakeInternetAddress('172.20.10.1')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('172.20.10.1'));
    });

    test('pickBestLanIp selects Android softap hotspot IP when hotspot enabled', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'rmnet0',
          addresses: [_FakeInternetAddress('10.71.115.162')],
        ),
        _FakeNetworkInterface(
          name: 'ap0',
          addresses: [_FakeInternetAddress('192.168.43.1')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('192.168.43.1'));
    });

    test('getAvailableLanCandidates returns sorted candidates by priority', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'pdp_ip0',
          addresses: [_FakeInternetAddress('10.71.115.162')], // cellular, should be excluded
        ),
        _FakeNetworkInterface(
          name: 'eth0',
          addresses: [_FakeInternetAddress('192.168.2.10')], // ethernet, priority 80
        ),
        _FakeNetworkInterface(
          name: 'wlan0',
          addresses: [_FakeInternetAddress('192.168.1.50')], // wifi, priority 100
        ),
        _FakeNetworkInterface(
          name: 'bridge100',
          addresses: [_FakeInternetAddress('172.20.10.1')], // hotspot, priority 60
        ),
      ];

      final candidates = LanIpService.getAvailableLanCandidates(interfaces);
      expect(candidates.length, equals(3));
      expect(candidates[0].ip, equals('192.168.1.50'));
      expect(candidates[0].type, equals(LanInterfaceType.wifi));
      expect(candidates[1].ip, equals('192.168.2.10'));
      expect(candidates[1].type, equals(LanInterfaceType.ethernet));
      expect(candidates[2].ip, equals('172.20.10.1'));
      expect(candidates[2].type, equals(LanInterfaceType.hotspot));
    });

    test('pickBestLanIp prefers physical interface over virtual interface', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'utun3',
          addresses: [_FakeInternetAddress('10.8.0.2')],
        ),
        _FakeNetworkInterface(
          name: 'en0',
          addresses: [_FakeInternetAddress('192.168.126.6')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('192.168.126.6'));
    });

    test('pickBestLanIp filters out singbox tun ip 172.19.0.1/0.2 but keeps other 172.19.x.x', () {
      // sing-box TUN 精确地址应被过滤
      expect(LanIpService.isTunOrVirtualIp('172.19.0.1'), isTrue);
      expect(LanIpService.isTunOrVirtualIp('172.19.0.2'), isTrue);
      // 172.19.x.x 段内其他地址（真实路由器分配）不应被过滤
      expect(LanIpService.isTunOrVirtualIp('172.19.1.100'), isFalse);
      expect(LanIpService.isTunOrVirtualIp('172.19.5.50'), isFalse);

      // 完整的 pickBestLanIp 场景：brand TUN 被名称过滤，真实 Wi-Fi 被正确选中
      final interfaces = [
        _FakeNetworkInterface(
          name: 'Nano',
          addresses: [_FakeInternetAddress('172.19.0.1')],
        ),
        _FakeNetworkInterface(
          name: 'Wi-Fi',
          addresses: [_FakeInternetAddress('192.168.0.123')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces, 'Nano');
      expect(ip, equals('192.168.0.123'));
    });

    test('pickBestLanIp falls back to virtual private ip if no physical found', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'docker0',
          addresses: [_FakeInternetAddress('172.17.0.1')],
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('172.17.0.1'));
    });

    test('pickBestLanIp secondary pass skips virtual interfaces', () {
      // 次选阶段：有公网 IP 但来自虚拟接口，应跳过；物理接口的公网 IP 被选中
      final interfaces = [
        _FakeNetworkInterface(
          name: 'docker0',
          addresses: [_FakeInternetAddress('11.0.0.1')], // 非 RFC1918，来自虚拟接口
        ),
        _FakeNetworkInterface(
          name: 'eth0',
          addresses: [_FakeInternetAddress('11.0.0.2')], // 非 RFC1918，来自物理接口
        ),
      ];

      final ip = LanIpService.pickBestLanIp(interfaces);
      expect(ip, equals('11.0.0.2'));
    });

    test('Desktop Windows: filters WSL, VMware, Wintun and selects Wi-Fi or Ethernet', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'vEthernet (WSL)',
          addresses: [_FakeInternetAddress('172.28.0.1')], // WSL virtual IP
        ),
        _FakeNetworkInterface(
          name: 'VMware Network Adapter VMnet1',
          addresses: [_FakeInternetAddress('192.168.120.1')], // VMware virtual IP
        ),
        _FakeNetworkInterface(
          name: 'Phantom',
          addresses: [_FakeInternetAddress('172.19.0.1')], // App TUN IP
        ),
        _FakeNetworkInterface(
          name: '本地连接* 1',
          addresses: [_FakeInternetAddress('192.168.137.1')], // Windows Wi-Fi Direct virtual adapter
        ),
        _FakeNetworkInterface(
          name: '以太网',
          addresses: [_FakeInternetAddress('192.168.2.88')], // Wired Ethernet
        ),
        _FakeNetworkInterface(
          name: 'Wi-Fi',
          addresses: [_FakeInternetAddress('192.168.1.188')], // Wireless LAN
        ),
      ];

      final candidates = LanIpService.getAvailableLanCandidates(interfaces, 'Phantom');
      expect(candidates.length, equals(2));
      // Wi-Fi (priority 100) should be first
      expect(candidates[0].ip, equals('192.168.1.188'));
      expect(candidates[0].type, equals(LanInterfaceType.wifi));
      // 以太网 (priority 80) should be second
      expect(candidates[1].ip, equals('192.168.2.88'));
      expect(candidates[1].type, equals(LanInterfaceType.ethernet));

      final bestIp = LanIpService.pickBestLanIp(interfaces, 'Phantom');
      expect(bestIp, equals('192.168.1.188'));
    });

    test('Desktop macOS: filters utun, awdl, bridge0 and selects en0 or en1', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'utun3',
          addresses: [_FakeInternetAddress('172.19.0.1')], // TUN virtual IP
        ),
        _FakeNetworkInterface(
          name: 'awdl0',
          addresses: [_FakeInternetAddress('169.254.12.34')], // Apple peer-to-peer
        ),
        _FakeNetworkInterface(
          name: 'bridge0',
          addresses: [_FakeInternetAddress('192.168.100.1')], // Thunderbolt bridge (priority 30)
        ),
        _FakeNetworkInterface(
          name: 'en1',
          addresses: [_FakeInternetAddress('192.168.2.50')], // Thunderbolt Ethernet (priority 80)
        ),
        _FakeNetworkInterface(
          name: 'en0',
          addresses: [_FakeInternetAddress('192.168.1.50')], // MacBook Wi-Fi (priority 100)
        ),
      ];

      final candidates = LanIpService.getAvailableLanCandidates(interfaces);
      expect(candidates.length, equals(3));
      expect(candidates[0].ip, equals('192.168.1.50')); // en0 (Wi-Fi)
      expect(candidates[0].type, equals(LanInterfaceType.wifi));
      expect(candidates[1].ip, equals('192.168.2.50')); // en1 (Ethernet)
      expect(candidates[1].type, equals(LanInterfaceType.ethernet));
      expect(candidates[2].ip, equals('192.168.100.1')); // bridge0
      expect(candidates[2].type, equals(LanInterfaceType.other));

      final bestIp = LanIpService.pickBestLanIp(interfaces);
      expect(bestIp, equals('192.168.1.50'));
    });

    test('Desktop Linux: filters docker0, veth and selects wlan0 or eth0', () {
      final interfaces = [
        _FakeNetworkInterface(
          name: 'docker0',
          addresses: [_FakeInternetAddress('172.17.0.1')], // Docker bridge
        ),
        _FakeNetworkInterface(
          name: 'veth12345',
          addresses: [_FakeInternetAddress('172.17.0.2')], // Container veth
        ),
        _FakeNetworkInterface(
          name: 'eth0',
          addresses: [_FakeInternetAddress('192.168.10.15')], // Linux Ethernet
        ),
        _FakeNetworkInterface(
          name: 'wlan0',
          addresses: [_FakeInternetAddress('192.168.1.15')], // Linux Wi-Fi
        ),
      ];

      final candidates = LanIpService.getAvailableLanCandidates(interfaces);
      expect(candidates.length, equals(2));
      expect(candidates[0].ip, equals('192.168.1.15')); // Wi-Fi
      expect(candidates[1].ip, equals('192.168.10.15')); // Ethernet

      final bestIp = LanIpService.pickBestLanIp(interfaces);
      expect(bestIp, equals('192.168.1.15'));
    });

    test('pickBestLanIp falls back to 127.0.0.1 when empty', () {
      final ip = LanIpService.pickBestLanIp([]);
      expect(ip, equals('127.0.0.1'));
    });

    test('getLocalIpAddress handles exception gracefully', () async {
      final ip = await LanIpService.getLocalIpAddress(
        listInterfaces: () async => throw Exception('Socket error'),
      );
      expect(ip, equals('127.0.0.1'));
    });
  });
}
