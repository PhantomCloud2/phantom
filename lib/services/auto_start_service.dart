import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:phantom/config/brand_config.dart';

String _escapeXmlText(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}

String _escapeXml(String input) {
  return _escapeXmlText(input)
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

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

typedef WindowsProcessRunner =
    Future<ProcessResult> Function(String executable, List<String> arguments);

/// Windows 开机自启动实现：通过任务计划程序（`schtasks`）注册登录触发且以最高权限运行的任务，
/// 避免 `requireAdministrator` 清单导致 `HKCU\...\Run` 在 UAC 环境下被系统静默跳过。
class WindowsAutoStartService implements AutoStartService {
  static const String legacyRunSubKey =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const String legacyStartupApprovedSubKey =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';

  final AppBrandConfig brand;
  final String? _executablePathOverride;
  final String? _userIdOverride;
  final WindowsProcessRunner _runProcess;
  String? _recentQueriedXml;
  DateTime? _recentQueriedAt;
  bool _legacyRegistryCleaned = false;

  WindowsAutoStartService({
    required this.brand,
    String? executablePath,
    String? userId,
    WindowsProcessRunner? runProcess,
  }) : _executablePathOverride = executablePath,
       _userIdOverride = userId,
       _runProcess = runProcess ?? _defaultRunProcess;

  String get taskName => '${brand.appName}AutoStart';

  String get _executablePath =>
      _executablePathOverride ?? Platform.resolvedExecutable;

  String get launchCommand => '"$_executablePath"';

  String get workingDirectory => p.windows.dirname(_executablePath);

  String _systemExecutable(String name) {
    final systemRoot = Platform.environment['SystemRoot'];
    if (systemRoot != null && systemRoot.isNotEmpty) {
      return p.windows.join(systemRoot, 'System32', name);
    }
    return name;
  }

  Future<String> _resolveCurrentUserId() async {
    if (_userIdOverride != null && _userIdOverride.isNotEmpty) {
      return _userIdOverride;
    }
    final user = Platform.environment['USERNAME'] ?? '';
    final domain = Platform.environment['USERDOMAIN'] ?? '';
    if (domain.isNotEmpty && user.isNotEmpty) {
      return '$domain\\$user';
    }
    if (user.isNotEmpty) return user;

    final whoamiRes = await _runProcess(
      _systemExecutable('whoami.exe'),
      const [],
    );
    if (whoamiRes.exitCode == 0) {
      final out = whoamiRes.stdout.toString().trim();
      if (out.isNotEmpty) return out;
    }
    throw StateError('Unable to resolve current Windows user');
  }

  String buildTaskXml({required String userId}) {
    final escapedUser = _escapeXmlText(userId);
    final escapedCommand = _escapeXmlText(launchCommand);
    final escapedWorkDir = _escapeXmlText(workingDirectory);
    final escapedDesc = _escapeXmlText('${brand.appName} Auto Start');
    return '''<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Description>$escapedDesc</Description>
  </RegistrationInfo>
  <Triggers>
    <LogonTrigger>
      <Enabled>true</Enabled>
      <UserId>$escapedUser</UserId>
    </LogonTrigger>
  </Triggers>
  <Principals>
    <Principal id="Author">
      <UserId>$escapedUser</UserId>
      <LogonType>InteractiveToken</LogonType>
      <RunLevel>HighestAvailable</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <AllowHardTerminate>false</AllowHardTerminate>
    <StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfNetworkAvailable>false</RunOnlyIfNetworkAvailable>
    <IdleSettings>
      <StopOnIdleEnd>false</StopOnIdleEnd>
      <RestartOnIdle>false</RestartOnIdle>
    </IdleSettings>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <Enabled>true</Enabled>
    <Hidden>false</Hidden>
    <RunOnlyIfIdle>false</RunOnlyIfIdle>
    <WakeToRun>false</WakeToRun>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Priority>7</Priority>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>$escapedCommand</Command>
      <WorkingDirectory>$escapedWorkDir</WorkingDirectory>
    </Exec>
  </Actions>
</Task>
''';
  }

  static Uint8List _encodeUtf16LeWithBom(String text) {
    final units = text.codeUnits;
    final bytes = Uint8List(2 + units.length * 2);
    bytes[0] = 0xFF;
    bytes[1] = 0xFE;
    final byteData = ByteData.sublistView(bytes);
    for (var i = 0; i < units.length; i++) {
      byteData.setUint16(2 + i * 2, units[i], Endian.little);
    }
    return bytes;
  }

  static bool _isTaskXmlEnabled(String xml) {
    return !RegExp(
      r'<Enabled>\s*false\s*</Enabled>',
      caseSensitive: false,
    ).hasMatch(xml);
  }

  bool _isTaskXmlUpToDate(String xml) {
    final normalizedXml = xml.toLowerCase();
    final canonicalCommandTag =
        '<command>${_escapeXmlText(launchCommand)}</command>'.toLowerCase();
    final escapedQuoteCommandTag =
        '<command>${_escapeXml(launchCommand)}</command>'.toLowerCase();
    final hasMatchingCommand =
        normalizedXml.contains(canonicalCommandTag) ||
        normalizedXml.contains(escapedQuoteCommandTag);
    return hasMatchingCommand &&
        normalizedXml.contains('<runlevel>highestavailable</runlevel>') &&
        normalizedXml.contains(
          '<disallowstartifonbatteries>false</disallowstartifonbatteries>',
        ) &&
        normalizedXml.contains('<executiontimelimit>pt0s</executiontimelimit>');
  }

  Future<ProcessResult> _queryTaskXml() {
    return _runProcess(_systemExecutable('schtasks.exe'), [
      '/Query',
      '/TN',
      taskName,
      '/XML',
    ]);
  }

  String? _consumeRecentQueriedXml() {
    final xml = _recentQueriedXml;
    final at = _recentQueriedAt;
    _recentQueriedXml = null;
    _recentQueriedAt = null;
    if (xml == null || at == null) return null;
    if (DateTime.now().difference(at) > const Duration(seconds: 2)) {
      return null;
    }
    return xml;
  }

  Future<void> _cleanupLegacyRegistryEntries() async {
    if (_legacyRegistryCleaned) return;
    _legacyRegistryCleaned = true;
    final regExe = _systemExecutable('reg.exe');
    await Future.wait([
      for (final key in [legacyRunSubKey, legacyStartupApprovedSubKey])
        _runProcess(regExe, [
          'delete',
          key,
          '/v',
          brand.appName,
          '/f',
        ]).catchError((_) => ProcessResult(0, 0, '', '')),
    ]);
  }

  @override
  Future<bool> isEnabled() async {
    _recentQueriedXml = null;
    _recentQueriedAt = null;
    try {
      final result = await _queryTaskXml();
      if (result.exitCode != 0) return false;
      final xml = result.stdout.toString();
      final enabled = _isTaskXmlEnabled(xml);
      if (enabled) {
        _recentQueriedXml = xml;
        _recentQueriedAt = DateTime.now();
      }
      return enabled;
    } catch (e) {
      debugPrint('WindowsAutoStartService: isEnabled failed: $e');
      return false;
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    _recentQueriedXml = null;
    _recentQueriedAt = null;
    final schtasks = _systemExecutable('schtasks.exe');
    if (enabled) {
      final userId = await _resolveCurrentUserId();
      final xmlContent = buildTaskXml(userId: userId);
      final tempDir = await Directory.systemTemp.createTemp('phantom_task_');
      try {
        final xmlFile = File(p.join(tempDir.path, '$taskName.xml'));
        await xmlFile.writeAsBytes(
          _encodeUtf16LeWithBom(xmlContent),
          flush: true,
        );
        final res = await _runProcess(schtasks, [
          '/Create',
          '/TN',
          taskName,
          '/XML',
          xmlFile.path,
          '/F',
        ]);
        if (res.exitCode != 0) {
          final detail = '${res.stderr} ${res.stdout}'.trim();
          throw StateError(
            'schtasks /Create failed (${res.exitCode}): $detail',
          );
        }
      } finally {
        try {
          await tempDir.delete(recursive: true);
        } catch (_) {}
      }
    } else {
      final res = await _runProcess(schtasks, [
        '/Delete',
        '/TN',
        taskName,
        '/F',
      ]);
      if (res.exitCode != 0) {
        final query = await _queryTaskXml();
        if (query.exitCode == 0) {
          final detail = '${res.stderr} ${res.stdout}'.trim();
          throw StateError(
            'schtasks /Delete failed (${res.exitCode}): $detail',
          );
        }
      }
    }
    await _cleanupLegacyRegistryEntries();
  }

  @override
  Future<void> syncIfEnabled() async {
    try {
      String? xml = _consumeRecentQueriedXml();
      if (xml == null) {
        final result = await _queryTaskXml();
        if (result.exitCode != 0) return;
        xml = result.stdout.toString();
      }
      if (!_isTaskXmlEnabled(xml)) return;
      if (!_isTaskXmlUpToDate(xml)) {
        await setEnabled(true);
      }
    } catch (e) {
      debugPrint('WindowsAutoStartService: syncIfEnabled failed: $e');
    }
  }

  static Future<ProcessResult> _defaultRunProcess(
    String executable,
    List<String> arguments,
  ) async {
    final raw = await Process.run(
      executable,
      arguments,
      stdoutEncoding: null,
      stderrEncoding: null,
    );
    return ProcessResult(
      raw.pid,
      raw.exitCode,
      _decodeOutput(raw.stdout),
      _decodeOutput(raw.stderr),
    );
  }

  static String _decodeOutput(Object? data) {
    if (data == null) return '';
    if (data is String) return data;
    if (data is List<int>) {
      return decodeProcessBytes(data);
    }
    return data.toString();
  }

  /// 解码 Windows 控制台子进程输出：优先处理 UTF-16LE BOM 与 UTF-8，
  /// 当中文等本地系统代码页（如 CP936）导致 UTF-8 解析失败时回退到 `CP_ACP`。
  static String decodeProcessBytes(
    List<int> data, {
    String? Function(List<int> bytes)? acpDecoder,
  }) {
    if (data.isEmpty) return '';
    if (data.length >= 2 && data[0] == 0xFF && data[1] == 0xFE) {
      final units = <int>[];
      for (var i = 2; i + 1 < data.length; i += 2) {
        units.add(data[i] | (data[i + 1] << 8));
      }
      return String.fromCharCodes(units);
    }
    try {
      return utf8.decode(data);
    } on FormatException {
      final decoder = acpDecoder ?? _decodeSystemAcp;
      final decoded = decoder(data);
      if (decoded != null) return decoded;
      return utf8.decode(data, allowMalformed: true);
    }
  }

  static String? _decodeSystemAcp(List<int> bytes) {
    if (!Platform.isWindows) return null;
    try {
      return _WindowsAcpDecoder.decode(bytes);
    } catch (_) {
      return null;
    }
  }
}

typedef _MultiByteToWideCharNative =
    Int32 Function(
      Uint32 codePage,
      Uint32 dwFlags,
      Pointer<Uint8> lpMultiByteStr,
      Int32 cbMultiByte,
      Pointer<Utf16> lpWideCharStr,
      Int32 cchWideChar,
    );
typedef _MultiByteToWideCharDart =
    int Function(
      int codePage,
      int dwFlags,
      Pointer<Uint8> lpMultiByteStr,
      int cbMultiByte,
      Pointer<Utf16> lpWideCharStr,
      int cchWideChar,
    );

class _WindowsAcpDecoder {
  static const int _cpAcp = 0;
  static DynamicLibrary? _kernel32;
  static _MultiByteToWideCharDart? _multiByteToWideChar;

  static String decode(List<int> bytes) {
    if (bytes.isEmpty) return '';
    _kernel32 ??= DynamicLibrary.open('kernel32.dll');
    _multiByteToWideChar ??= _kernel32!
        .lookupFunction<_MultiByteToWideCharNative, _MultiByteToWideCharDart>(
          'MultiByteToWideChar',
        );

    final src = calloc<Uint8>(bytes.length);
    try {
      src.asTypedList(bytes.length).setAll(0, bytes);
      final requiredChars = _multiByteToWideChar!(
        _cpAcp,
        0,
        src,
        bytes.length,
        nullptr,
        0,
      );
      if (requiredChars <= 0) {
        throw StateError('MultiByteToWideChar size query failed');
      }
      final dst = calloc<Uint16>(requiredChars + 1);
      try {
        final written = _multiByteToWideChar!(
          _cpAcp,
          0,
          src,
          bytes.length,
          dst.cast(),
          requiredChars,
        );
        if (written <= 0) {
          throw StateError('MultiByteToWideChar conversion failed');
        }
        return dst.cast<Utf16>().toDartString(length: written);
      } finally {
        calloc.free(dst);
      }
    } finally {
      calloc.free(src);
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
