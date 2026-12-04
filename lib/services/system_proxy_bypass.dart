import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

/// 桌面端系统代理绕过（Bypass）管理接口。
///
/// 仅修改操作系统的绕过域名/IP 列表，不干预代理开关本身（开关仍由内核负责）。
abstract interface class SystemProxyBypassService {
  Future<void> apply();
  Future<void> restore();
}

/// 移动端或不支持系统代理绕过的平台空实现。
class NoopSystemProxyBypassService implements SystemProxyBypassService {
  const NoopSystemProxyBypassService();

  @override
  Future<void> apply() async {}

  @override
  Future<void> restore() async {}
}

SystemProxyBypassService createSystemProxyBypassService(String os) {
  return switch (os) {
    'macos' => MacosSystemProxyBypassService(),
    'windows' => WindowsSystemProxyBypassService(),
    _ => const NoopSystemProxyBypassService(),
  };
}

typedef ProcessRunner =
    Future<ProcessResult> Function(String executable, List<String> arguments);

/// macOS 系统代理绕过服务，通过 `networksetup` 读写各启用网卡的 Bypass 列表。
class MacosSystemProxyBypassService implements SystemProxyBypassService {
  static const defaultBypassDomains = <String>[
    'localhost',
    '127.0.0.1',
    '::1',
    '*.local',
    '10.0.0.0/8',
    '169.254.0.0/16',
    '172.16.0.0/12',
    '192.168.0.0/16',
    'fc00::/7',
    'fe80::/10',
  ];

  final ProcessRunner _runProcess;
  final Map<String, List<String>> _savedByService = {};
  Future<void> _opChain = Future.value();
  int _epoch = 0;

  MacosSystemProxyBypassService({ProcessRunner? runProcess})
    : _runProcess = runProcess ?? Process.run;

  Future<void> _enqueue(Future<void> Function() task) {
    final next = _opChain.then((_) => task());
    _opChain = next.catchError((_) {});
    return next;
  }

  static List<String> parseNetworkServices(String stdout) {
    final services = <String>[];
    for (final rawLine in stdout.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('An asterisk') ||
          line.startsWith('*')) {
        continue;
      }
      services.add(line);
    }
    return services;
  }

  static List<String> parseBypassDomains(String stdout) {
    final lower = stdout.toLowerCase();
    if (lower.contains("there aren't any bypass domains set")) {
      return const [];
    }
    final domains = <String>[];
    for (final rawLine in stdout.split('\n')) {
      final line = rawLine.trim();
      if (line.isNotEmpty) {
        domains.add(line);
      }
    }
    return domains;
  }

  static List<String> mergeBypassDomains(
    List<String> existing,
    List<String> additions,
  ) {
    final seen = <String>{};
    final merged = <String>[];
    for (final item in existing) {
      final key = item.toLowerCase();
      if (seen.add(key)) {
        merged.add(item);
      }
    }
    for (final item in additions) {
      final key = item.toLowerCase();
      if (seen.add(key)) {
        merged.add(item);
      }
    }
    return merged;
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Future<void> apply() {
    final epoch = ++_epoch;
    return _enqueue(() => _apply(epoch));
  }

  Future<void> _apply(int epoch) async {
    if (epoch != _epoch) return;
    final List<String> services;
    try {
      final listResult = await _runProcess('networksetup', [
        '-listallnetworkservices',
      ]);
      if (listResult.exitCode != 0) {
        debugPrint(
          'MacosSystemProxyBypassService: list services failed: ${listResult.stderr}',
        );
        return;
      }
      services = parseNetworkServices(listResult.stdout.toString());
    } catch (e) {
      debugPrint('MacosSystemProxyBypassService: list services error: $e');
      return;
    }

    if (epoch != _epoch || services.isEmpty) return;
    await Future.wait(services.map((service) => _applyService(service, epoch)));
  }

  Future<void> _applyService(String service, int epoch) async {
    if (epoch != _epoch) return;
    try {
      final getResult = await _runProcess('networksetup', [
        '-getproxybypassdomains',
        service,
      ]);
      if (getResult.exitCode != 0) {
        debugPrint(
          'MacosSystemProxyBypassService: get bypass failed for $service: ${getResult.stderr}',
        );
        return;
      }
      final current = parseBypassDomains(getResult.stdout.toString());
      final merged = mergeBypassDomains(current, defaultBypassDomains);
      if (_listEquals(current, merged) || epoch != _epoch) return;

      final setResult = await _runProcess('networksetup', [
        '-setproxybypassdomains',
        service,
        ...merged,
      ]);
      if (setResult.exitCode != 0) {
        debugPrint(
          'MacosSystemProxyBypassService: set bypass failed for $service: ${setResult.stderr}',
        );
        return;
      }
      _savedByService.putIfAbsent(service, () => List<String>.from(current));
    } catch (e) {
      debugPrint('MacosSystemProxyBypassService: apply error ($service): $e');
    }
  }

  @override
  Future<void> restore() {
    ++_epoch;
    return _enqueue(_restore);
  }

  Future<void> _restore() async {
    if (_savedByService.isEmpty) return;
    final snapshot = Map<String, List<String>>.from(_savedByService);
    _savedByService.clear();

    await Future.wait(snapshot.entries.map(_restoreService));
  }

  Future<void> _restoreService(MapEntry<String, List<String>> entry) async {
    try {
      final args = <String>[
        '-setproxybypassdomains',
        entry.key,
        if (entry.value.isEmpty) 'Empty' else ...entry.value,
      ];
      final setResult = await _runProcess('networksetup', args);
      if (setResult.exitCode != 0) {
        debugPrint(
          'MacosSystemProxyBypassService: restore failed for ${entry.key}: ${setResult.stderr}',
        );
      }
    } catch (e) {
      debugPrint(
        'MacosSystemProxyBypassService: restore error (${entry.key}): $e',
      );
    }
  }
}

/// Windows 系统代理绕过服务，通过 WinINet API 读写当前用户的 `ProxyOverride`。
class WindowsSystemProxyBypassService implements SystemProxyBypassService {
  static const defaultBypassEntries = <String>[
    'localhost',
    '127.*',
    '10.*',
    '169.254.*',
    '172.16.*',
    '172.17.*',
    '172.18.*',
    '172.19.*',
    '172.20.*',
    '172.21.*',
    '172.22.*',
    '172.23.*',
    '172.24.*',
    '172.25.*',
    '172.26.*',
    '172.27.*',
    '172.28.*',
    '172.29.*',
    '172.30.*',
    '172.31.*',
    '192.168.*',
    '*.local',
    '<local>',
  ];

  final String? Function() _readOverride;
  final void Function(String value) _writeOverride;
  String? _savedOverride;

  WindowsSystemProxyBypassService({
    String? Function()? readOverride,
    void Function(String value)? writeOverride,
  }) : _readOverride = readOverride ?? _WinInetBypassBridge.readProxyBypass,
       _writeOverride = writeOverride ?? _WinInetBypassBridge.writeProxyBypass;

  static String mergeWindowsBypass(String existing, List<String> additions) {
    final seen = <String>{};
    final items = <String>[];
    var hasLocalToken = false;

    for (final raw in existing.split(';')) {
      final token = raw.trim();
      if (token.isEmpty) continue;
      if (token.toLowerCase() == '<local>') {
        hasLocalToken = true;
        continue;
      }
      if (seen.add(token.toLowerCase())) {
        items.add(token);
      }
    }

    for (final raw in additions) {
      final token = raw.trim();
      if (token.isEmpty) continue;
      if (token.toLowerCase() == '<local>') {
        hasLocalToken = true;
        continue;
      }
      if (seen.add(token.toLowerCase())) {
        items.add(token);
      }
    }

    if (hasLocalToken) {
      items.add('<local>');
    }
    return items.join(';');
  }

  @override
  Future<void> apply() async {
    try {
      final current = _readOverride();
      if (current == null) {
        debugPrint(
          'WindowsSystemProxyBypassService: skip apply because reading ProxyOverride failed',
        );
        return;
      }
      final merged = mergeWindowsBypass(current, defaultBypassEntries);
      if (merged == current) return;
      _writeOverride(merged);
      _savedOverride ??= current;
    } catch (e) {
      debugPrint('WindowsSystemProxyBypassService: apply error: $e');
    }
  }

  @override
  Future<void> restore() async {
    final saved = _savedOverride;
    if (saved == null) return;
    _savedOverride = null;
    try {
      _writeOverride(saved);
    } catch (e) {
      debugPrint('WindowsSystemProxyBypassService: restore error: $e');
    }
  }
}

const int _internetOptionRefresh = 37;
const int _internetOptionSettingsChanged = 39;
const int _internetOptionPerConnectionOption = 75;
const int _internetOptionProxySettingsChanged = 95;
const int _internetPerConnProxyBypass = 3;

final class _InternetPerConnOptionW extends Struct {
  @Uint32()
  external int dwOption;

  external Pointer<Void> value;
}

final class _InternetPerConnOptionListW extends Struct {
  @Uint32()
  external int dwSize;

  external Pointer<Utf16> pszConnection;

  @Uint32()
  external int dwOptionCount;

  @Uint32()
  external int dwOptionError;

  external Pointer<_InternetPerConnOptionW> pOptions;
}

typedef _InternetQueryOptionWNative =
    Int32 Function(
      Pointer<Void> hInternet,
      Uint32 dwOption,
      Pointer<Void> lpBuffer,
      Pointer<Uint32> lpdwBufferLength,
    );
typedef _InternetQueryOptionWDart =
    int Function(
      Pointer<Void> hInternet,
      int dwOption,
      Pointer<Void> lpBuffer,
      Pointer<Uint32> lpdwBufferLength,
    );

typedef _InternetSetOptionWNative =
    Int32 Function(
      Pointer<Void> hInternet,
      Uint32 dwOption,
      Pointer<Void> lpBuffer,
      Uint32 dwBufferLength,
    );
typedef _InternetSetOptionWDart =
    int Function(
      Pointer<Void> hInternet,
      int dwOption,
      Pointer<Void> lpBuffer,
      int dwBufferLength,
    );

typedef _GlobalFreeNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _GlobalFreeDart = Pointer<Void> Function(Pointer<Void> hMem);

class _WinInetBypassBridge {
  static DynamicLibrary? _wininet;
  static DynamicLibrary? _kernel32;
  static _InternetQueryOptionWDart? _queryOptionW;
  static _InternetSetOptionWDart? _setOptionW;
  static _GlobalFreeDart? _globalFree;

  static void _ensureLoaded() {
    if (!Platform.isWindows) {
      throw UnsupportedError('WinINet is only available on Windows');
    }
    _wininet ??= DynamicLibrary.open('wininet.dll');
    _kernel32 ??= DynamicLibrary.open('kernel32.dll');
    _queryOptionW ??= _wininet!
        .lookupFunction<_InternetQueryOptionWNative, _InternetQueryOptionWDart>(
          'InternetQueryOptionW',
        );
    _setOptionW ??= _wininet!
        .lookupFunction<_InternetSetOptionWNative, _InternetSetOptionWDart>(
          'InternetSetOptionW',
        );
    _globalFree ??= _kernel32!
        .lookupFunction<_GlobalFreeNative, _GlobalFreeDart>('GlobalFree');
  }

  static int _initOptionList(
    Pointer<_InternetPerConnOptionListW> list,
    Pointer<_InternetPerConnOptionW> option,
    Pointer<Void> optionValue,
  ) {
    option.ref.dwOption = _internetPerConnProxyBypass;
    option.ref.value = optionValue;

    final listSize = sizeOf<_InternetPerConnOptionListW>();
    list.ref.dwSize = listSize;
    list.ref.pszConnection = nullptr;
    list.ref.dwOptionCount = 1;
    list.ref.dwOptionError = 0;
    list.ref.pOptions = option;
    return listSize;
  }

  static String? readProxyBypass() {
    _ensureLoaded();
    final option = calloc<_InternetPerConnOptionW>();
    final list = calloc<_InternetPerConnOptionListW>();
    final sizePtr = calloc<Uint32>();
    try {
      final listSize = _initOptionList(list, option, nullptr);
      sizePtr.value = listSize;
      final ok = _queryOptionW!(
        nullptr,
        _internetOptionPerConnectionOption,
        list.cast(),
        sizePtr,
      );
      if (ok == 0) return null;

      final valuePtr = option.ref.value;
      if (valuePtr == nullptr) return '';
      try {
        return valuePtr.cast<Utf16>().toDartString();
      } finally {
        _globalFree!(valuePtr);
      }
    } finally {
      calloc.free(sizePtr);
      calloc.free(list);
      calloc.free(option);
    }
  }

  static void writeProxyBypass(String bypass) {
    _ensureLoaded();
    final option = calloc<_InternetPerConnOptionW>();
    final list = calloc<_InternetPerConnOptionListW>();
    final bypassPtr = bypass.toNativeUtf16();
    try {
      final listSize = _initOptionList(list, option, bypassPtr.cast());
      final ok = _setOptionW!(
        nullptr,
        _internetOptionPerConnectionOption,
        list.cast(),
        listSize,
      );
      if (ok == 0) {
        throw StateError('InternetSetOptionW(PerConnectionOption) failed');
      }
      _setOptionW!(nullptr, _internetOptionSettingsChanged, nullptr, 0);
      _setOptionW!(nullptr, _internetOptionProxySettingsChanged, nullptr, 0);
      _setOptionW!(nullptr, _internetOptionRefresh, nullptr, 0);
    } finally {
      calloc.free(bypassPtr);
      calloc.free(list);
      calloc.free(option);
    }
  }
}
