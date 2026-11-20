import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppDeviceInfo {
  final String version;
  final String os;
  final String osVersion;
  final String? architecture;
  const AppDeviceInfo({
    required this.version,
    required this.os,
    this.osVersion = '',
    this.architecture,
  });
}

Future<AppDeviceInfo> loadDeviceInfo() async {
  final package = await PackageInfo.fromPlatform();
  final device = await DeviceInfoPlugin().deviceInfo;
  final abis = device.data['supportedAbis'] as List?;
  return AppDeviceInfo(
    version: package.version,
    os: Platform.operatingSystem,
    osVersion: Platform.operatingSystemVersion,
    architecture: Platform.isAndroid && abis != null && abis.isNotEmpty
        ? abis.first.toString()
        : device.data['arch']?.toString(),
  );
}

const _kDeviceMachineIdKey = 'app_device_machine_id';
String? _cachedMachineId;

/// 获取或生成持久化机器识别码（重启电脑或 App 保持不变，进程内内存缓存）
Future<String> getOrGenerateMachineId() async {
  if (_cachedMachineId != null && _cachedMachineId!.isNotEmpty) {
    return _cachedMachineId!;
  }
  final prefs = await SharedPreferences.getInstance();
  final cached = prefs.getString(_kDeviceMachineIdKey);
  if (cached != null && cached.isNotEmpty) {
    _cachedMachineId = cached;
    return cached;
  }

  String? hardwareId;
  try {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      hardwareId = androidInfo.id;
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      hardwareId = iosInfo.identifierForVendor;
    } else if (Platform.isMacOS) {
      final macInfo = await deviceInfo.macOsInfo;
      hardwareId = macInfo.systemGUID;
    } else if (Platform.isWindows) {
      final winInfo = await deviceInfo.windowsInfo;
      hardwareId = winInfo.deviceId;
    } else if (Platform.isLinux) {
      final linuxInfo = await deviceInfo.linuxInfo;
      hardwareId = linuxInfo.machineId;
    }
  } catch (_) {}

  String machineId = hardwareId?.trim() ?? '';
  if (machineId.isEmpty || !RegExp(r'^[a-zA-Z0-9_\-\:]{8,64}$').hasMatch(machineId)) {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    machineId = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  await prefs.setString(_kDeviceMachineIdKey, machineId);
  _cachedMachineId = machineId;
  return machineId;
}
