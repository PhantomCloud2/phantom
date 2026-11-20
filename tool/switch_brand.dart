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

  // 1. 同步 macOS 应用信息与图标选择 (AppInfo.xcconfig 动态指向 AppIcon-$targetBrand)
  final macosAppInfoSrc = File('macos/brands/$targetBrand/AppInfo.xcconfig');
  final macosAppInfoDst = File('macos/Runner/Configs/AppInfo.xcconfig');
  if (await macosAppInfoSrc.exists() && await macosAppInfoDst.parent.exists()) {
    final copied = await macosAppInfoSrc.copy(macosAppInfoDst.path);
    try {
      await copied.setLastModified(DateTime.now());
    } catch (_) {}
    stdout.writeln('  [macOS] 已同步 AppInfo.xcconfig (动态指向 AppIcon-$targetBrand) -> ${macosAppInfoDst.path}');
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

  // 2. 设置 Windows 目标程序名与品牌宏 (Runner.rc 自动动态绑定独立图标 app_icon_$targetBrand.ico 与产品元数据)
  final winBrandCmake = File('windows/brand.cmake');
  if (await winBrandCmake.parent.exists()) {
    await winBrandCmake.writeAsString('set(BINARY_NAME "$targetBrand")\n');
    stdout.writeln('  [Windows] 已设置程序名: $targetBrand.exe (Runner.rc 自动映射 app_icon_$targetBrand.ico，零文件覆盖)');
  }

  // 3. Android 原生完全采用官方同级 Flavor 机制 (src/nano 与 src/phantom)
  // 编译时由 Gradle 自动基于 --flavor 合并，无需暴力覆写 src/main/res
  stdout.writeln('  [Android] 原生 Flavor (src/$targetBrand) 天然生效，无需覆写 main/res');

  // 4. 同步 iOS 基础配置 (Bundle ID / 显示名 / 动态指向 AppIcon-$targetBrand)
  final iosConfigSrc = File('ios/brands/$targetBrand/Base.xcconfig');
  final iosConfigDst = File('ios/Base.xcconfig');
  if (await iosConfigSrc.exists() && await iosConfigDst.parent.exists()) {
    final copied = await iosConfigSrc.copy(iosConfigDst.path);
    try {
      await copied.setLastModified(DateTime.now());
    } catch (_) {}
    stdout.writeln('  [iOS] 已同步 Base.xcconfig (动态指向 AppIcon-$targetBrand) -> ${iosConfigDst.path}');
  }

  stdout.writeln('''
================================================================
[成功] 原生平台配置与资产已成功切换为: $brandTitle!
下一步建议运行:
  flutter run -t lib/main${isNano ? '_nano' : ''}.dart
================================================================
''');
}

