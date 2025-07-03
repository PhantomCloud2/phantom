import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:combine/combine.dart';
import 'package:ffi/ffi.dart';
import 'package:fpdart/fpdart.dart';
import 'package:phantom/gen/singbox_generated_bindings.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/singbox/service/singbox_service.dart';
import 'package:phantom/singbox/service/singbox_directories.dart';
import 'package:path/path.dart' as p;
import 'package:rxdart/rxdart.dart';
import 'package:watcher/watcher.dart';

class FFISingboxService implements SingboxService {
  static final SingboxNativeLibrary _box = _gen();

  late final ValueStream<SingboxStatus> _status;
  late final ReceivePort _statusReceiver;
  Stream<SingboxStats>? _serviceStatsStream;
  Stream<List<SingboxOutboundGroup>>? _outboundsStream;

  FFISingboxService();

  static SingboxNativeLibrary _gen() {
    final String libraryName = _getLibraryName();
    final String fullPath = _getFullPath(libraryName);
    print('[libcore full path]: $fullPath');
    final DynamicLibrary lib = DynamicLibrary.open(fullPath);
    return SingboxNativeLibrary(lib);
  }

  static String _getLibraryName() {
    if (Platform.isWindows) return "libcore.dll";
    if (Platform.isMacOS) return "libcore.dylib";
    return "libcore.so";
  }

  static String _getFullPath(String libraryName) {
    String basePath =
        Platform.environment.containsKey('FLUTTER_TEST') ? "libcore" : "";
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
  }

  @override
  TaskEither<String, Unit> setup(
    bool debug,
  ) {
    final port = _statusReceiver.sendPort.nativePort;
    return TaskEither(
      () => CombineWorker().execute(
        () async {
          final directories = await AppDirectories().getDirectories();
          final err = _box
              .setup(
                directories.baseDir.path.toNativeUtf8().cast(),
                directories.workingDir.path.toNativeUtf8().cast(),
                directories.tempDir.path.toNativeUtf8().cast(),
                port,
                debug ? 1 : 0,
              )
              .cast<Utf8>()
              .toDartString();
          if (err.isNotEmpty) {
            return left(err);
          }
          return right(unit);
        },
      ),
    );
  }

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit,
  ) {
    return TaskEither(
      () => CombineWorker().execute(
        () {
          final err = _box
              .start(
                config.toNativeUtf8().cast(),
                disableMemoryLimit ? 1 : 0,
              )
              .cast<Utf8>()
              .toDartString();
          if (err.isNotEmpty) {
            return left(err);
          }
          return right(unit);
        },
      ),
    );
  }

  @override
  TaskEither<String, Unit> stop() {
    return TaskEither(
      () => CombineWorker().execute(
        () {
          final err = _box.stop().cast<Utf8>().toDartString();
          if (err.isNotEmpty) {
            return left(err);
          }
          return right(unit);
        },
      ),
    );
  }

  @override
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  ) {
    return TaskEither(
      () => CombineWorker().execute(
        () {
          final err = _box
              .restart(
                config.toNativeUtf8().cast(),
                disableMemoryLimit ? 1 : 0,
              )
              .cast<Utf8>()
              .toDartString();
          if (err.isNotEmpty) {
            return left(err);
          }
          return right(unit);
        },
      ),
    );
  }

  @override
  TaskEither<String, Unit> resetTunnel() {
    throw UnimplementedError(
      "reset tunnel function unavailable on platform",
    );
  }

  @override
  Stream<SingboxStatus> watchStatus() => _status;

  @override
  Stream<SingboxStats> watchStats() {
    if (_serviceStatsStream != null) return _serviceStatsStream!;
    final receiver = ReceivePort('stats');
    final statusStream = receiver.asBroadcastStream(
      onCancel: (_) {
        final err = _box.stopCommandClient(1).cast<Utf8>().toDartString();
        if (err.isNotEmpty) {}
        receiver.close();
        _serviceStatsStream = null;
      },
    ).map(
      (event) {
        if (event case String _) {
          if (event.startsWith('error:')) {
            throw event.replaceFirst('error:', "");
          }
          return SingboxStats.fromJson(
            jsonDecode(event) as Map<String, dynamic>,
          );
        }
        throw "invalid type";
      },
    );

    final err = _box
        .startCommandClient(1, receiver.sendPort.nativePort)
        .cast<Utf8>()
        .toDartString();
    if (err.isNotEmpty) {
      throw err;
    }

    return _serviceStatsStream = statusStream;
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() {
    if (_outboundsStream != null) return _outboundsStream!;
    final receiver = ReceivePort('groups');
    final outboundsStream = receiver.asBroadcastStream(
      onCancel: (_) {
        receiver.close();
        _outboundsStream = null;
        final err = _box.stopCommandClient(5).cast<Utf8>().toDartString();
        if (err.isNotEmpty) {}
      },
    ).map(
      (event) {
        if (event case String _) {
          if (event.startsWith('error:')) {
            throw event.replaceFirst('error:', "");
          }

          return (jsonDecode(event) as List).map((e) {
            return SingboxOutboundGroup.fromJson(e as Map<String, dynamic>);
          }).toList();
        }
        throw "invalid type";
      },
    );

    try {
      final err = _box
          .startCommandClient(5, receiver.sendPort.nativePort)
          .cast<Utf8>()
          .toDartString();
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
    final outboundsStream = receiver.asBroadcastStream(
      onCancel: (_) {
        receiver.close();
        final err = _box.stopCommandClient(16).cast<Utf8>().toDartString();
        if (err.isNotEmpty) {}
      },
    ).map(
      (event) {
        if (event case String _) {
          if (event.startsWith('error:')) {
            throw event.replaceFirst('error:', "");
          }

          return (jsonDecode(event) as List).map((e) {
            return SingboxOutboundGroup.fromJson(e as Map<String, dynamic>);
          }).toList();
        }
        throw "invalid type";
      },
    );

    try {
      final err = _box
          .startCommandClient(16, receiver.sendPort.nativePort)
          .cast<Utf8>()
          .toDartString();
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
    return TaskEither(
      () => CombineWorker().execute(
        () {
          final err = _box
              .selectOutbound(
                groupTag.toNativeUtf8().cast(),
                outboundTag.toNativeUtf8().cast(),
              )
              .cast<Utf8>()
              .toDartString();
          if (err.isNotEmpty) {
            return left(err);
          }
          return right(unit);
        },
      ),
    );
  }

  @override
  TaskEither<String, Unit> urlTest(String groupTag) {
    return TaskEither(
      () => CombineWorker().execute(
        () {
          final err = _box
              .urlTest(groupTag.toNativeUtf8().cast())
              .cast<Utf8>()
              .toDartString();
          if (err.isNotEmpty) {
            return left(err);
          }
          return right(unit);
        },
      ),
    );
  }

  final _logBuffer = <String>[];
  int _logFilePosition = 0;

  @override
  Stream<List<String>> watchLogs(String path) async* {
    // yield await _readLogFile(File(path));
    // yield* Watcher(path, pollingDelay: const Duration(seconds: 1))
    //     .events
    //     .asyncMap((event) async {
    //   if (event.type == ChangeType.MODIFY) {
    //     await _readLogFile(File(path));
    //   }
    //   return _logBuffer;
    // });
  }

  @override
  TaskEither<String, Unit> clearLogs() {
    return TaskEither(
      () => CombineWorker().execute(
        () {
          _logBuffer.clear();
          return right(unit);
        },
      ),
    );
  }

  Future<List<String>> _readLogFile(File file) async {
    return [];
    // if (_logFilePosition == 0 && file.lengthSync() == 0) return [];
    // final content =
    //     await file.openRead(_logFilePosition).transform(utf8.decoder).join();
    // _logFilePosition = file.lengthSync();
    // final lines = const LineSplitter().convert(content);
    // if (lines.length > 300) {
    //   lines.removeRange(0, lines.length - 300);
    // }
    // for (final line in lines) {
    //   _logBuffer.add(line);
    //   if (_logBuffer.length > 300) {
    //     _logBuffer.removeAt(0);
    //   }
    // }
    // return _logBuffer;
  }
}
