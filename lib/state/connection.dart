import 'dart:async';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/connection_config.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';

class ConnectionAccess {
  final bool loggedIn, offline, validSubscription, trafficExhausted;
  final String subscriptionUrl;
  const ConnectionAccess({
    required this.loggedIn,
    required this.offline,
    required this.validSubscription,
    required this.trafficExhausted,
    required this.subscriptionUrl,
  });
}

class ConnectionSnapshot {
  final SingboxStatus status;
  final List<SingboxOutboundGroup> groups;
  final OperationException? failure;
  final bool restarting;
  ConnectionSnapshot({
    this.status = const SingboxStatus.stopped(),
    List<SingboxOutboundGroup> groups = const [],
    this.failure,
    this.restarting = false,
  }) : groups = List.unmodifiable(
         groups.map(
           (group) => group.copyWith(items: List.unmodifiable(group.items)),
         ),
       );
}

typedef SingboxState = ConnectionController;

class ConnectionController extends StateController<ConnectionSnapshot> {
  final SingboxService service;
  final UserService subscriptions;
  final Preferences preferences;
  final ConnectionAccess Function() access;
  final String os;
  final Future<bool> Function(int) portInUse;
  StreamSubscription<SingboxStatus>? _statusSubscription;
  StreamSubscription<List<SingboxOutboundGroup>>? _groupsSubscription;
  Future<void>? _initialization, _starting, _stopping;
  int _generation = 0;
  bool _nativeStarted = false;
  ConnectionController({
    required this.service,
    required this.subscriptions,
    required this.preferences,
    required this.access,
    required this.os,
    required this.portInUse,
  }) : super(ConnectionSnapshot());

  SingboxStatus get status => state.status;
  bool get cd => status == const SingboxStatus.starting();
  bool get isRestarting => state.restarting;
  List<SingboxOutboundGroup> get groups => state.groups;
  String get selected => groups.isEmpty ? '' : groups.first.selected ?? '';
  int get nodeDelay {
    for (final group in groups) {
      for (final item in group.items) {
        if (item.tag == selected) return item.urlTestDelay;
      }
    }
    return 0;
  }

  List<SingboxOutboundGroupItem> get sortedOutboundItems {
    final items = groups
        .where((g) => g.type != ProxyType.urltest)
        .expand((g) => g.items)
        .toList();
    items.sort((a, b) {
      if (a.isAutoSelect != b.isAutoSelect) return a.isAutoSelect ? -1 : 1;
      final aTimeout = a.urlTestDelay == 0 || a.urlTestDelay > 5000;
      final bTimeout = b.urlTestDelay == 0 || b.urlTestDelay > 5000;
      if (aTimeout != bTimeout) return aTimeout ? 1 : -1;
      return a.urlTestDelay.compareTo(b.urlTestDelay);
    });
    return List.unmodifiable(items);
  }

  Stream<SingboxStats> get statsStream => service.watchStats();
  Stream<SingboxStats> watchStats() => statsStream;
  Future<void> initService() =>
      _initialization ??= _initialize().catchError((Object error) {
        _initialization = null;
        _set(
          status: const SingboxStatus.stopped(),
          failure: OperationException(
            FailureKind.connectionFailed,
            originalError: error,
          ),
        );
        throw error;
      });
  Future<void> _initialize() async {
    await service.init();
    if (isDisposed) return;
    _statusSubscription = service.watchStatus().listen((value) {
      if (status == const SingboxStatus.starting() &&
          value is SingboxStopped &&
          value.alert == null) {
        return;
      }
      if (value is SingboxStarted) _nativeStarted = true;
      if (value is SingboxStopped) _nativeStarted = false;
      _set(
        status: value,
        failure: value is SingboxStopped && value.alert != null
            ? OperationException(
                FailureKind.connectionFailed,
                message: value.message ?? '',
                parameters: {'alert': value.alert!.name},
              )
            : null,
      );
    });
  }

  void _set({
    SingboxStatus? status,
    List<SingboxOutboundGroup>? groups,
    OperationException? failure,
    bool? restarting,
    bool clearFailure = false,
  }) {
    state = ConnectionSnapshot(
      status: status ?? state.status,
      groups: groups ?? state.groups,
      failure: clearFailure ? null : failure ?? state.failure,
      restarting: restarting ?? state.restarting,
    );
  }

  bool _current(int generation) => !isDisposed && generation == _generation;

  Future<void> toggleService() async {
    if (status == const SingboxStatus.stopping() || isRestarting) return;
    if (status == const SingboxStatus.started() ||
        status == const SingboxStatus.starting()) {
      await stop();
    } else {
      await connect();
    }
  }

  Future<void> connect() {
    if (_starting != null) return _starting!;
    if (_stopping != null || status == const SingboxStatus.started()) {
      return Future.value();
    }
    final generation = ++_generation;
    _set(status: const SingboxStatus.starting(), clearFailure: true);
    return _starting = _start(generation).whenComplete(() => _starting = null);
  }

  void _checkAccess(ConnectionAccess value) {
    if (value.offline) return;
    if (!value.loggedIn) {
      throw const OperationException(FailureKind.loginRequired);
    }
    if (!value.validSubscription) {
      throw const OperationException(FailureKind.noSubscription);
    }
    if (value.trafficExhausted) {
      throw const OperationException(FailureKind.trafficExhausted);
    }
  }

  Future<void> _start(int generation) async {
    try {
      final context = access();
      _checkAccess(context);
      final settings = ConnectionSettings.read(preferences);
      if (os != 'android' &&
          os != 'ios' &&
          await portInUse(settings.listenPort)) {
        throw OperationException(
          FailureKind.portInUse,
          parameters: {'port': settings.listenPort},
        );
      }
      if (!_current(generation)) return;
      await initService();
      if (!_current(generation)) return;
      final setup = await service.setup(true).run();
      setup.fold(
        (error) => throw OperationException(
          FailureKind.connectionFailed,
          message: error,
        ),
        (_) {},
      );
      if (!_current(generation)) return;
      final token = preferences.read('token', '');
      final cache = OfflineSubscriptionCache(preferences);
      final Map<String, dynamic> config;
      String? raw;
      if (context.offline) {
        raw = cache.read(token);
        if (raw == null) {
          throw const OperationException(FailureKind.offlineConfigMissing);
        }
        final decoded = UserService.decryptSubConfig(raw);
        if (decoded == null) {
          await cache.clear();
          throw const OperationException(FailureKind.offlineConfigBroken);
        }
        config = decoded;
      } else {
        final result = await subscriptions.getSubConfigWithRaw(
          context.subscriptionUrl,
        );
        raw = result.raw;
        config = result.config;
      }
      if (!_current(generation)) return;
      final result = await service
          .start(
            patchConnectionConfig(config, settings, os),
            BrandConfig.appName,
            false,
          )
          .run();
      result.fold(
        (error) => throw OperationException(
          error.contains('permission') ||
                  error.contains('denied') ||
                  error.contains('proc')
              ? FailureKind.permissionDenied
              : FailureKind.connectionFailed,
          message: error,
        ),
        (_) {
          _nativeStarted = true;
        },
      );
      if (!_current(generation)) {
        // A concurrent stop owns cleanup after this start settles.
        if (_stopping == null) {
          await service.stop().run();
          _nativeStarted = false;
        }
        return;
      }
      _set(status: const SingboxStatus.started());
      await _groupsSubscription?.cancel();
      if (!_current(generation)) return;
      _groupsSubscription = service.watchGroups().listen(
        (value) => _set(groups: value),
      );
      if (!context.offline) {
        await cache.save(raw, token);
        if (!_current(generation) || preferences.read('token', '') != token) {
          await cache.clear();
        }
      }
    } catch (error) {
      if (!_current(generation)) return;
      if (_nativeStarted) {
        final stopped = await service.stop().run();
        stopped.fold((_) {}, (_) => _nativeStarted = false);
      }
      _set(
        status: _nativeStarted
            ? const SingboxStatus.started()
            : const SingboxStatus.stopped(),
        failure: error is OperationException
            ? error
            : OperationException(
                FailureKind.connectionFailed,
                originalError: error,
              ),
      );
    }
  }

  Future<void> stop() {
    ++_generation;
    if (_stopping != null) return _stopping!;
    final starting = _starting;
    _set(status: const SingboxStatus.stopping());
    return _stopping = _stop(starting).whenComplete(() => _stopping = null);
  }

  Future<void> _stop(Future<void>? starting) async {
    try {
      await _groupsSubscription?.cancel();
      _groupsSubscription = null;
      // Wait for any in-flight start to observe cancellation before final stop.
      await starting;
      await _initialization;
      if (_nativeStarted) {
        final result = await service.stop().run();
        result.fold(
          (error) => throw OperationException(
            FailureKind.connectionFailed,
            message: error,
          ),
          (_) => _nativeStarted = false,
        );
      }
      _set(
        status: const SingboxStatus.stopped(),
        groups: [],
        clearFailure: true,
      );
    } catch (error) {
      _set(
        status: _nativeStarted
            ? const SingboxStatus.started()
            : const SingboxStatus.stopped(),
        failure: error is OperationException
            ? error
            : OperationException(
                FailureKind.connectionFailed,
                originalError: error,
              ),
      );
      rethrow;
    }
  }

  Future<void> restartIfRunning() async {
    final startingGeneration = _generation;
    final starting = _starting;
    if (starting != null) {
      await starting;
      if (!_current(startingGeneration)) return;
      if (state.failure != null) throw state.failure!;
    }
    if (isRestarting || status != const SingboxStatus.started()) return;
    _set(restarting: true);
    try {
      final stopping = stop();
      final restartGeneration = _generation;
      await stopping;
      // An explicit stop/logout supersedes this pending restart.
      if (!_current(restartGeneration)) return;
      await connect();
      if (state.failure != null) throw state.failure!;
    } finally {
      state = ConnectionSnapshot(
        status: state.status,
        groups: state.groups,
        failure: state.failure,
      );
    }
  }

  Future<void> selectOutbound(String groupTag, String outboundTag) async {
    final result = await service.selectOutbound(groupTag, outboundTag).run();
    result.fold(
      (error) => throw OperationException(
        FailureKind.connectionFailed,
        message: error,
      ),
      (_) {},
    );
  }

  Future<void> selectNode(String outboundTag) async {
    for (final group in groups.where((g) => g.type != ProxyType.urltest)) {
      if (group.items.any((i) => i.tag == outboundTag)) {
        return selectOutbound(group.tag, outboundTag);
      }
    }
    throw const OperationException(FailureKind.invalidInput);
  }

  @override
  void dispose() {
    ++_generation;
    _statusSubscription?.cancel();
    _groupsSubscription?.cancel();
    super.dispose();
  }
}
