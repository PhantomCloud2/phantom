import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:phantom/gen/singbox_generated_bindings.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/services/singbox/service/singbox_directories.dart';
import 'package:path/path.dart' as p;
import 'package:rxdart/rxdart.dart';
import 'package:watcher/watcher.dart';

class FFISingboxService implements SingboxService {
  static final DynamicLibrary _lib = _openLibrary();
  static final SingboxNativeLibrary _box = SingboxNativeLibrary(_lib);
  static final int _startAddr = _lib
      .lookup<NativeFunction<Pointer<Char> Function(Pointer<Char>, Uint8)>>(
        'start',
      )
      .address;
  static final int _stopAddr = _lib
      .lookup<NativeFunction<Pointer<Char> Function()>>('stop')
      .address;
  static final int _restartAddr = _lib
      .lookup<NativeFunction<Pointer<Char> Function(Pointer<Char>, Uint8)>>(
        'restart',
      )
      .address;
  static final int _reloadAddr = _lib.providesSymbol('reload')
      ? _lib
            .lookup<
              NativeFunction<Pointer<Char> Function(Pointer<Char>, Uint8)>
            >('reload')
            .address
      : 0;
  static final int _selectOutboundAddr = _lib
      .lookup<
        NativeFunction<Pointer<Char> Function(Pointer<Char>, Pointer<Char>)>
      >('selectOutbound')
      .address;
  static final int _urlTestAddr = _lib
      .lookup<NativeFunction<Pointer<Char> Function(Pointer<Char>)>>('urlTest')
      .address;
  static final int _freeStringAddr = _lib.providesSymbol('freeString')
      ? _lib.lookup<NativeFunction<Void Function(Pointer<Char>)>>('freeString').address
      : 0;

  late final ValueStream<SingboxStatus> _status;
  late final ReceivePort _statusReceiver;
  Stream<SingboxStats>? _serviceStatsStream;
  Stream<List<SingboxOutboundGroup>>? _outboundsStream;

  FFISingboxService();

  static DynamicLibrary _openLibrary() {
    final String libraryName = _getLibraryName();
    final String fullPath = _getFullPath(libraryName);
    return DynamicLibrary.open(fullPath);
  }

  static String _consumeErrorAddr(Pointer<Char> ptr, int freeStringAddr) {
    if (ptr == nullptr) return '';
    try {
      return ptr.cast<Utf8>().toDartString();
    } finally {
      if (freeStringAddr != 0) {
        final freeStr = Pointer<NativeFunction<Void Function(Pointer<Char>)>>.fromAddress(
          freeStringAddr,
        ).asFunction<void Function(Pointer<Char>)>();
        freeStr(ptr);
      }
    }
  }

  static String _consumeError(Pointer<Char> ptr) =>
      _consumeErrorAddr(ptr, _freeStringAddr);

  static String _getLibraryName() {
    if (Platform.isWindows) return "libcore.dll";
    if (Platform.isMacOS) return "libcore.dylib";
    return "libcore.so";
  }

  static String _getFullPath(String libraryName) {
    String basePath = Platform.environment.containsKey('FLUTTER_TEST')
        ? "libcore"
        : "";
    return p.join(basePath, libraryName);
  }

  @override
  Future<void> init() async {
    _box.setupOnce(NativeApi.initializeApiDLData);
    _statusReceiver = ReceivePort('service status receiver');
    final source = _statusReceiver
        .asBroadcastStream()
        .map((event) => jsonDecode(event as String))
        .map(SingboxStatus.fromEvent);
    _status = ValueConnectableStream.seeded(
      source,
      const SingboxStopped(),
    ).autoConnect();
    debugPrint('ffi init!');
  }

  @override
  TaskEither<String, Unit> setup(bool debug) {
    final port = _statusReceiver.sendPort.nativePort;
    return TaskEither(() async {
      final directories = await AppDirectories().getDirectories();
      final basePtr = directories.baseDir.path.toNativeUtf8();
      final workingPtr = directories.workingDir.path.toNativeUtf8();
      final tempPtr = directories.tempDir.path.toNativeUtf8();
      try {
        final err = _consumeError(
          _box.setup(
            basePtr.cast(),
            workingPtr.cast(),
            tempPtr.cast(),
            port,
            debug ? 1 : 0,
          ),
        );
        if (err.isNotEmpty) {
          return left(err);
        }
        return right(unit);
      } finally {
        malloc.free(basePtr);
        malloc.free(workingPtr);
        malloc.free(tempPtr);
      }
    });
  }

  static TaskEither<String, Unit> _runConfigCall(
    int fnAddr,
    String config,
    bool disableMemoryLimit,
  ) {
    final freeAddr = _freeStringAddr;
    final limitFlag = disableMemoryLimit ? 1 : 0;
    return TaskEither(() async {
      final err = await Isolate.run(() {
        final fn = Pointer<NativeFunction<Pointer<Char> Function(Pointer<Char>, Uint8)>>.fromAddress(
          fnAddr,
        ).asFunction<Pointer<Char> Function(Pointer<Char>, int)>();
        final configPtr = config.toNativeUtf8();
        try {
          return _consumeErrorAddr(fn(configPtr.cast(), limitFlag), freeAddr);
        } finally {
          malloc.free(configPtr);
        }
      });
      if (err.isNotEmpty) {
        return left(err);
      }
      return right(unit);
    });
  }

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) => _runConfigCall(_startAddr, config, disableMemoryLimit);

  @override
  TaskEither<String, Unit> stop() {
    final fnAddr = _stopAddr;
    final freeAddr = _freeStringAddr;
    return TaskEither(() async {
      final err = await Isolate.run(() {
        final fn = Pointer<NativeFunction<Pointer<Char> Function()>>.fromAddress(
          fnAddr,
        ).asFunction<Pointer<Char> Function()>();
        return _consumeErrorAddr(fn(), freeAddr);
      });
      if (err.isNotEmpty) {
        return left(err);
      }
      return right(unit);
    });
  }

  @override
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  ) => _runConfigCall(
    _reloadAddr != 0 ? _reloadAddr : _restartAddr,
    config,
    disableMemoryLimit,
  );

  @override
  TaskEither<String, Unit> resetTunnel() {
    throw UnimplementedError("reset tunnel function unavailable on platform");
  }

  @override
  Stream<SingboxStatus> watchStatus() => _status;

  @override
  Stream<SingboxStats> watchStats() {
    if (_serviceStatsStream != null) return _serviceStatsStream!;
    final receiver = ReceivePort('stats');
    final statusStream = receiver
        .asBroadcastStream(
          onCancel: (_) {
            final err = _consumeError(_box.stopCommandClient(1));
            if (err.isNotEmpty) {}
            receiver.close();
            _serviceStatsStream = null;
          },
        )
        .map((event) {
          if (event case String _) {
            if (event.startsWith('error:')) {
              throw event.replaceFirst('error:', "");
            }
            return SingboxStats.fromJson(
              jsonDecode(event) as Map<String, dynamic>,
            );
          }
          throw "invalid type";
        });

    try {
      final err = _consumeError(
        _box.startCommandClient(1, receiver.sendPort.nativePort),
      );
      if (err.isNotEmpty) {
        throw err;
      }
    } catch (e) {
      receiver.close();
      rethrow;
    }

    return _serviceStatsStream = statusStream;
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() {
    if (_outboundsStream != null) return _outboundsStream!;
    final receiver = ReceivePort('groups');
    final outboundsStream = receiver
        .asBroadcastStream(
          onCancel: (_) {
            receiver.close();
            _outboundsStream = null;
            final err = _consumeError(_box.stopCommandClient(5));
            if (err.isNotEmpty) {}
          },
        )
        .map((event) {
          if (event case String _) {
            if (event.startsWith('error:')) {
              throw event.replaceFirst('error:', "");
            }

            return (jsonDecode(event) as List).map((e) {
              return SingboxOutboundGroup.fromJson(e as Map<String, dynamic>);
            }).toList();
          }
          throw "invalid type";
        });

    try {
      final err = _consumeError(
        _box.startCommandClient(5, receiver.sendPort.nativePort),
      );
      if (err.isNotEmpty) {
        throw err;
      }
    } catch (e) {
      receiver.close();
      rethrow;
    }

    return _outboundsStream = outboundsStream;
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() {
    final receiver = ReceivePort('active groups');
    final outboundsStream = receiver
        .asBroadcastStream(
          onCancel: (_) {
            receiver.close();
            final err = _consumeError(_box.stopCommandClient(13));
            if (err.isNotEmpty) {}
          },
        )
        .map((event) {
          if (event case String _) {
            if (event.startsWith('error:')) {
              throw event.replaceFirst('error:', "");
            }

            return (jsonDecode(event) as List).map((e) {
              return SingboxOutboundGroup.fromJson(e as Map<String, dynamic>);
            }).toList();
          }
          throw "invalid type";
        });

    try {
      final err = _consumeError(
        _box.startCommandClient(13, receiver.sendPort.nativePort),
      );
      if (err.isNotEmpty) {
        throw err;
      }
    } catch (e) {
      receiver.close();
      rethrow;
    }

    return outboundsStream;
  }

  @override
  TaskEither<String, Unit> selectOutbound(String groupTag, String outboundTag) {
    final fnAddr = _selectOutboundAddr;
    final freeAddr = _freeStringAddr;
    return TaskEither(() async {
      final err = await Isolate.run(() {
        final fn = Pointer<NativeFunction<Pointer<Char> Function(Pointer<Char>, Pointer<Char>)>>.fromAddress(
          fnAddr,
        ).asFunction<Pointer<Char> Function(Pointer<Char>, Pointer<Char>)>();
        final groupPtr = groupTag.toNativeUtf8();
        final outboundPtr = outboundTag.toNativeUtf8();
        try {
          return _consumeErrorAddr(
            fn(groupPtr.cast(), outboundPtr.cast()),
            freeAddr,
          );
        } finally {
          malloc.free(groupPtr);
          malloc.free(outboundPtr);
        }
      });
      if (err.isNotEmpty) {
        return left(err);
      }
      return right(unit);
    });
  }

  @override
  TaskEither<String, Unit> urlTest(String groupTag) {
    final fnAddr = _urlTestAddr;
    final freeAddr = _freeStringAddr;
    return TaskEither(() async {
      final err = await Isolate.run(() {
        final fn = Pointer<NativeFunction<Pointer<Char> Function(Pointer<Char>)>>.fromAddress(
          fnAddr,
        ).asFunction<Pointer<Char> Function(Pointer<Char>)>();
        final groupPtr = groupTag.toNativeUtf8();
        try {
          return _consumeErrorAddr(fn(groupPtr.cast()), freeAddr);
        } finally {
          malloc.free(groupPtr);
        }
      });
      if (err.isNotEmpty) {
        return left(err);
      }
      return right(unit);
    });
  }

  final _logBuffer = <String>[];
  int _logFilePosition = 0;

  @override
  Stream<List<String>> watchLogs(String path) async* {
    yield await _readLogFile(File(path));
    yield* Watcher(
      path,
      pollingDelay: const Duration(seconds: 1),
    ).events.asyncMap((event) async {
      if (event.type == ChangeType.MODIFY) {
        await _readLogFile(File(path));
      }
      return _logBuffer;
    });
  }

  @override
  TaskEither<String, Unit> clearLogs() {
    return TaskEither(() async {
      _logBuffer.clear();
      return right(unit);
    });
  }

  Future<List<String>> _readLogFile(File file) async {
    if (!await file.exists()) return _logBuffer;
    final length = await file.length();
    if (length < _logFilePosition) {
      _logFilePosition = 0;
    }
    if (length == _logFilePosition) return _logBuffer;
    final content = await file
        .openRead(_logFilePosition, length)
        .transform(utf8.decoder)
        .join();
    _logFilePosition = length;
    final lines = const LineSplitter().convert(content);
    if (lines.length > 300) {
      lines.removeRange(0, lines.length - 300);
    }
    for (final line in lines) {
      _logBuffer.add(line);
      if (_logBuffer.length > 300) {
        _logBuffer.removeAt(0);
      }
    }
    return _logBuffer;
  }
}
