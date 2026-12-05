import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:phantom/config/brand_config.dart';

/// 桌面端开机自启动管理接口。
abstract interface class AutoStartService {
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
  Future<void> syncIfEnabled();
}

/// 移动端或不支持开机自启动平台的空实现。
class NoopAutoStartService implements AutoStartService {
  const NoopAutoStartService();

  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<void> syncIfEnabled() async {}
}

AutoStartService createAutoStartService(
  String os, {
  required AppBrandConfig brand,
}) {
  return switch (os) {
    'macos' => MacosAutoStartService(brand: brand),
    'windows' => WindowsAutoStartService(brand: brand),
    'linux' => LinuxAutoStartService(brand: brand),
    _ => const NoopAutoStartService(),
  };
}

/// 文件型开机自启动（macOS LaunchAgent / Linux XDG desktop）共享的读写与同步逻辑。
abstract class _FileAutoStartService implements AutoStartService {
  bool get hasConfigRoot;
  String get configFilePath;
  String buildConfigContent();
  bool isConfigContentEnabled(String content);

  @override
  Future<bool> isEnabled() async {
    if (!hasConfigRoot) return false;
    final file = File(configFilePath);
    if (!await file.exists()) return false;
    try {
      return isConfigContentEnabled(await file.readAsString());
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    final file = File(configFilePath);
    if (enabled) {
      await file.parent.create(recursive: true);
      await file.writeAsString(buildConfigContent(), flush: true);
    } else if (await file.exists()) {
      await file.delete();
    }
  }

  @override
  Future<void> syncIfEnabled() async {
    if (!hasConfigRoot) return;
    final file = File(configFilePath);
    if (!await file.exists()) return;
    final String current;
    try {
      current = await file.readAsString();
    } catch (_) {
      return;
    }
    if (!isConfigContentEnabled(current)) return;
    final expected = buildConfigContent();
    if (current == expected) return;
    await file.writeAsString(expected, flush: true);
  }
}

/// macOS 开机自启动实现：通过 `~/Library/LaunchAgents/<label>.plist` 管理用户登录启动项。
class MacosAutoStartService extends _FileAutoStartService {
  final AppBrandConfig brand;
  final String? _homeDirOverride;
  final String? _executablePathOverride;

  MacosAutoStartService({
    required this.brand,
    String? homeDir,
    String? executablePath,
  }) : _homeDirOverride = homeDir,
       _executablePathOverride = executablePath;

  static String resolveLabel(AppBrandConfig brand) {
    return brand.appName.toLowerCase() == 'nano'
        ? 'com.nanocloud.autostart'
        : 'com.phantom.autostart';
  }

  String get label => resolveLabel(brand);

  String get _homeDir => _homeDirOverride ?? Platform.environment['HOME'] ?? '';

  String get _executablePath =>
      _executablePathOverride ?? Platform.resolvedExecutable;

  @override
  bool get hasConfigRoot => _homeDir.isNotEmpty;

  String get plistPath {
    final home = _homeDir;
    if (home.isEmpty) {
      throw StateError('HOME environment variable is not set');
    }
    return p.join(home, 'Library', 'LaunchAgents', '$label.plist');
  }

  @override
  String get configFilePath => plistPath;

  /// 若当前可执行文件位于 `.app/Contents/MacOS/` 内，返回 `.app` 包路径；否则返回 `null`。
  static String? resolveAppBundlePath(String executablePath) {
    final macosDir = p.dirname(executablePath);
    if (p.basename(macosDir) != 'MacOS') return null;
    final contentsDir = p.dirname(macosDir);
    if (p.basename(contentsDir) != 'Contents') return null;
    final appDir = p.dirname(contentsDir);
    return appDir.endsWith('.app') ? appDir : null;
  }

  List<String> get launchArguments {
    final exe = _executablePath;
    final bundlePath = resolveAppBundlePath(exe);
    if (bundlePath != null) {
      return ['/usr/bin/open', bundlePath];
    }
    return [exe];
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  String buildPlistContent() {
    final argsXml = launchArguments
        .map((arg) => '    <string>${_escapeXml(arg)}</string>')
        .join('\n');
    return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${_escapeXml(label)}</string>
  <key>ProgramArguments</key>
  <array>
$argsXml
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>ProcessType</key>
  <string>Interactive</string>
</dict>
</plist>
''';
  }

  @override
  String buildConfigContent() => buildPlistContent();

  @override
  bool isConfigContentEnabled(String content) {
    if (RegExp(r'<key>\s*Disabled\s*</key>\s*<true\s*/>').hasMatch(content)) {
      return false;
    }
    return RegExp(r'<key>\s*RunAtLoad\s*</key>\s*<true\s*/>').hasMatch(content);
  }
}

/// Windows 开机自启动实现：通过当前用户注册表 `HKCU\...\Run` 读写启动项。
class WindowsAutoStartService implements AutoStartService {
  static const String runSubKey =
      r'Software\Microsoft\Windows\CurrentVersion\Run';
  static const String startupApprovedSubKey =
      r'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';

  final AppBrandConfig brand;
  final String? _executablePathOverride;
  final String? Function(String valueName) _readRunValue;
  final void Function(String valueName, String data) _writeRunValue;
  final void Function(String valueName) _deleteRunValue;
  final bool Function(String valueName) _isStartupApprovedDisabled;
  final void Function(String valueName) _clearStartupApproved;

  WindowsAutoStartService({
    required this.brand,
    String? executablePath,
    String? Function(String valueName)? readRunValue,
    void Function(String valueName, String data)? writeRunValue,
    void Function(String valueName)? deleteRunValue,
    bool Function(String valueName)? isStartupApprovedDisabled,
    void Function(String valueName)? clearStartupApproved,
  }) : _executablePathOverride = executablePath,
       _readRunValue = readRunValue ?? _WindowsRegistryBridge.readRunValue,
       _writeRunValue = writeRunValue ?? _WindowsRegistryBridge.writeRunValue,
       _deleteRunValue =
           deleteRunValue ?? _WindowsRegistryBridge.deleteRunValue,
       _isStartupApprovedDisabled =
           isStartupApprovedDisabled ??
           _WindowsRegistryBridge.isStartupApprovedDisabled,
       _clearStartupApproved =
           clearStartupApproved ?? _WindowsRegistryBridge.clearStartupApproved;

  String get valueName => brand.appName;

  String get launchCommand =>
      '"${_executablePathOverride ?? Platform.resolvedExecutable}"';

  @override
  Future<bool> isEnabled() async {
    try {
      final value = _readRunValue(valueName);
      if (value == null || value.trim().isEmpty) return false;
      return !_isStartupApprovedDisabled(valueName);
    } catch (e) {
      debugPrint('WindowsAutoStartService: isEnabled failed: $e');
      return false;
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      _writeRunValue(valueName, launchCommand);
    } else {
      _deleteRunValue(valueName);
    }
    try {
      _clearStartupApproved(valueName);
    } catch (e) {
      debugPrint('WindowsAutoStartService: clearStartupApproved ignored: $e');
    }
  }

  @override
  Future<void> syncIfEnabled() async {
    try {
      final current = _readRunValue(valueName);
      if (current == null || current.trim().isEmpty) return;
      if (_isStartupApprovedDisabled(valueName)) return;
      if (current != launchCommand) {
        _writeRunValue(valueName, launchCommand);
      }
    } catch (e) {
      debugPrint('WindowsAutoStartService: syncIfEnabled failed: $e');
    }
  }
}

/// Linux 开机自启动实现：通过 XDG Autostart `.desktop` 文件管理登录自启。
class LinuxAutoStartService extends _FileAutoStartService {
  final AppBrandConfig brand;
  final String? _configDirOverride;
  final String? _executablePathOverride;

  LinuxAutoStartService({
    required this.brand,
    String? configDir,
    String? executablePath,
  }) : _configDirOverride = configDir,
       _executablePathOverride = executablePath;

  String get _configDir {
    if (_configDirOverride != null) return _configDirOverride;
    final xdg = Platform.environment['XDG_CONFIG_HOME'];
    if (xdg != null && xdg.isNotEmpty) return xdg;
    final home = Platform.environment['HOME'] ?? '';
    return home.isEmpty ? '' : p.join(home, '.config');
  }

  @override
  bool get hasConfigRoot => _configDir.isNotEmpty;

  @override
  String get configFilePath {
    final configDir = _configDir;
    if (configDir.isEmpty) {
      throw StateError('XDG_CONFIG_HOME and HOME are not set');
    }
    return p.join(
      configDir,
      'autostart',
      '${brand.appName.toLowerCase()}.desktop',
    );
  }

  @override
  String buildConfigContent() {
    final exe = _executablePathOverride ?? Platform.resolvedExecutable;
    final escapedExe = exe.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
    return '''[Desktop Entry]
Type=Application
Name=${brand.appName}
Exec="$escapedExe"
Terminal=false
X-GNOME-Autostart-enabled=true
''';
  }

  @override
  bool isConfigContentEnabled(String content) {
    if (RegExp(r'^Hidden\s*=\s*true\b', multiLine: true).hasMatch(content)) {
      return false;
    }
    return !RegExp(
      r'^X-GNOME-Autostart-enabled\s*=\s*false\b',
      multiLine: true,
    ).hasMatch(content);
  }
}

final int _hkeyCurrentUser = 0x80000001.toSigned(32);
const int _keyQueryValue = 0x0001;
const int _keySetValue = 0x0002;
const int _regOptionNonVolatile = 0;
const int _regSz = 1;
const int _errorSuccess = 0;
const int _errorFileNotFound = 2;

typedef _RegOpenKeyExWNative =
    Int32 Function(
      IntPtr hKey,
      Pointer<Utf16> lpSubKey,
      Uint32 ulOptions,
      Uint32 samDesired,
      Pointer<IntPtr> phkResult,
    );
typedef _RegOpenKeyExWDart =
    int Function(
      int hKey,
      Pointer<Utf16> lpSubKey,
      int ulOptions,
      int samDesired,
      Pointer<IntPtr> phkResult,
    );

typedef _RegCreateKeyExWNative =
    Int32 Function(
      IntPtr hKey,
      Pointer<Utf16> lpSubKey,
      Uint32 reserved,
      Pointer<Utf16> lpClass,
      Uint32 dwOptions,
      Uint32 samDesired,
      Pointer<Void> lpSecurityAttributes,
      Pointer<IntPtr> phkResult,
      Pointer<Uint32> lpdwDisposition,
    );
typedef _RegCreateKeyExWDart =
    int Function(
      int hKey,
      Pointer<Utf16> lpSubKey,
      int reserved,
      Pointer<Utf16> lpClass,
      int dwOptions,
      int samDesired,
      Pointer<Void> lpSecurityAttributes,
      Pointer<IntPtr> phkResult,
      Pointer<Uint32> lpdwDisposition,
    );

typedef _RegQueryValueExWNative =
    Int32 Function(
      IntPtr hKey,
      Pointer<Utf16> lpValueName,
      Pointer<Uint32> lpReserved,
      Pointer<Uint32> lpType,
      Pointer<Uint8> lpData,
      Pointer<Uint32> lpcbData,
    );
typedef _RegQueryValueExWDart =
    int Function(
      int hKey,
      Pointer<Utf16> lpValueName,
      Pointer<Uint32> lpReserved,
      Pointer<Uint32> lpType,
      Pointer<Uint8> lpData,
      Pointer<Uint32> lpcbData,
    );

typedef _RegSetValueExWNative =
    Int32 Function(
      IntPtr hKey,
      Pointer<Utf16> lpValueName,
      Uint32 reserved,
      Uint32 dwType,
      Pointer<Uint8> lpData,
      Uint32 cbData,
    );
typedef _RegSetValueExWDart =
    int Function(
      int hKey,
      Pointer<Utf16> lpValueName,
      int reserved,
      int dwType,
      Pointer<Uint8> lpData,
      int cbData,
    );

typedef _RegDeleteValueWNative =
    Int32 Function(IntPtr hKey, Pointer<Utf16> lpValueName);
typedef _RegDeleteValueWDart =
    int Function(int hKey, Pointer<Utf16> lpValueName);

typedef _RegCloseKeyNative = Int32 Function(IntPtr hKey);
typedef _RegCloseKeyDart = int Function(int hKey);

class _WindowsRegistryBridge {
  static DynamicLibrary? _advapi32;
  static _RegOpenKeyExWDart? _regOpenKeyExW;
  static _RegCreateKeyExWDart? _regCreateKeyExW;
  static _RegQueryValueExWDart? _regQueryValueExW;
  static _RegSetValueExWDart? _regSetValueExW;
  static _RegDeleteValueWDart? _regDeleteValueW;
  static _RegCloseKeyDart? _regCloseKey;

  static void _ensureLoaded() {
    if (!Platform.isWindows) {
      throw UnsupportedError('Windows Registry is only available on Windows');
    }
    _advapi32 ??= DynamicLibrary.open('advapi32.dll');
    _regOpenKeyExW ??= _advapi32!
        .lookupFunction<_RegOpenKeyExWNative, _RegOpenKeyExWDart>(
          'RegOpenKeyExW',
        );
    _regCreateKeyExW ??= _advapi32!
        .lookupFunction<_RegCreateKeyExWNative, _RegCreateKeyExWDart>(
          'RegCreateKeyExW',
        );
    _regQueryValueExW ??= _advapi32!
        .lookupFunction<_RegQueryValueExWNative, _RegQueryValueExWDart>(
          'RegQueryValueExW',
        );
    _regSetValueExW ??= _advapi32!
        .lookupFunction<_RegSetValueExWNative, _RegSetValueExWDart>(
          'RegSetValueExW',
        );
    _regDeleteValueW ??= _advapi32!
        .lookupFunction<_RegDeleteValueWNative, _RegDeleteValueWDart>(
          'RegDeleteValueW',
        );
    _regCloseKey ??= _advapi32!
        .lookupFunction<_RegCloseKeyNative, _RegCloseKeyDart>('RegCloseKey');
  }

  static String? readRunValue(String valueName) {
    final result = _queryValue(WindowsAutoStartService.runSubKey, valueName);
    if (result == null || result.type != _regSz || result.bytes.isEmpty) {
      return null;
    }
    final byteData = ByteData.sublistView(result.bytes);
    final codeUnits = <int>[];
    for (var i = 0; i + 1 < result.bytes.length; i += 2) {
      final unit = byteData.getUint16(i, Endian.little);
      if (unit == 0) break;
      codeUnits.add(unit);
    }
    return String.fromCharCodes(codeUnits);
  }

  static bool isStartupApprovedDisabled(String valueName) {
    final result = _queryValue(
      WindowsAutoStartService.startupApprovedSubKey,
      valueName,
    );
    if (result == null || result.bytes.isEmpty) return false;
    final statusByte = result.bytes[0];
    // Windows Task Manager stores 0x03/0x01 when a startup entry is disabled.
    return statusByte == 0x03 || statusByte == 0x01;
  }

  static ({int type, Uint8List bytes})? _queryValue(
    String subKey,
    String valueName,
  ) {
    _ensureLoaded();
    final subKeyPtr = subKey.toNativeUtf16();
    final valueNamePtr = valueName.toNativeUtf16();
    final hKeyPtr = calloc<IntPtr>();
    final typePtr = calloc<Uint32>();
    final sizePtr = calloc<Uint32>();
    try {
      final openRes = _regOpenKeyExW!(
        _hkeyCurrentUser,
        subKeyPtr,
        0,
        _keyQueryValue,
        hKeyPtr,
      );
      if (openRes == _errorFileNotFound) return null;
      if (openRes != _errorSuccess) {
        throw StateError('RegOpenKeyExW($subKey) failed: $openRes');
      }

      final hKey = hKeyPtr.value;
      try {
        final querySizeRes = _regQueryValueExW!(
          hKey,
          valueNamePtr,
          nullptr,
          typePtr,
          nullptr,
          sizePtr,
        );
        if (querySizeRes == _errorFileNotFound) return null;
        if (querySizeRes != _errorSuccess) {
          throw StateError(
            'RegQueryValueExW($subKey) size failed: $querySizeRes',
          );
        }
        if (sizePtr.value == 0) {
          return (type: typePtr.value, bytes: Uint8List(0));
        }

        final buf = calloc<Uint8>(sizePtr.value);
        try {
          final queryDataRes = _regQueryValueExW!(
            hKey,
            valueNamePtr,
            nullptr,
            typePtr,
            buf,
            sizePtr,
          );
          if (queryDataRes != _errorSuccess) {
            throw StateError(
              'RegQueryValueExW($subKey) data failed: $queryDataRes',
            );
          }
          return (
            type: typePtr.value,
            bytes: Uint8List.fromList(buf.asTypedList(sizePtr.value)),
          );
        } finally {
          calloc.free(buf);
        }
      } finally {
        _regCloseKey!(hKey);
      }
    } finally {
      calloc.free(sizePtr);
      calloc.free(typePtr);
      calloc.free(hKeyPtr);
      calloc.free(valueNamePtr);
      calloc.free(subKeyPtr);
    }
  }

  static void writeRunValue(String valueName, String data) {
    _ensureLoaded();
    final subKeyPtr = WindowsAutoStartService.runSubKey.toNativeUtf16();
    final valueNamePtr = valueName.toNativeUtf16();
    final dataPtr = data.toNativeUtf16();
    final hKeyPtr = calloc<IntPtr>();
    try {
      final createRes = _regCreateKeyExW!(
        _hkeyCurrentUser,
        subKeyPtr,
        0,
        nullptr,
        _regOptionNonVolatile,
        _keySetValue,
        nullptr,
        hKeyPtr,
        nullptr,
      );
      if (createRes != _errorSuccess) {
        throw StateError('RegCreateKeyExW failed: $createRes');
      }

      final hKey = hKeyPtr.value;
      try {
        final cbData = (data.length + 1) * sizeOf<Uint16>();
        final setRes = _regSetValueExW!(
          hKey,
          valueNamePtr,
          0,
          _regSz,
          dataPtr.cast(),
          cbData,
        );
        if (setRes != _errorSuccess) {
          throw StateError('RegSetValueExW failed: $setRes');
        }
      } finally {
        _regCloseKey!(hKey);
      }
    } finally {
      calloc.free(hKeyPtr);
      calloc.free(dataPtr);
      calloc.free(valueNamePtr);
      calloc.free(subKeyPtr);
    }
  }

  static void deleteRunValue(String valueName) {
    _deleteValue(WindowsAutoStartService.runSubKey, valueName);
  }

  static void clearStartupApproved(String valueName) {
    _deleteValue(WindowsAutoStartService.startupApprovedSubKey, valueName);
  }

  static void _deleteValue(String subKey, String valueName) {
    _ensureLoaded();
    final subKeyPtr = subKey.toNativeUtf16();
    final valueNamePtr = valueName.toNativeUtf16();
    final hKeyPtr = calloc<IntPtr>();
    try {
      final openRes = _regOpenKeyExW!(
        _hkeyCurrentUser,
        subKeyPtr,
        0,
        _keySetValue,
        hKeyPtr,
      );
      if (openRes == _errorFileNotFound) return;
      if (openRes != _errorSuccess) {
        throw StateError('RegOpenKeyExW($subKey) failed: $openRes');
      }

      final hKey = hKeyPtr.value;
      try {
        final deleteRes = _regDeleteValueW!(hKey, valueNamePtr);
        if (deleteRes != _errorSuccess && deleteRes != _errorFileNotFound) {
          throw StateError('RegDeleteValueW($subKey) failed: $deleteRes');
        }
      } finally {
        _regCloseKey!(hKey);
      }
    } finally {
      calloc.free(hKeyPtr);
      calloc.free(valueNamePtr);
      calloc.free(subKeyPtr);
    }
  }
}
