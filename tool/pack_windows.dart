import 'dart:io';

/// Windows 跨品牌自动化打包辅助工具
/// 用法：
///   dart run tool/pack_windows.dart --brand=nano
///   dart run tool/pack_windows.dart --brand=phantom
void main(List<String> args) async {
  String brand = 'phantom';
  for (final arg in args) {
    if (arg.startsWith('--brand=')) {
      brand = arg.split('=').last.toLowerCase();
    }
  }

  final isNano = brand == 'nano';
  final appName = isNano ? 'Nano' : 'Phantom';
  final appId = isNano
      ? '{{EDF76BA5-A524-4A78-81DA-98138E2E59DD}}'
      : '{{69C04C06-8471-4A54-AA9E-A270CBF0A6B6}}';
  final entrypoint = isNano ? 'lib/main_nano.dart' : 'lib/main.dart';
  final binaryName = isNano ? 'nano' : 'phantom';
  final exeName = '$binaryName.exe';
  final outputBase = '${binaryName}_win_amd64_setup';
  final iconFile = isNano
      ? r'assets\images\nano\app-installer.ico'
      : r'assets\images\phantom\app-installer.ico';
  final trayIconFile = isNano
      ? r'assets\images\nano\app-logo.ico'
      : r'assets\images\phantom\app-logo.ico';

  stdout.writeln('========================================');
  stdout.writeln('Building Windows Release Package: $appName');
  stdout.writeln('Target Entrypoint: $entrypoint');
  stdout.writeln('Binary Name: $binaryName ($exeName)');
  stdout.writeln('========================================');

  // 1. 同步 Windows brand.cmake 确保输出正确的可执行文件名 (nano.exe 或 phantom.exe)
  final brandCmake = File('windows/brand.cmake');
  await brandCmake.writeAsString('set(BINARY_NAME "$binaryName")\n');

  // 2. 运行 Flutter build windows
  final buildArgs = [
    'build',
    'windows',
    '--release',
    '-t',
    entrypoint,
  ];
  stdout.writeln('\n[1/2] Executing: flutter ${buildArgs.join(' ')}');
  final flutterResult = await Process.run(
    'flutter',
    buildArgs,
    runInShell: true,
    environment: {...Platform.environment, 'BRAND': binaryName},
  );
  if (flutterResult.exitCode != 0) {
    stderr.writeln('Flutter build failed:');
    stderr.writeln(flutterResult.stderr);
    exit(flutterResult.exitCode);
  }
  stdout.writeln('Flutter build successful.');

  // 2. 调用 Inno Setup 编译器 ISCC.exe
  final isccArgs = [
    '/DAppName=$appName',
    '/DAppId=$appId',
    '/DExeName=$exeName',
    '/DOutputBase=$outputBase',
    '/DIconFile=$iconFile',
    '/DTrayIconFile=$trayIconFile',
    'make_exe.iss',
  ];
  stdout.writeln('\n[2/2] Inno Setup Command:');
  stdout.writeln('ISCC.exe ${isccArgs.join(' ')}');

  // 若环境中存在 ISCC 命令则自动执行，否则提示用户在 Windows 主机执行
  try {
    final isccProcess = await Process.run('ISCC.exe', isccArgs, runInShell: true);
    if (isccProcess.exitCode == 0) {
      stdout.writeln('\nInstaller created successfully in build\\$outputBase.exe');
    } else {
      stdout.writeln('ISCC output: ${isccProcess.stderr}');
    }
  } catch (_) {
    stdout.writeln('\n(Note: ISCC.exe not found in PATH. Please run the above command on a Windows build host with Inno Setup installed.)');
  }
}
