import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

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
