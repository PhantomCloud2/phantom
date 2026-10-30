import 'dart:io';

/// 跨平台品牌原生图标与资产一键切换工具
/// 支持全平台资产同步：macOS / Windows / Android / iOS
/// 用法：
///   dart run tool/switch_brand.dart nano
///   dart run tool/switch_brand.dart phantom
void main(List<String> args) async {
  String? targetBrand;
  for (final arg in args) {
    if (arg.startsWith('--brand=')) {
      targetBrand = arg.split('=').last.toLowerCase();
    } else if (arg == 'nano' || arg == 'phantom') {
      targetBrand = arg.toLowerCase();
    }
  }

  if (targetBrand != 'nano' && targetBrand != 'phantom') {
    stdout.writeln('''
================================================================
跨平台品牌原生资产切换工具
用法:
  dart run tool/switch_brand.dart nano     # 切换为 Nano 原生配置与图标 (macOS / Windows / Android / iOS)
  dart run tool/switch_brand.dart phantom  # 切换为 Phantom 原生配置与图标 (macOS / Windows / Android / iOS)
================================================================
''');
    exit(1);
  }

  final isNano = targetBrand == 'nano';
  final brandTitle = isNano ? 'Nano' : 'Phantom';
  stdout.writeln('正在切换原生平台配置与资产至: $brandTitle ...');

  // 1. 同步 macOS AppIcon 图标集与应用信息 (包名与应用名)
  final macosSrc = Directory('macos/brands/$targetBrand/AppIcon.appiconset');
  final macosDst = Directory('macos/Runner/Assets.xcassets/AppIcon.appiconset');
  if (await macosSrc.exists()) {
    await _copyDirectory(macosSrc, macosDst);
    stdout.writeln('  [macOS] 已同步 AppIcon.appiconset -> ${macosDst.path}');
  }
  final macosAppInfoSrc = File('macos/brands/$targetBrand/AppInfo.xcconfig');
  final macosAppInfoDst = File('macos/Runner/Configs/AppInfo.xcconfig');
  if (await macosAppInfoSrc.exists() && await macosAppInfoDst.parent.exists()) {
    final copied = await macosAppInfoSrc.copy(macosAppInfoDst.path);
    try {
      await copied.setLastModified(DateTime.now());
    } catch (_) {}
    stdout.writeln('  [macOS] 已同步 AppInfo.xcconfig -> ${macosAppInfoDst.path}');
  }

  // 同步更新 macOS ephemeral/.app_filename 防止 flutter run 读取到旧品牌包名
  final ephemeralAppFilename = File('macos/Flutter/ephemeral/.app_filename');
  if (await ephemeralAppFilename.parent.exists()) {
    await ephemeralAppFilename.writeAsString('$brandTitle.app\n');
  }

  // 清理 build 目录下旧品牌的 .app 产物，避免 flutter run/Xcode/CI 混淆启动旧 App
  final oppositeBrandTitle = isNano ? 'Phantom' : 'Nano';
  for (final mode in ['Debug', 'Release', 'Profile']) {
    for (final name in [oppositeBrandTitle, oppositeBrandTitle.toLowerCase()]) {
      final appDir = Directory('build/macos/Build/Products/$mode/$name.app');
      if (await appDir.exists()) {
        await appDir.delete(recursive: true);
      }
    }
  }

  // 2. 同步 Windows 可执行程序 exe 图标、CMake 程序名与 Runner.rc 元数据
  final winIcoSrc = File('assets/images/$targetBrand/app-logo.ico');
  final winIcoDst = File('windows/runner/resources/app_icon.ico');
  if (await winIcoSrc.exists() && await winIcoDst.parent.exists()) {
    final copied = await winIcoSrc.copy(winIcoDst.path);
    try {
      await copied.setLastModified(DateTime.now());
    } catch (_) {}
    stdout.writeln('  [Windows] 已同步 app_icon.ico -> ${winIcoDst.path}');
  }
  final winBrandCmake = File('windows/brand.cmake');
  if (await winBrandCmake.parent.exists()) {
    await winBrandCmake.writeAsString('set(BINARY_NAME "$targetBrand")\n');
    stdout.writeln('  [Windows] 已设置可执行程序名为: $targetBrand.exe');
  }
  final winRcSrc = File('windows/brands/$targetBrand/Runner.rc');
  final winRcDst = File('windows/runner/Runner.rc');
  if (await winRcSrc.exists() && await winRcDst.parent.exists()) {
    final copied = await winRcSrc.copy(winRcDst.path);
    try {
      await copied.setLastModified(DateTime.now());
    } catch (_) {}
    stdout.writeln('  [Windows] 已同步 Runner.rc -> ${winRcDst.path}');
  }

  // 3. 同步 Android 启动器图标与系统通知栏图标
  final androidSrc = Directory('android/brands/$targetBrand/res');
  final androidDst = Directory('android/app/src/main/res');
  if (await androidSrc.exists() && await androidDst.exists()) {
    await _copyDirectory(androidSrc, androidDst);
    stdout.writeln('  [Android] 已同步 mipmap/drawable 图标 -> ${androidDst.path}');
  }

  // 4. 同步 iOS 基础配置 (Bundle ID / 显示名) 与 AppIcon
  final iosConfigSrc = File('ios/brands/$targetBrand/Base.xcconfig');
  final iosConfigDst = File('ios/Base.xcconfig');
  if (await iosConfigSrc.exists() && await iosConfigDst.parent.exists()) {
    final copied = await iosConfigSrc.copy(iosConfigDst.path);
    try {
      await copied.setLastModified(DateTime.now());
    } catch (_) {}
    stdout.writeln('  [iOS] 已同步 Base.xcconfig -> ${iosConfigDst.path}');
  }
  final iosIconSrc = Directory('ios/brands/$targetBrand/AppIcon.appiconset');
  final iosIconDst = Directory('ios/Runner/Assets.xcassets/AppIcon.appiconset');
  if (await iosIconSrc.exists()) {
    await _copyDirectory(iosIconSrc, iosIconDst);
    stdout.writeln('  [iOS] 已同步 AppIcon.appiconset -> ${iosIconDst.path}');
  }

  stdout.writeln('''
================================================================
[成功] 原生平台配置与资产已成功切换为: $brandTitle!
下一步建议运行:
  flutter run -t lib/main${isNano ? '_nano' : ''}.dart
================================================================
''');
}

Future<void> _copyDirectory(Directory source, Directory destination) async {
  if (!await destination.exists()) {
    await destination.create(recursive: true);
  }
  await for (final entity in source.list(recursive: false)) {
    final destPath = '${destination.path}/${entity.uri.pathSegments.where((s) => s.isNotEmpty).last}';
    if (entity is Directory) {
      await _copyDirectory(entity, Directory(destPath));
    } else if (entity is File) {
      final copied = await entity.copy(destPath);
      try {
        await copied.setLastModified(DateTime.now());
      } catch (_) {}
    }
  }
}
