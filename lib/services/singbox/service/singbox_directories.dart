import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

typedef Directories = ({
  Directory baseDir,
  Directory workingDir,
  Directory tempDir,
});

class AppDirectories {
  static final AppDirectories _instance = AppDirectories._internal();
  factory AppDirectories() => _instance;

  AppDirectories._internal();

  final _methodChannel = const MethodChannel("com.phantom.app/platform");
  Directories? _directories;

  Future<Directories> getDirectories() async {
    if (_directories != null) return _directories!;

    final dirs = await _getPlatformSpecificDirectories();
    await _ensureDirectoriesExist(dirs);

    _directories = dirs;
    _logDirectories(dirs);
    return dirs;
  }

  Future<Directories> _getPlatformSpecificDirectories() async {
    if (Platform.isIOS) {
      return await _getIOSDirectories();
    } else {
      return await _getOtherPlatformDirectories();
    }
  }

  Future<Directories> _getIOSDirectories() async {
    final paths = await _methodChannel.invokeMethod<Map>("get_paths");
    return (
      baseDir: Directory(paths?["base"]! as String),
      workingDir: Directory(paths?["working"]! as String),
      tempDir: Directory(paths?["temp"]! as String),
    );
  }

  Future<Directories> _getOtherPlatformDirectories() async {
    final baseDir = await getApplicationSupportDirectory();
    final workingDir =
        Platform.isAndroid ? await getExternalStorageDirectory() : baseDir;
    final tempDir = await getTemporaryDirectory();
    return (
      baseDir: baseDir,
      workingDir: workingDir!,
      tempDir: tempDir,
    );
  }

  Future<void> _ensureDirectoriesExist(Directories dirs) async {
    if (!dirs.baseDir.existsSync()) {
      await dirs.baseDir.create(recursive: true);
    }
    if (!dirs.workingDir.existsSync()) {
      await dirs.workingDir.create(recursive: true);
    }
  }

  void _logDirectories(Directories dirs) {
    debugPrintThrottled('Directories:');
    debugPrint('  Base: ${dirs.baseDir.path}');
    debugPrint('  Working: ${dirs.workingDir.path}');
    debugPrint('  Temp: ${dirs.tempDir.path}');
  }
}
