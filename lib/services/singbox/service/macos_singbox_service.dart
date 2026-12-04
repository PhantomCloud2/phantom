import 'dart:async';
import 'dart:convert';
import 'package:fpdart/fpdart.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/ffi_singbox_service.dart';
import 'package:phantom/services/singbox/service/macos_helper_client.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:rxdart/rxdart.dart';

enum _MacosBackend { none, local, helper }

/// macOS 端 SingboxService 调度器：
/// - 默认（mixed）模式在当前普通用户进程内懒加载 FFISingboxService，无需提权；
/// - 虚拟网卡（tun）模式在连接时自动校验/安装并通过 LaunchDaemon 特权 Helper 启用 TUN。
class MacosSingboxService implements SingboxService {
  SingboxService? _local;
  final SingboxService Function() _localFactory;
  final MacosHelperClient _helper;

  final StreamController<SingboxStatus> _statusController =
      StreamController<SingboxStatus>.broadcast();
  late final ValueStream<SingboxStatus> _status;

  StreamSubscription<SingboxStatus>? _localStatusSub;
  StreamSubscription<String>? _helperStatusSub;

  _MacosBackend _activeBackend = _MacosBackend.none;
  bool _debug = false;
  bool _localInitialized = false;
  bool _localSetupDone = false;
  Future<SingboxService>? _localInitFuture;

  final Map<String, int> _helperChannelCounts = {};
  Future<void> _channelSyncChain = Future.value();

  MacosSingboxService({
    AppBrandConfig? brand,
    SingboxService? localService,
    SingboxService Function()? localServiceFactory,
    MacosHelperClient? helperClient,
  }) : _local = localService,
       _localFactory = localServiceFactory ?? FFISingboxService.new,
       _helper =
           helperClient ??
           MacosHelperClient(
             paths: MacosHelperPaths.forBrand(brand ?? BrandConfig.current),
           );

  static bool isTunConfig(String config) {
    try {
      final decoded = jsonDecode(config);
      if (decoded is Map<String, dynamic>) {
        final inbounds = decoded['inbounds'];
        if (inbounds is List) {
          return inbounds.any(
            (inbound) => inbound is Map && inbound['type'] == 'tun',
          );
        }
      }
    } catch (_) {}
    return false;
  }

  Future<SingboxService> _ensureLocalInitialized() {
    final existing = _local;
    if (existing != null && _localInitialized) {
      return Future.value(existing);
    }
    return _localInitFuture ??= () async {
      final local = _local ??= _localFactory();
      if (!_localInitialized) {
        await local.init();
        _localInitialized = true;
        _localStatusSub = local.watchStatus().listen((status) {
          if (_activeBackend == _MacosBackend.local &&
              !_statusController.isClosed) {
            _statusController.add(status);
          }
        });
      }
      return local;
    }().whenComplete(() => _localInitFuture = null);
  }

  SingboxService _peekOrCreateLocal() => _local ??= _localFactory();

  @override
  Future<void> init() async {
    _status = ValueConnectableStream.seeded(
      _statusController.stream,
      const SingboxStopped(),
    ).autoConnect();

    _helperStatusSub = _helper.statusStream.listen((raw) {
      if (_activeBackend == _MacosBackend.helper &&
          !_statusController.isClosed) {
        try {
          _statusController.add(SingboxStatus.fromEvent(jsonDecode(raw)));
        } catch (_) {}
      }
    });
  }

  @override
  TaskEither<String, Unit> setup(bool debug) {
    if (_debug != debug) {
      _debug = debug;
      _localSetupDone = false;
    }
    return TaskEither.right(unit);
  }

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) {
    if (isTunConfig(config)) {
      return _startHelper(config, disableMemoryLimit);
    }
    return _startLocal(config, name, disableMemoryLimit, options);
  }

  TaskEither<String, Unit> _startHelper(
    String config,
    bool disableMemoryLimit,
  ) {
    return TaskEither(() async {
      if (_activeBackend == _MacosBackend.local && _local != null) {
        await _local!.stop().run();
      }
      _activeBackend = _MacosBackend.helper;
      try {
        await _helper.ensureReady();
        await _helper.setup(_debug);
        await _helper.start(config, disableMemoryLimit);
        return right(unit);
      } catch (e) {
        _activeBackend = _MacosBackend.none;
        _helperChannelCounts.clear();
        await _helper.disconnect().catchError((_) {});
        return left(e.toString());
      }
    });
  }

  TaskEither<String, Unit> _startLocal(
    String config,
    String name,
    bool disableMemoryLimit,
    Map<String, dynamic>? options,
  ) {
    return TaskEither(() async {
      if (_activeBackend == _MacosBackend.helper || _helper.isConnected) {
        _helperChannelCounts.clear();
        await _helper.stop().catchError((_) {});
      }
      _activeBackend = _MacosBackend.local;
      final local = await _ensureLocalInitialized();
      if (!_localSetupDone) {
        final setupRes = await local.setup(_debug).run();
        if (setupRes.isLeft()) {
          _activeBackend = _MacosBackend.none;
          return setupRes;
        }
        _localSetupDone = true;
      }
      final res = await local
          .start(config, name, disableMemoryLimit, options)
          .run();
      if (res.isLeft()) {
        _activeBackend = _MacosBackend.none;
      }
      return res;
    });
  }

  @override
  TaskEither<String, Unit> stop() {
    return TaskEither(() async {
      final backend = _activeBackend;
      if (backend == _MacosBackend.helper) {
        try {
          _helperChannelCounts.clear();
          await _helper.stop();
          _activeBackend = _MacosBackend.none;
          if (!_statusController.isClosed) {
            _statusController.add(const SingboxStopped());
          }
          return right(unit);
        } catch (e) {
          _activeBackend = _MacosBackend.none;
          return left(e.toString());
        }
      }
      if (backend == _MacosBackend.local && _local != null) {
        final res = await _local!.stop().run();
        if (res.isRight()) {
          _activeBackend = _MacosBackend.none;
        }
        return res;
      }
      return right(unit);
    });
  }

  @override
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  ) {
    final wantsTun = isTunConfig(config);
    if (_activeBackend == _MacosBackend.helper && !wantsTun) {
      return _startLocal(config, name, disableMemoryLimit, null);
    }
    if (_activeBackend != _MacosBackend.helper && wantsTun) {
      return _startHelper(config, disableMemoryLimit);
    }
    if (_activeBackend == _MacosBackend.helper) {
      return TaskEither(() async {
        try {
          await _helper.restart(config, disableMemoryLimit);
          return right(unit);
        } catch (e) {
          _activeBackend = _MacosBackend.none;
          _helperChannelCounts.clear();
          await _helper.disconnect().catchError((_) {});
          if (!_statusController.isClosed) {
            _statusController.add(
              SingboxStopped(
                alert: SingboxAlert.startService,
                message: e.toString(),
              ),
            );
          }
          return left(e.toString());
        }
      });
    }
    return TaskEither(() async {
      final local = await _ensureLocalInitialized();
      return local.restart(config, name, disableMemoryLimit).run();
    });
  }

  @override
  TaskEither<String, Unit> resetTunnel() =>
      _peekOrCreateLocal().resetTunnel();

  @override
  Stream<SingboxStatus> watchStatus() => _status;

  @override
  Stream<SingboxStats> watchStats() {
    if (_activeBackend == _MacosBackend.helper) {
      return _watchHelperChannel<SingboxStats>(
        channel: 'stats',
        source: _helper.statsStream,
        decode: (raw) =>
            SingboxStats.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
    }
    return _peekOrCreateLocal().watchStats();
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() {
    if (_activeBackend == _MacosBackend.helper) {
      return _watchHelperChannel<List<SingboxOutboundGroup>>(
        channel: 'groups',
        source: _helper.groupsStream,
        decode: _decodeGroups,
      );
    }
    return _peekOrCreateLocal().watchGroups();
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() {
    if (_activeBackend == _MacosBackend.helper) {
      return _watchHelperChannel<List<SingboxOutboundGroup>>(
        channel: 'activeGroups',
        source: _helper.activeGroupsStream,
        decode: _decodeGroups,
      );
    }
    return _peekOrCreateLocal().watchActiveGroups();
  }

  static List<SingboxOutboundGroup> _decodeGroups(String raw) {
    return (jsonDecode(raw) as List)
        .map((e) => SingboxOutboundGroup.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _enqueueChannelSync(Future<void> Function() action) {
    final next = _channelSyncChain.then((_) => action());
    _channelSyncChain = next.catchError((_) {});
    return next;
  }

  Stream<T> _watchHelperChannel<T>({
    required String channel,
    required Stream<String> source,
    required T Function(String raw) decode,
  }) {
    late StreamController<T> controller;
    StreamSubscription<String>? sub;
    controller = StreamController<T>.broadcast(
      onListen: () {
        sub = source.listen(
          (raw) {
            if (raw.startsWith('error:')) {
              controller.addError(raw.replaceFirst('error:', ''));
              return;
            }
            try {
              controller.add(decode(raw));
            } catch (e, st) {
              controller.addError(e, st);
            }
          },
          onError: controller.addError,
        );
        final nextCount = (_helperChannelCounts[channel] ?? 0) + 1;
        _helperChannelCounts[channel] = nextCount;
        if (nextCount == 1) {
          unawaited(
            _enqueueChannelSync(() async {
              if (_activeBackend == _MacosBackend.helper &&
                  (_helperChannelCounts[channel] ?? 0) > 0) {
                await _helper.subscribe(channel);
              }
            }).catchError((Object e) {
              if (!controller.isClosed) controller.addError(e);
            }),
          );
        }
      },
      onCancel: () {
        final prevCount = _helperChannelCounts[channel] ?? 0;
        final nextCount = prevCount > 0 ? prevCount - 1 : 0;
        if (nextCount == 0) {
          _helperChannelCounts.remove(channel);
        } else {
          _helperChannelCounts[channel] = nextCount;
        }
        if (prevCount > 0 && nextCount == 0) {
          unawaited(
            _enqueueChannelSync(() => _helper.unsubscribe(channel))
                .catchError((_) {}),
          );
        }
        final activeSub = sub;
        sub = null;
        if (activeSub != null) {
          unawaited(activeSub.cancel());
        }
      },
    );
    return controller.stream;
  }

  @override
  TaskEither<String, Unit> selectOutbound(String groupTag, String outboundTag) {
    if (_activeBackend == _MacosBackend.helper) {
      return TaskEither(() async {
        try {
          await _helper.selectOutbound(groupTag, outboundTag);
          return right(unit);
        } catch (e) {
          return left(e.toString());
        }
      });
    }
    return _peekOrCreateLocal().selectOutbound(groupTag, outboundTag);
  }

  @override
  TaskEither<String, Unit> urlTest(String groupTag) {
    if (_activeBackend == _MacosBackend.helper) {
      return TaskEither(() async {
        try {
          await _helper.urlTest(groupTag);
          return right(unit);
        } catch (e) {
          return left(e.toString());
        }
      });
    }
    return _peekOrCreateLocal().urlTest(groupTag);
  }

  @override
  Stream<List<String>> watchLogs(String path) =>
      _peekOrCreateLocal().watchLogs(path);

  @override
  TaskEither<String, Unit> clearLogs() => _peekOrCreateLocal().clearLogs();

  Future<void> dispose() async {
    await _localStatusSub?.cancel();
    await _helperStatusSub?.cancel();
    await _helper.dispose();
    await _statusController.close();
  }
}
