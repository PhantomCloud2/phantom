import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/connection_config.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/services/apis/device.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/services/system_proxy_bypass.dart';
import 'package:phantom/utils/index.dart';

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
  static const String desktopAutoConnectKey = 'desktop_auto_connect_on_launch';
  static const List<Duration> defaultWindowsTunRetryDelays = [
    Duration(milliseconds: 800),
    Duration(milliseconds: 1500),
    Duration(milliseconds: 2500),
    Duration(milliseconds: 3500),
  ];

  final SingboxService service;
  final UserService subscriptions;
  final Preferences preferences;
  final ConnectionAccess Function() access;
  final String os;
  final Future<bool> Function(int) portInUse;
  final DeviceService? deviceService;
  final CommonConfig? Function()? getCommonConfig;
  final String Function()? getBackendUrl;
  final SystemProxyBypassService? systemProxyBypass;
  final List<Duration> windowsTunRetryDelays;
  StreamSubscription<SingboxStatus>? _statusSubscription;
  StreamSubscription<List<SingboxOutboundGroup>>? _groupsSubscription;
  Future<void>? _initialization, _starting, _stopping;
  Completer<void>? _retryWaitCompleter;
  Timer? _retryWaitTimer;
  int _generation = 0;
  bool _nativeStarted = false;
  int? _activeMixedProxyPort;
  Map<String, dynamic>? _activeBaseConfig;
  bool _suppressTransientStop = false;
  bool _suppressTransientReload = false;
  bool _awaitingReloadStarted = false;
  bool _desktopAutoConnectRestored = false;
  Timer? _reloadSuppressTimer;
  Map<String, String>? _pendingSelectionsToRestore;
  Timer? _heartbeatTimer;
  CancelToken? _heartbeatCancelToken;
  String? _currentMachineId;
  String? _currentDeviceToken;
  ConnectionController({
    required this.service,
    required this.subscriptions,
    required this.preferences,
    required this.access,
    required this.os,
    required this.portInUse,
    this.deviceService,
    this.getCommonConfig,
    this.getBackendUrl,
    this.systemProxyBypass,
    this.windowsTunRetryDelays = defaultWindowsTunRetryDelays,
  }) : super(ConnectionSnapshot());

  SingboxStatus get status => state.status;
  bool get cd => status == const SingboxStatus.starting();
  bool get isRestarting => state.restarting;
  bool get _isDesktop => os != 'android' && os != 'ios';
  int? get activeMixedProxyPort =>
      status == const SingboxStatus.started() ? _activeMixedProxyPort : null;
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
      final aTimeout = isDelayTimeout(a.urlTestDelay);
      final bTimeout = isDelayTimeout(b.urlTestDelay);
      if (aTimeout != bTimeout) return aTimeout ? 1 : -1;
      return a.urlTestDelay.compareTo(b.urlTestDelay);
    });
    return List.unmodifiable(items);
  }

  Stream<SingboxStats> get statsStream => service.watchStats();
  Stream<SingboxStats> watchStats() => statsStream;

  void _beginReloadSuppression() {
    _reloadSuppressTimer?.cancel();
    _suppressTransientStop = _isDesktop;
    _suppressTransientReload = true;
    _awaitingReloadStarted = os == 'android';
    _reloadSuppressTimer = Timer(const Duration(seconds: 5), () {
      _suppressTransientReload = false;
      _suppressTransientStop = false;
      _awaitingReloadStarted = false;
      _pendingSelectionsToRestore = null;
      _reloadSuppressTimer = null;
    });
  }

  void _endReloadSuppression() {
    _reloadSuppressTimer?.cancel();
    _reloadSuppressTimer = null;
    _suppressTransientReload = false;
    _suppressTransientStop = false;
    _awaitingReloadStarted = false;
  }

  void _captureSelectionsForReload() {
    final previousSelections = <String, String>{
      for (final group in groups)
        if (group.type != ProxyType.urltest &&
            group.selected != null &&
            group.selected!.isNotEmpty)
          group.tag: group.selected!,
    };
    _pendingSelectionsToRestore =
        previousSelections.isEmpty ? null : previousSelections;
  }

  bool _needsSelectionRestore(List<SingboxOutboundGroup> currentGroups) {
    final pending = _pendingSelectionsToRestore;
    if (pending == null) return false;
    for (final group in currentGroups) {
      if (group.type == ProxyType.urltest) continue;
      final desired = pending[group.tag];
      if (desired != null &&
          desired != group.selected &&
          group.items.any((item) => item.tag == desired)) {
        return true;
      }
    }
    return false;
  }

  void _restoreSelectionsIfNeeded(List<SingboxOutboundGroup> currentGroups) {
    if (isRestarting ||
        _awaitingReloadStarted ||
        _pendingSelectionsToRestore == null) {
      return;
    }
    final pending = _pendingSelectionsToRestore!;
    _pendingSelectionsToRestore = null;
    for (final group in currentGroups) {
      if (group.type == ProxyType.urltest) continue;
      final desired = pending[group.tag];
      if (desired != null &&
          desired != group.selected &&
          group.items.any((item) => item.tag == desired)) {
        unawaited(selectOutbound(group.tag, desired).catchError((_) {}));
      }
    }
  }

  void _startGroupsSubscription() {
    if (_groupsSubscription != null) return;
    _groupsSubscription = service.watchGroups().listen(
      (value) {
        if (value.isNotEmpty) {
          _set(groups: value);
          _restoreSelectionsIfNeeded(value);
        }
      },
      onError: (Object error) {
        _stopGroupsSubscription();
      },
      onDone: () => _stopGroupsSubscription(),
    );
  }

  void _stopGroupsSubscription() {
    _groupsSubscription?.cancel();
    _groupsSubscription = null;
  }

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
      if (_suppressTransientReload) {
        if (value is SingboxStopping || value is SingboxStarting) {
          return;
        }
        if (value is SingboxStopped &&
            value.alert == null &&
            _suppressTransientStop) {
          _suppressTransientStop = false;
          return;
        }
      }
      if (value is SingboxStopped && value.alert == null) {
        if (status == const SingboxStatus.starting() || isRestarting) {
          return;
        }
      }
      if (value is SingboxStarted) {
        final wasAwaiting = _awaitingReloadStarted;
        _endReloadSuppression();
        _nativeStarted = true;
        if (_stopping == null) {
          unawaited(_setDesktopAutoConnect(true));
        }
        // 原生服务真正就绪后若仍未收到任何节点分组（例如 Android 首次连接时订阅早于
        // CommandServer 启动，导致原生侧 CommandClient 连接失败），重建订阅以重新拉取。
        if (state.groups.isEmpty) _stopGroupsSubscription();
        _startGroupsSubscription();
        if (wasAwaiting && !isRestarting && _needsSelectionRestore(state.groups)) {
          _restoreSelectionsIfNeeded(state.groups);
        }
      }
      // 仅当此前处于运行/过渡态时才清空节点（通知栏/快捷开关停止）；
      // 冷启动时 IPC 重连前的瞬时 Stopped 不应影响已有数据。
      final wasStopped = status == const SingboxStatus.stopped();
      if (value is SingboxStopped) {
        _endReloadSuppression();
        _pendingSelectionsToRestore = null;
        _nativeStarted = false;
        _activeMixedProxyPort = null;
        _activeBaseConfig = null;
        _stopGroupsSubscription();
        _cancelHeartbeat();
        if (!wasStopped && _stopping == null) {
          unawaited(_restoreSystemProxyBypass());
        }
        if (!wasStopped && _stopping == null && _currentMachineId != null) {
          final mid = _currentMachineId!;
          final token = _currentDeviceToken;
          _currentMachineId = null;
          _currentDeviceToken = null;
          if (_isDesktop) {
            deviceService?.disconnect(mid, token: token);
          }
        }
      }
      _set(
        status: value,
        groups: value is SingboxStopped && !wasStopped ? const [] : null,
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

  /// 检查启动任务是否已被中止；若已被中止且无并发 _stop 负责清理，则主动释放可能已占用的设备租约
  bool _aborted(int generation) {
    if (_current(generation)) return false;
    if (_stopping == null && _currentMachineId != null && deviceService != null) {
      final leasedId = _currentMachineId!;
      final leasedToken = _currentDeviceToken;
      _currentMachineId = null;
      _currentDeviceToken = null;
      deviceService!.disconnect(leasedId, token: leasedToken);
    }
    return true;
  }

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

  bool _canFallbackToCachedSubscription(Object error, String token) {
    if (token.isEmpty || preferences.read('token', '') != token) return false;
    if (error is AuthExpiredException) return false;
    if (error is OperationException && error.kind == FailureKind.cancelled) {
      return false;
    }
    return true;
  }

  bool _canFallbackAfterDeviceConnectFailure(Object error, String token) {
    if (!_canFallbackToCachedSubscription(error, token)) return false;
    if (error is OperationException) {
      if (error.originalError is DioException) {
        final statusCode =
            (error.originalError as DioException).response?.statusCode;
        if (statusCode != null && statusCode >= 400 && statusCode < 500) {
          return false;
        }
      } else if (error.kind == FailureKind.request &&
          error.message.trim().isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  Future<({Map<String, dynamic> config, String patchedConfig})?>
  _loadCachedSubscription(
    OfflineSubscriptionCache cache,
    String token,
    ConnectionSettings settings,
  ) async {
    final cachedRaw = cache.read(token);
    if (cachedRaw == null) return null;
    final decoded = UserService.decryptSubConfig(cachedRaw);
    if (decoded == null) {
      try {
        await cache.clear();
      } catch (_) {}
      return null;
    }
    try {
      final patched = patchConnectionConfig(decoded, settings, os);
      return (config: decoded, patchedConfig: patched);
    } on OperationException {
      try {
        await cache.clear();
      } catch (_) {}
      return null;
    }
  }

  Future<
    ({Map<String, dynamic> config, String patchedConfig, String? freshRaw})?
  >
  _resolveStartConfig({
    required int generation,
    required ConnectionAccess context,
    required OfflineSubscriptionCache cache,
    required String token,
    required ConnectionSettings settings,
    ({Map<String, dynamic> config, String patchedConfig})? prefetchedFallback,
  }) async {
    if (context.offline) {
      final raw = cache.read(token);
      if (raw == null) {
        throw const OperationException(FailureKind.offlineConfigMissing);
      }
      final decoded = UserService.decryptSubConfig(raw);
      if (decoded == null) {
        await cache.clear();
        throw const OperationException(FailureKind.offlineConfigBroken);
      }
      return (
        config: decoded,
        patchedConfig: patchConnectionConfig(decoded, settings, os),
        freshRaw: null,
      );
    }
    if (prefetchedFallback != null) {
      return (
        config: prefetchedFallback.config,
        patchedConfig: prefetchedFallback.patchedConfig,
        freshRaw: null,
      );
    }
    try {
      if (context.subscriptionUrl.trim().isEmpty) {
        throw const OperationException(FailureKind.invalidConfig);
      }
      final result = await subscriptions.getSubConfigWithRaw(
        context.subscriptionUrl,
      );
      if (_aborted(generation)) return null;
      return (
        config: result.config,
        patchedConfig: patchConnectionConfig(result.config, settings, os),
        freshRaw: result.raw,
      );
    } catch (error) {
      if (_aborted(generation)) return null;
      if (!_canFallbackToCachedSubscription(error, token)) rethrow;
      final cached = await _loadCachedSubscription(cache, token, settings);
      if (_aborted(generation)) return null;
      if (cached == null) rethrow;
      debugPrint('获取订阅配置失败，自动使用缓存的订阅配置连接: $error');
      return (
        config: cached.config,
        patchedConfig: cached.patchedConfig,
        freshRaw: null,
      );
    }
  }

  Future<void> _start(int generation) async {
    try {
      final context = access();
      _checkAccess(context);

      final commonConfig = getCommonConfig?.call();
      final isDeviceLimitEnabled = (commonConfig?.deviceLimitEnable ?? 0) == 1;
      // 下限 30 秒，与服务端 min:30 一致，防止异常配置导致高频心跳
      final heartbeatInterval = (commonConfig?.deviceHeartbeatInterval ?? 900)
          .clamp(30, 86400);

      final token = preferences.read('token', '');
      final cache = OfflineSubscriptionCache(preferences);
      final settings = ConnectionSettings.read(
        preferences,
        tunSupported: true,
      );

      ({Map<String, dynamic> config, String patchedConfig})?
      deviceFallbackConfig;
      if (isDeviceLimitEnabled && deviceService != null && !context.offline) {
        try {
          final machineId = await getOrGenerateMachineId();
          if (_aborted(generation)) return;
          await deviceService!.connect(machineId);
          // 仅在服务端登记成功后才记录，失败（含超额）时无租约可释放
          _currentMachineId = machineId;
          _currentDeviceToken = token;
          if (_aborted(generation)) return;
        } catch (error) {
          if (_aborted(generation)) return;
          if (!_canFallbackAfterDeviceConnectFailure(error, token)) rethrow;
          final cached = await _loadCachedSubscription(cache, token, settings);
          if (_aborted(generation)) return;
          if (cached == null) rethrow;
          debugPrint('设备连接鉴权失败，自动使用缓存的订阅配置连接: $error');
          deviceFallbackConfig = cached;
        }
      }

      if (_isDesktop && await portInUse(settings.listenPort)) {
        throw OperationException(
          FailureKind.portInUse,
          parameters: {'port': settings.listenPort},
        );
      }
      if (_aborted(generation)) return;
      await initService();
      if (_aborted(generation)) return;
      final setup = await service.setup(kDebugMode).run();
      setup.fold(
        (error) => throw OperationException(
          FailureKind.connectionFailed,
          message: error,
        ),
        (_) {},
      );
      if (_aborted(generation)) return;
      final resolved = await _resolveStartConfig(
        generation: generation,
        context: context,
        cache: cache,
        token: token,
        settings: settings,
        prefetchedFallback: deviceFallbackConfig,
      );
      if (resolved == null) return;
      _activeBaseConfig = resolved.config;

      final Map<String, dynamic>? nativeOptions;
      if (isDeviceLimitEnabled && _currentMachineId != null && !context.offline) {
        // backendUrl 本身已包含 /api/v1（与 Dio baseUrl 一致），此处不能重复拼接
        final backendUrl = (getBackendUrl?.call() ?? '').replaceAll(
          RegExp(r'/+$'),
          '',
        );
        nativeOptions = {
          'heartbeat_url': '$backendUrl/user/device/heartbeat',
          'heartbeat_token': preferences.read('token', ''),
          'heartbeat_machine_id': _currentMachineId,
          'heartbeat_interval': heartbeatInterval,
        };
      } else {
        nativeOptions = null;
      }

      final isWindowsTun = os == 'windows' && settings.proxyMode == 'tun';
      final startOutcome = await _startServiceWithWindowsTunRetry(
        generation: generation,
        patchedConfig: resolved.patchedConfig,
        nativeOptions: nativeOptions,
        isWindowsTun: isWindowsTun,
      );
      if (startOutcome.aborted) return;
      final startError = startOutcome.error;
      if (startError != null) {
        final isPermissionDenied =
            startError.contains('permission') ||
            startError.contains('denied') ||
            startError.contains('proc');
        throw OperationException(
          isPermissionDenied
              ? FailureKind.permissionDenied
              : FailureKind.connectionFailed,
          message: isPermissionDenied ? '' : startError,
        );
      }
      _nativeStarted = true;
      if (_aborted(generation)) {
        // A concurrent stop owns cleanup after this start settles.
        if (_stopping == null) {
          await _restoreSystemProxyBypass();
          await service.stop().run();
          _nativeStarted = false;
        }
        return;
      }
      final usesMixedSystemProxy = _isDesktop && settings.proxyMode != 'tun';
      if (usesMixedSystemProxy) {
        await _applySystemProxyBypass();
      }
      _activeMixedProxyPort = usesMixedSystemProxy ? settings.listenPort : null;
      _set(status: const SingboxStatus.started());
      if (_stopping == null && _current(generation)) {
        unawaited(_setDesktopAutoConnect(true));
      }
      if (_aborted(generation)) return;
      _startGroupsSubscription();
      if (!context.offline && resolved.freshRaw != null) {
        await cache.save(resolved.freshRaw!, token);
        if (_aborted(generation) || preferences.read('token', '') != token) {
          await cache.clear();
        }
      }
      if (isDeviceLimitEnabled && deviceService != null && _currentMachineId != null) {
        // 移动端（iOS / Android）已由底层原生 VPN 守护进程接管心跳，Flutter 端屏蔽定时器；桌面端由 Flutter 托盘定时器负责
        if (_isDesktop) {
          _startHeartbeatTimer(heartbeatInterval, _currentMachineId!);
        }
      }
    } catch (error) {
      _activeMixedProxyPort = null;
      _cancelHeartbeat();
      await _restoreSystemProxyBypass();
      // 启动中途失败（如订阅拉取失败）时释放已占用的设备租约
      final leasedId = _currentMachineId;
      final leasedToken = _currentDeviceToken;
      _currentMachineId = null;
      _currentDeviceToken = null;
      if (leasedId != null) {
        deviceService?.disconnect(leasedId, token: leasedToken);
      }
      if (!_current(generation)) return;
      if (_shouldClearAutoConnectOnFailure(error)) {
        unawaited(_setDesktopAutoConnect(false));
      }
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

  Future<void> stop({bool preserveAutoConnect = false}) {
    ++_generation;
    _cancelRetryWait();
    if (_stopping != null) {
      if (!preserveAutoConnect) {
        return _stopping!.whenComplete(() => _setDesktopAutoConnect(false));
      }
      return _stopping!;
    }
    final starting = _starting;
    _set(status: const SingboxStatus.stopping());
    return _stopping = _stop(
      starting,
      clearAutoConnect: !preserveAutoConnect,
    ).whenComplete(() => _stopping = null);
  }

  Future<void> _stop(
    Future<void>? starting, {
    required bool clearAutoConnect,
  }) async {
    _activeMixedProxyPort = null;
    _activeBaseConfig = null;
    _pendingSelectionsToRestore = null;
    _endReloadSuppression();
    try {
      if (clearAutoConnect) {
        await _setDesktopAutoConnect(false);
      }
      _stopGroupsSubscription();
      _cancelHeartbeat();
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
      await _restoreSystemProxyBypass();
      if (_currentMachineId != null && deviceService != null) {
        final mid = _currentMachineId!;
        final token = _currentDeviceToken;
        _currentMachineId = null;
        _currentDeviceToken = null;
        // 移动端（iOS / Android）在本地隧道关闭时已由底层原生守护进程负责发送释放请求；
        // 桌面端或原生尚未启动时，由 Flutter 负责保证托盘退出 exit(0) 及重连不丢失/不竞态
        if (_isDesktop || !_nativeStarted) {
          await deviceService!.disconnect(mid, token: token);
        }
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

  Future<bool> _awaitRunningReady() async {
    final startingGeneration = _generation;
    final starting = _starting;
    if (starting != null) {
      await starting;
      if (!_current(startingGeneration)) return false;
      if (state.failure != null) throw state.failure!;
    }
    return !isRestarting && status == const SingboxStatus.started();
  }

  Map<String, dynamic>? _resolveBaseConfig() {
    if (_activeBaseConfig != null) return _activeBaseConfig;
    final token = preferences.read('token', '');
    final raw = OfflineSubscriptionCache(preferences).read(token);
    if (raw == null) return null;
    final decoded = UserService.decryptSubConfig(raw);
    if (decoded != null) {
      _activeBaseConfig = decoded;
    }
    return decoded;
  }

  Future<void> reloadConfigIfRunning({Map<String, dynamic>? baseConfig}) async {
    if (!await _awaitRunningReady()) return;
    final targetBaseConfig = baseConfig ?? _resolveBaseConfig();
    if (targetBaseConfig == null) {
      return restartIfRunning();
    }
    final settings = ConnectionSettings.read(
      preferences,
      tunSupported: true,
    );
    final patchedConfig = patchConnectionConfig(targetBaseConfig, settings, os);
    _captureSelectionsForReload();
    _beginReloadSuppression();
    _set(restarting: true);
    try {
      final result = await service
          .restart(patchedConfig, BrandConfig.appName, false)
          .run();
      result.fold(
        (error) {
          _endReloadSuppression();
          _pendingSelectionsToRestore = null;
          throw OperationException(
            FailureKind.connectionFailed,
            message: error,
          );
        },
        (_) {},
      );
      _activeBaseConfig = targetBaseConfig;
      final usesMixedSystemProxy = _isDesktop && settings.proxyMode != 'tun';
      if (usesMixedSystemProxy) {
        await _applySystemProxyBypass();
      } else {
        await _restoreSystemProxyBypass();
      }
      _activeMixedProxyPort = usesMixedSystemProxy ? settings.listenPort : null;
      _set(restarting: false);
      if (_isDesktop) {
        _stopGroupsSubscription();
        _startGroupsSubscription();
      } else if (!_awaitingReloadStarted &&
          _needsSelectionRestore(state.groups)) {
        _restoreSelectionsIfNeeded(state.groups);
      }
    } catch (_) {
      _endReloadSuppression();
      _pendingSelectionsToRestore = null;
      rethrow;
    } finally {
      if (isRestarting) _set(restarting: false);
    }
  }

  Future<bool> reloadPerAppProxyIfRunning(
    Future<bool> Function() trigger,
  ) async {
    if (!await _awaitRunningReady()) return false;
    _captureSelectionsForReload();
    _beginReloadSuppression();
    _set(restarting: true);
    try {
      final reloaded = await trigger();
      if (!reloaded) {
        _endReloadSuppression();
        _pendingSelectionsToRestore = null;
      }
      return reloaded;
    } catch (_) {
      _endReloadSuppression();
      _pendingSelectionsToRestore = null;
      rethrow;
    } finally {
      if (isRestarting) _set(restarting: false);
    }
  }

  Future<void> restartIfRunning() async {
    if (!await _awaitRunningReady()) return;
    _set(restarting: true);
    try {
      final stopping = stop(preserveAutoConnect: true);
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
    _pendingSelectionsToRestore = null;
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

  void _cancelHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _heartbeatCancelToken?.cancel();
    _heartbeatCancelToken = null;
  }

  void _startHeartbeatTimer(int intervalSeconds, String machineId) {
    _cancelHeartbeat();
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) {
        if (status == const SingboxStatus.started() && deviceService != null) {
          _heartbeatCancelToken?.cancel();
          final token = CancelToken();
          _heartbeatCancelToken = token;
          deviceService!.heartbeat(machineId, cancelToken: token);
        }
      },
    );
  }

  static bool isTransientWindowsTunAdapterError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('configure tun interface') &&
        (lower.contains('create adapter') ||
            lower.contains('open existing adapter'));
  }

  void _cancelRetryWait() {
    _retryWaitTimer?.cancel();
    _retryWaitTimer = null;
    final completer = _retryWaitCompleter;
    _retryWaitCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  Future<void> _waitRetryDelay(Duration delay) async {
    _cancelRetryWait();
    if (delay <= Duration.zero) return;
    final completer = Completer<void>();
    _retryWaitCompleter = completer;
    _retryWaitTimer = Timer(delay, () {
      if (_retryWaitCompleter == completer) {
        _retryWaitCompleter = null;
        _retryWaitTimer = null;
      }
      if (!completer.isCompleted) completer.complete();
    });
    await completer.future;
  }

  Future<({bool aborted, String? error})> _startServiceWithWindowsTunRetry({
    required int generation,
    required String patchedConfig,
    required Map<String, dynamic>? nativeOptions,
    required bool isWindowsTun,
  }) async {
    var attempt = 0;
    while (true) {
      final result = await service
          .start(patchedConfig, BrandConfig.appName, false, nativeOptions)
          .run();
      final error = result.fold((err) => err, (_) => null);
      if (error == null) {
        return (aborted: false, error: null);
      }
      if (!isWindowsTun ||
          attempt >= windowsTunRetryDelays.length ||
          !isTransientWindowsTunAdapterError(error)) {
        return (aborted: false, error: error);
      }
      if (_aborted(generation)) {
        return (aborted: true, error: null);
      }
      final delay = windowsTunRetryDelays[attempt++];
      debugPrint(
        'Windows TUN 网卡尚未就绪，${delay.inMilliseconds}ms 后第 $attempt 次重试: $error',
      );
      await _waitRetryDelay(delay);
      if (_aborted(generation)) {
        return (aborted: true, error: null);
      }
    }
  }

  /// 桌面端启动进入首页后，若上次退出时处于已连接状态，则自动恢复连接（每轮生命周期最多触发一次）。
  Future<void> restoreDesktopConnectionIfNeeded() async {
    if (!_isDesktop || _desktopAutoConnectRestored || isDisposed) return;
    _desktopAutoConnectRestored = true;
    if (!preferences.read(desktopAutoConnectKey, false)) return;
    if (status != const SingboxStatus.stopped() ||
        _starting != null ||
        _stopping != null) {
      return;
    }
    final ctx = access();
    if (!ctx.offline &&
        (!ctx.loggedIn || !ctx.validSubscription || ctx.trafficExhausted)) {
      await _setDesktopAutoConnect(false);
      return;
    }
    if (ctx.offline &&
        OfflineSubscriptionCache(
              preferences,
            ).read(preferences.read('token', '')) ==
            null) {
      await _setDesktopAutoConnect(false);
      return;
    }
    await connect();
  }

  bool _shouldClearAutoConnectOnFailure(Object error) {
    if (error is AuthExpiredException) return true;
    if (error is OperationException) {
      return switch (error.kind) {
        FailureKind.loginRequired ||
        FailureKind.noSubscription ||
        FailureKind.trafficExhausted ||
        FailureKind.offlineConfigMissing ||
        FailureKind.offlineConfigBroken => true,
        _ => false,
      };
    }
    return false;
  }

  Future<void> _setDesktopAutoConnect(bool value) async {
    if (!_isDesktop) return;
    if (preferences.read(desktopAutoConnectKey, false) == value) return;
    try {
      await preferences.write(desktopAutoConnectKey, value);
    } catch (_) {}
  }

  Future<void> _applySystemProxyBypass() async {
    try {
      await systemProxyBypass?.apply();
    } catch (_) {}
  }

  Future<void> _restoreSystemProxyBypass() async {
    try {
      await systemProxyBypass?.restore();
    } catch (_) {}
  }

  @override
  void dispose() {
    ++_generation;
    _activeMixedProxyPort = null;
    _activeBaseConfig = null;
    _pendingSelectionsToRestore = null;
    _endReloadSuppression();
    _cancelRetryWait();
    _cancelHeartbeat();
    unawaited(_restoreSystemProxyBypass());
    _statusSubscription?.cancel();
    _stopGroupsSubscription();
    super.dispose();
  }
}
