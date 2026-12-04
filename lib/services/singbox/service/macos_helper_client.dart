import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:phantom/config/brand_config.dart';

class _CachedFileHashes {
  final int helperSize;
  final DateTime helperModified;
  final int dylibSize;
  final DateTime dylibModified;
  final String helperSha;
  final String dylibSha;

  const _CachedFileHashes({
    required this.helperSize,
    required this.helperModified,
    required this.dylibSize,
    required this.dylibModified,
    required this.helperSha,
    required this.dylibSha,
  });
}

class _SingleDigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class HelperPermissionException implements Exception {
  final String message;
  const HelperPermissionException(this.message);

  @override
  String toString() => message;
}

class PrivilegedCommandResult {
  final int exitCode;
  final String stdout;
  final String stderr;
  const PrivilegedCommandResult({
    required this.exitCode,
    this.stdout = '',
    this.stderr = '',
  });
}

typedef PrivilegedScriptRunner =
    Future<PrivilegedCommandResult> Function(String scriptContent);
typedef UnixSocketConnector = Future<Socket> Function(String socketPath);

class MacosHelperPaths {
  final String helperLabel;
  final String bundledHelperPath;
  final String bundledDylibPath;
  final String installDir;
  final String installedHelperPath;
  final String installedDylibPath;
  final String baseDir;
  final String workingDir;
  final String tempDir;
  final String plistPath;
  final String socketPath;
  final String logPath;

  const MacosHelperPaths({
    required this.helperLabel,
    required this.bundledHelperPath,
    required this.bundledDylibPath,
    required this.installDir,
    required this.installedHelperPath,
    required this.installedDylibPath,
    required this.baseDir,
    required this.workingDir,
    required this.tempDir,
    required this.plistPath,
    required this.socketPath,
    required this.logPath,
  });

  factory MacosHelperPaths.forBrand(
    AppBrandConfig brand, {
    String? executablePath,
  }) {
    final helperLabel = resolveHelperLabel(brand);
    final exe = executablePath ?? Platform.resolvedExecutable;
    final contentsDir = p.dirname(p.dirname(exe));
    final installDir = '/Library/Application Support/$helperLabel';
    return MacosHelperPaths(
      helperLabel: helperLabel,
      bundledHelperPath: p.join(contentsDir, 'Helpers', 'tunnel-helper'),
      bundledDylibPath: p.join(contentsDir, 'Frameworks', 'libcore.dylib'),
      installDir: installDir,
      installedHelperPath: '$installDir/tunnel-helper',
      installedDylibPath: '$installDir/libcore.dylib',
      baseDir: '$installDir/base',
      workingDir: '$installDir/working',
      tempDir: '$installDir/temp',
      plistPath: '/Library/LaunchDaemons/$helperLabel.plist',
      socketPath: '/var/run/$helperLabel.sock',
      logPath: '$installDir/helper.log',
    );
  }

  static String resolveHelperLabel(AppBrandConfig brand) {
    return brand.appName.toLowerCase() == 'nano'
        ? 'com.nanocloud.helper'
        : 'com.phantom.helper';
  }
}

class MacosHelperClient {
  final MacosHelperPaths paths;
  final UnixSocketConnector _connectSocket;
  final PrivilegedScriptRunner _runPrivilegedScript;

  Socket? _socket;
  StreamSubscription<String>? _socketSub;
  Future<void>? _connecting;
  Future<void>? _ensuring;
  _CachedFileHashes? _cachedHashes;
  bool _intentionalClose = false;
  int _nextId = 1;

  final Map<String, Completer<Map<String, dynamic>>> _pending = {};
  final StreamController<String> _statusController =
      StreamController<String>.broadcast();
  final StreamController<String> _statsController =
      StreamController<String>.broadcast();
  final StreamController<String> _groupsController =
      StreamController<String>.broadcast();
  final StreamController<String> _activeGroupsController =
      StreamController<String>.broadcast();

  MacosHelperClient({
    required this.paths,
    UnixSocketConnector? socketConnector,
    PrivilegedScriptRunner? privilegedRunner,
  }) : _connectSocket = socketConnector ?? _defaultSocketConnector,
       _runPrivilegedScript =
           privilegedRunner ?? _defaultPrivilegedScriptRunner;

  Stream<String> get statusStream => _statusController.stream;
  Stream<String> get statsStream => _statsController.stream;
  Stream<String> get groupsStream => _groupsController.stream;
  Stream<String> get activeGroupsStream => _activeGroupsController.stream;

  bool get isConnected => _socket != null;

  static Future<Socket> _defaultSocketConnector(String socketPath) {
    return Socket.connect(
      InternetAddress(socketPath, type: InternetAddressType.unix),
      0,
      timeout: const Duration(seconds: 2),
    );
  }

  static Future<PrivilegedCommandResult> _defaultPrivilegedScriptRunner(
    String scriptContent,
  ) async {
    final tmpFile = File(
      p.join(
        Directory.systemTemp.path,
        'phantom_helper_install_${pid}_${DateTime.now().microsecondsSinceEpoch}.sh',
      ),
    );
    await tmpFile.writeAsString(scriptContent, flush: true);
    await Process.run('chmod', ['700', tmpFile.path]);
    try {
      final shellCmd = "/bin/sh ${_shellQuote(tmpFile.path)}";
      final appleScript =
          'do shell script "${_escapeAppleScript(shellCmd)}" with administrator privileges';
      final result = await Process.run('osascript', ['-e', appleScript]);
      return PrivilegedCommandResult(
        exitCode: result.exitCode,
        stdout: result.stdout.toString(),
        stderr: result.stderr.toString(),
      );
    } finally {
      try {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      } catch (_) {}
    }
  }

  Future<void> ensureReady() {
    return _ensuring ??= _ensureReady().whenComplete(() => _ensuring = null);
  }

  Future<void> _ensureReady() async {
    final helperFile = File(paths.bundledHelperPath);
    final dylibFile = File(paths.bundledDylibPath);
    if (!await helperFile.exists()) {
      throw StateError('Bundled helper not found: ${paths.bundledHelperPath}');
    }
    if (!await dylibFile.exists()) {
      throw StateError('Bundled libcore not found: ${paths.bundledDylibPath}');
    }

    final (expectedHelperSha, expectedDylibSha) = await _resolveBundledHashes(
      helperFile,
      dylibFile,
    );

    if (await _isRunningWithExpectedHashes(
      expectedHelperSha,
      expectedDylibSha,
    )) {
      return;
    }

    await disconnect();

    // 先以当前用户态权限将文件暂存至临时目录，避免 App 位于 ~/Downloads 或 ~/Desktop 时 root 脚本读取触发 TCC 拦截；
    // 安装脚本会将内容永久拷贝至 /Library/Application Support/<label>/，安装结束后即清理该临时目录。
    final stageDir = await Directory.systemTemp.createTemp(
      'phantom_helper_stage_',
    );
    final PrivilegedCommandResult result;
    try {
      final stagedHelper = p.join(stageDir.path, 'tunnel-helper');
      final stagedDylib = p.join(stageDir.path, 'libcore.dylib');
      await helperFile.copy(stagedHelper);
      await dylibFile.copy(stagedDylib);

      final script = buildInstallScript(
        paths,
        sourceHelperPath: stagedHelper,
        sourceDylibPath: stagedDylib,
      );
      result = await _runPrivilegedScript(script);
    } finally {
      try {
        if (await stageDir.exists()) {
          await stageDir.delete(recursive: true);
        }
      } catch (_) {}
    }

    if (result.exitCode != 0) {
      final errText = result.stderr.trim();
      final lower = errText.toLowerCase();
      if (lower.contains('cancel') ||
          lower.contains('-128') ||
          lower.contains('not authorized') ||
          lower.contains('permission') ||
          lower.contains('denied')) {
        throw HelperPermissionException(
          'permission denied: ${errText.isEmpty ? 'administrator authorization cancelled' : errText}',
        );
      }
      throw StateError(
        errText.isEmpty
            ? 'Failed to install helper (exit code ${result.exitCode})'
            : errText,
      );
    }

    final deadline = DateTime.now().add(const Duration(seconds: 6));
    while (DateTime.now().isBefore(deadline)) {
      if (await _isRunningWithExpectedHashes(
        expectedHelperSha,
        expectedDylibSha,
      )) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    throw StateError('Helper service did not become ready in time');
  }

  Future<bool> _isRunningWithExpectedHashes(
    String expectedHelperSha,
    String expectedDylibSha,
  ) async {
    try {
      final ping = await sendCommand(
        'ping',
        timeout: const Duration(seconds: 2),
      );
      return ping['helperSha256'] == expectedHelperSha &&
          ping['dylibSha256'] == expectedDylibSha;
    } catch (_) {
      await disconnect();
      return false;
    }
  }

  Future<void> setup(bool debug) async {
    await sendCommand('setup', args: {'debug': debug});
  }

  Future<void> start(String config, bool disableMemoryLimit) async {
    await sendCommand(
      'start',
      args: {'config': config, 'disableMemoryLimit': disableMemoryLimit},
      timeout: const Duration(seconds: 20),
    );
  }

  Future<void> stop() async {
    if (!isConnected && !await File(paths.socketPath).exists()) {
      return;
    }
    try {
      await sendCommand('stop', timeout: const Duration(seconds: 10));
    } finally {
      await disconnect();
    }
  }

  Future<void> restart(String config, bool disableMemoryLimit) async {
    await sendCommand(
      'restart',
      args: {'config': config, 'disableMemoryLimit': disableMemoryLimit},
      timeout: const Duration(seconds: 20),
    );
  }

  Future<void> selectOutbound(String groupTag, String outboundTag) async {
    await sendCommand(
      'selectOutbound',
      args: {'groupTag': groupTag, 'outboundTag': outboundTag},
    );
  }

  Future<void> urlTest(String groupTag) async {
    await sendCommand('urlTest', args: {'groupTag': groupTag});
  }

  Future<void> subscribe(String channel) async {
    await sendCommand('subscribe', args: {'channel': channel});
  }

  Future<void> unsubscribe(String channel) async {
    if (!isConnected) return;
    await sendCommand('unsubscribe', args: {'channel': channel});
  }

  Future<Map<String, dynamic>> sendCommand(
    String cmd, {
    Map<String, dynamic>? args,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    await _ensureConnected();
    final socket = _socket;
    if (socket == null) {
      throw StateError('Helper socket is not connected');
    }

    final id = (_nextId++).toString();
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;

    final payload = <String, dynamic>{'id': id, 'cmd': cmd, ...?args};
    try {
      socket.write('${jsonEncode(payload)}\n');
      final response = await completer.future.timeout(timeout);
      if (response['ok'] != true) {
        final err = response['error']?.toString() ?? 'Helper command failed';
        throw StateError(err.isEmpty ? 'Helper command failed' : err);
      }
      return response;
    } finally {
      _pending.remove(id);
    }
  }

  Future<void> _ensureConnected() {
    if (_socket != null) return Future.value();
    if (_connecting != null) {
      return _connecting!;
    }
    return _connecting = _doConnect().whenComplete(() => _connecting = null);
  }

  Future<void> _doConnect() async {
    _intentionalClose = false;
    final socket = await _connectSocket(paths.socketPath);
    _socket = socket;
    _socketSub = utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .listen(
          _handleLine,
          onError: (Object error) => _handleDisconnect(error),
          onDone: () => _handleDisconnect(null),
          cancelOnError: false,
        );
  }

  void _handleLine(String line) {
    if (line.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type'];
      if (type == 'response') {
        final id = decoded['id']?.toString();
        if (id != null) {
          _pending.remove(id)?.complete(decoded);
        }
      } else if (type == 'event') {
        final channel = decoded['channel']?.toString();
        final data = decoded['data']?.toString();
        if (channel == null || data == null) return;
        switch (channel) {
          case 'status':
            _statusController.add(data);
          case 'stats':
            _statsController.add(data);
          case 'groups':
            _groupsController.add(data);
          case 'activeGroups':
            _activeGroupsController.add(data);
        }
      }
    } catch (_) {}
  }

  void _handleDisconnect(Object? error) {
    final wasIntentional = _intentionalClose;
    final sub = _socketSub;
    _socketSub = null;
    _socket = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final pendingEntries = Map<String, Completer<Map<String, dynamic>>>.from(
      _pending,
    );
    _pending.clear();
    for (final completer in pendingEntries.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          error ?? StateError('Helper connection closed'),
        );
      }
    }
    if (!wasIntentional && !_statusController.isClosed) {
      _statusController.add(jsonEncode({'status': 'Stopped'}));
    }
  }

  Future<void> disconnect() async {
    _intentionalClose = true;
    final sub = _socketSub;
    final sock = _socket;
    _socketSub = null;
    _socket = null;
    await sub?.cancel();
    try {
      await sock?.close();
    } catch (_) {
      sock?.destroy();
    }
    final pendingEntries = Map<String, Completer<Map<String, dynamic>>>.from(
      _pending,
    );
    _pending.clear();
    for (final completer in pendingEntries.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Helper disconnected'));
      }
    }
  }

  Future<void> dispose() async {
    await disconnect();
    await Future.wait([
      _statusController.close(),
      _statsController.close(),
      _groupsController.close(),
      _activeGroupsController.close(),
    ]);
  }

  Future<(String, String)> _resolveBundledHashes(
    File helperFile,
    File dylibFile,
  ) async {
    final helperStat = await helperFile.stat();
    final dylibStat = await dylibFile.stat();
    final cached = _cachedHashes;
    if (cached != null &&
        cached.helperSize == helperStat.size &&
        cached.helperModified == helperStat.modified &&
        cached.dylibSize == dylibStat.size &&
        cached.dylibModified == dylibStat.modified) {
      return (cached.helperSha, cached.dylibSha);
    }

    final helperPath = helperFile.path;
    final dylibPath = dylibFile.path;
    final (helperSha, dylibSha) = await Isolate.run(
      () => (_sha256FileSync(helperPath), _sha256FileSync(dylibPath)),
    );
    _cachedHashes = _CachedFileHashes(
      helperSize: helperStat.size,
      helperModified: helperStat.modified,
      dylibSize: dylibStat.size,
      dylibModified: dylibStat.modified,
      helperSha: helperSha,
      dylibSha: dylibSha,
    );
    return (helperSha, dylibSha);
  }

  static String _sha256FileSync(String path) {
    final raf = File(path).openSync();
    try {
      final sink = _SingleDigestSink();
      final input = sha256.startChunkedConversion(sink);
      final buffer = Uint8List(65536);
      while (true) {
        final read = raf.readIntoSync(buffer);
        if (read <= 0) break;
        input.add(read == buffer.length ? buffer : buffer.sublist(0, read));
      }
      input.close();
      return sink.value!.toString();
    } finally {
      raf.closeSync();
    }
  }

  static String buildInstallScript(
    MacosHelperPaths paths, {
    String? sourceHelperPath,
    String? sourceDylibPath,
  }) {
    final plist = buildLaunchDaemonPlist(paths);
    return '''#!/bin/sh
set -e
LABEL=${_shellQuote(paths.helperLabel)}
INSTALL_DIR=${_shellQuote(paths.installDir)}
PLIST_PATH=${_shellQuote(paths.plistPath)}
SOCKET_PATH=${_shellQuote(paths.socketPath)}
SRC_HELPER=${_shellQuote(sourceHelperPath ?? paths.bundledHelperPath)}
SRC_DYLIB=${_shellQuote(sourceDylibPath ?? paths.bundledDylibPath)}

launchctl bootout system/"\$LABEL" >/dev/null 2>&1 || launchctl unload -w "\$PLIST_PATH" >/dev/null 2>&1 || true
mkdir -p "\$INSTALL_DIR/base" "\$INSTALL_DIR/working" "\$INSTALL_DIR/temp"
cp -f "\$SRC_HELPER" "\$INSTALL_DIR/tunnel-helper"
cp -f "\$SRC_DYLIB" "\$INSTALL_DIR/libcore.dylib"
xattr -cr "\$INSTALL_DIR" >/dev/null 2>&1 || true
chown -R root:wheel "\$INSTALL_DIR"
chmod 755 "\$INSTALL_DIR" "\$INSTALL_DIR/base" "\$INSTALL_DIR/working" "\$INSTALL_DIR/temp" "\$INSTALL_DIR/tunnel-helper" "\$INSTALL_DIR/libcore.dylib"
rm -f "\$SOCKET_PATH"

cat > "\$PLIST_PATH" <<'PHANTOM_PLIST_EOF'
$plist
PHANTOM_PLIST_EOF

chown root:wheel "\$PLIST_PATH"
chmod 644 "\$PLIST_PATH"
launchctl enable system/"\$LABEL" >/dev/null 2>&1 || true
if ! BOOT_ERR=\$(launchctl bootstrap system "\$PLIST_PATH" 2>&1); then
  if ! launchctl load -w "\$PLIST_PATH" >/dev/null 2>&1; then
    echo "\$BOOT_ERR" >&2
    exit 1
  fi
fi
''';
  }

  static String buildLaunchDaemonPlist(MacosHelperPaths paths) {
    return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${_xmlEscape(paths.helperLabel)}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${_xmlEscape(paths.installedHelperPath)}</string>
    <string>--socket</string>
    <string>${_xmlEscape(paths.socketPath)}</string>
    <string>--dylib</string>
    <string>${_xmlEscape(paths.installedDylibPath)}</string>
    <string>--base-dir</string>
    <string>${_xmlEscape(paths.baseDir)}</string>
    <string>--working-dir</string>
    <string>${_xmlEscape(paths.workingDir)}</string>
    <string>--temp-dir</string>
    <string>${_xmlEscape(paths.tempDir)}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>SoftResourceLimits</key>
  <dict>
    <key>NumberOfFiles</key>
    <integer>65536</integer>
  </dict>
  <key>HardResourceLimits</key>
  <dict>
    <key>NumberOfFiles</key>
    <integer>65536</integer>
  </dict>
  <key>StandardOutPath</key>
  <string>${_xmlEscape(paths.logPath)}</string>
  <key>StandardErrorPath</key>
  <string>${_xmlEscape(paths.logPath)}</string>
</dict>
</plist>''';
  }

  static String _shellQuote(String value) {
    return "'${value.replaceAll("'", "'\\''")}'";
  }

  static String _escapeAppleScript(String value) {
    return value.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
  }

  static String _xmlEscape(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}
