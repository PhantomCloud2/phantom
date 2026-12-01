import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/session.dart';

/// In-memory [Preferences] implementation for unit and widget tests.
class InMemoryPreferences implements Preferences {
  final Map<String, dynamic> _data = {};

  @override
  T read<T>(String key, T fallback) => _data[key] as T? ?? fallback;

  @override
  Future<void> write<T>(String key, T value) async {
    if (value != null) {
      _data[key] = value;
    }
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }
}

/// Configurable [GlobalStore] test double.
class FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  final bool _isLogin;
  final bool _isOfflineMode;
  final bool _isSubPermanent;
  final bool? _hasValidSubscription;
  final int? _subRemainingDays;
  UserInfo? _userInfo;
  Subscribe? _sub;
  final Map<String, double> _flowData;
  final UserCommonConfig? _uC;
  final CommonConfig? _config;
  final String _chatUrl;
  final Uri? _customerServiceUri;
  final AppDeviceInfo? _curPackage;
  final int _unpaidOrdersCount;
  final int _repliedTicketsCount;
  bool fetchStatCalled = false;

  FakeGlobalStore({
    bool isLogin = true,
    bool isOfflineMode = false,
    bool isSubPermanent = false,
    bool? hasValidSubscription,
    int? subRemainingDays,
    UserInfo? userInfo,
    Subscribe? sub,
    Map<String, double>? flowData,
    UserCommonConfig? uC,
    CommonConfig? config,
    String chatUrl = '',
    Uri? customerServiceUri,
    AppDeviceInfo? curPackage,
    int unpaidOrdersCount = 0,
    int repliedTicketsCount = 0,
  }) : _isLogin = isLogin,
       _isOfflineMode = isOfflineMode,
       _isSubPermanent = isSubPermanent,
       _hasValidSubscription = hasValidSubscription,
       _subRemainingDays = subRemainingDays,
       _userInfo = userInfo,
       _sub = sub,
       _flowData =
           flowData ??
           const {'totalFlow': 100.0, 'usedFlow': 30.0, 'remainFlow': 70.0},
       _uC = uC,
       _config = config,
       _chatUrl = chatUrl,
       _customerServiceUri = customerServiceUri,
       _curPackage = curPackage,
       _unpaidOrdersCount = unpaidOrdersCount,
       _repliedTicketsCount = repliedTicketsCount;

  @override
  bool get isLogin => _isLogin;

  @override
  bool get isOfflineMode => _isOfflineMode;

  @override
  bool get isSubPermanent => _isSubPermanent;

  @override
  bool get hasValidSubscription => _hasValidSubscription ?? (_sub != null);

  @override
  int? get subRemainingDays => _subRemainingDays;

  @override
  UserInfo? get userInfo => _userInfo;
  set userInfo(UserInfo? value) => _userInfo = value;

  @override
  Subscribe? get sub => _sub;
  set sub(Subscribe? value) => _sub = value;

  @override
  Map<String, double> get flowData => _flowData;

  @override
  UserCommonConfig? get uC => _uC;

  @override
  CommonConfig? get config => _config;

  @override
  String get chatUrl => _chatUrl;

  @override
  Uri? get customerServiceUri => _customerServiceUri;

  @override
  AppDeviceInfo? get curPackage => _curPackage;

  @override
  bool get isAgent => _userInfo?.commissionType == 1;

  @override
  int get unpaidOrdersCount => _unpaidOrdersCount;

  @override
  int get repliedTicketsCount => _repliedTicketsCount;

  @override
  int get pendingTicketsCount => _repliedTicketsCount;

  @override
  bool get hasPendingNotifications =>
      _unpaidOrdersCount > 0 || _repliedTicketsCount > 0;

  @override
  Future<void> fetchStat() async {
    fetchStatCalled = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Configurable [I18nManager] test double.
class FakeI18nManager extends ChangeNotifier implements I18nManager {
  AppLocale _locale;

  FakeI18nManager({AppLocale locale = AppLocale.zhCn}) : _locale = locale;

  @override
  AppLocale get currentLocale => _locale;

  @override
  String get currentLanguageCode => _locale.languageCode;

  @override
  String get currentLanguageName => languageName(currentLanguageCode);

  @override
  List<AppLocale> get supportedLocales => [AppLocale.zhCn, AppLocale.en];

  @override
  String languageName(String a) =>
      a == 'zh' || a == 'zhCn' || a == 'zh_CN' ? '中文 (中国)' : 'English';

  @override
  Future<void> changeLanguage(AppLocale locale) async {
    _locale = locale;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Controllable [SingboxService] test double supporting status/groups streams and reload hooks.
class FakeSingboxService implements SingboxService {
  final StreamController<SingboxStatus> statusController =
      StreamController<SingboxStatus>.broadcast();
  final StreamController<List<SingboxOutboundGroup>> groupsController =
      StreamController<List<SingboxOutboundGroup>>.broadcast();

  final Completer<void>? startGate;
  final bool emitStatusOnStartStop;
  final bool trackGroupSubscriptions;

  FutureOr<void> Function()? onRestart;
  int startCalls = 0;
  int stopCalls = 0;
  int restartCalls = 0;
  int urlTestCallCount = 0;
  int watchGroupsSubscribeCount = 0;
  int watchGroupsCancelCount = 0;
  String? lastTestedGroup;
  String? lastRestartConfig;
  final List<String> restartedConfigs = [];
  final List<(String group, String outbound)> selectedOutbounds = [];

  FakeSingboxService({
    this.startGate,
    this.emitStatusOnStartStop = false,
    this.trackGroupSubscriptions = false,
    this.onRestart,
  });

  @override
  Future<void> init() async {}

  @override
  Stream<SingboxStatus> watchStatus() => statusController.stream;

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() {
    if (!trackGroupSubscriptions) return groupsController.stream;
    return groupsController.stream.asBroadcastStream(
      onListen: (_) => watchGroupsSubscribeCount++,
      onCancel: (_) => watchGroupsCancelCount++,
    );
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() =>
      groupsController.stream;

  @override
  Stream<SingboxStats> watchStats() => const Stream.empty();

  @override
  Stream<List<String>> watchLogs(String path) => const Stream.empty();

  @override
  TaskEither<String, Unit> clearLogs() => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> resetTunnel() => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> setup(bool debug) => TaskEither.of(unit);

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) => TaskEither(() async {
    startCalls++;
    if (startGate != null) {
      await startGate!.future;
    }
    if (emitStatusOnStartStop) {
      statusController.add(const SingboxStarted());
    }
    return right(unit);
  });

  @override
  TaskEither<String, Unit> stop() => TaskEither(() async {
    stopCalls++;
    if (emitStatusOnStartStop) {
      statusController.add(const SingboxStopped());
    }
    return right(unit);
  });

  @override
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  ) => TaskEither(() async {
    restartCalls++;
    lastRestartConfig = config;
    restartedConfigs.add(config);
    final res = onRestart?.call();
    if (res is Future) await res;
    return right(unit);
  });

  @override
  TaskEither<String, Unit> selectOutbound(
    String groupTag,
    String outboundTag,
  ) => TaskEither(() async {
    selectedOutbounds.add((groupTag, outboundTag));
    return right(unit);
  });

  @override
  TaskEither<String, Unit> urlTest(String groupTag) {
    urlTestCallCount++;
    lastTestedGroup = groupTag;
    return TaskEither.of(unit);
  }

  Future<void> dispose() async {
    await statusController.close();
    await groupsController.close();
  }
}

/// Configurable [ConnectionController] test double for UI tests.
class FakeConnectionController extends ChangeNotifier
    implements ConnectionController {
  final SingboxStatus _status;
  final bool _isRestarting;
  final List<SingboxOutboundGroup> _groups;
  final SingboxService? _service;
  final Future<bool> Function(Future<bool> Function() trigger)?
      _onReloadPerAppProxy;

  FakeConnectionController({
    SingboxStatus status = const SingboxStatus.stopped(),
    bool isRestarting = false,
    List<SingboxOutboundGroup> groups = const [],
    SingboxService? service,
    Future<bool> Function(Future<bool> Function() trigger)? onReloadPerAppProxy,
  }) : _status = status,
       _isRestarting = isRestarting,
       _groups = groups,
       _service = service,
       _onReloadPerAppProxy = onReloadPerAppProxy;

  @override
  SingboxStatus get status => _status;

  @override
  bool get isRestarting => _isRestarting;

  @override
  List<SingboxOutboundGroup> get groups => _groups;

  @override
  SingboxService get service => _service!;

  @override
  String get selected =>
      _groups.isNotEmpty ? (_groups.first.selected ?? '') : '';

  @override
  int get nodeDelay => 0;

  @override
  List<SingboxOutboundGroupItem> get sortedOutboundItems =>
      _groups.isNotEmpty ? _groups.first.items : const [];

  @override
  Future<bool> reloadPerAppProxyIfRunning(Future<bool> Function() trigger) {
    if (_onReloadPerAppProxy != null) {
      return _onReloadPerAppProxy(trigger);
    }
    return trigger();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Configurable [SessionController] test double for UI tests.
class FakeSessionController extends ChangeNotifier
    implements SessionController {
  int logoutCalls = 0;
  String? lastOldPwd;
  String? lastNewPwd;
  Object? changePwdError;

  @override
  Future<void> logout({AuthExpiredException? expiration}) async {
    logoutCalls++;
  }

  @override
  Future<void> changePassword(String oldPassword, String password) async {
    if (changePwdError != null) {
      throw changePwdError!;
    }
    lastOldPwd = oldPassword;
    lastNewPwd = password;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Dio [HttpClientAdapter] test double delegating to a handler callback.
class MockHttpAdapter implements HttpClientAdapter {
  final FutureOr<ResponseBody> Function(RequestOptions options) handler;

  MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => await handler(options);

  @override
  void close({bool force = false}) {}
}

/// Builds a JSON [ResponseBody] for [MockHttpAdapter].
ResponseBody jsonResponse(dynamic data, {int statusCode = 200}) {
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(jsonEncode(data))),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

/// Sample plans fixture for Nano widget and unit tests.
final List<Plan> sampleNanoPlans = List<Plan>.unmodifiable([
  Plan(
    id: 101,
    groupId: 1,
    transferEnable: 120,
    name: '猎户座',
    speedLimit: 200,
    show: 1,
    sort: 1,
    renew: 1,
    content: '基础款 · 无售后保障\n同时在线2台设备',
    monthPrice: 1800,
    yearPrice: 17280,
    resetPrice: 1000,
    resetTrafficMethod: 0,
    createdAt: 0,
    updatedAt: 0,
  ),
  Plan(
    id: 102,
    groupId: 1,
    transferEnable: 280,
    name: '白羊座',
    speedLimit: 500,
    show: 1,
    sort: 2,
    renew: 1,
    content: '性价比最高 · 稳定好用\n同时在线4台设备',
    monthPrice: 2800,
    yearPrice: 26880,
    resetPrice: 1500,
    resetTrafficMethod: 0,
    createdAt: 0,
    updatedAt: 0,
  ),
  Plan(
    id: 103,
    groupId: 1,
    transferEnable: 600,
    name: '双鱼座',
    speedLimit: 1000,
    show: 1,
    sort: 3,
    renew: 1,
    content: '进阶版 · 更多设备流量\n同时在线6台设备',
    monthPrice: 4800,
    yearPrice: 46080,
    resetPrice: 2500,
    resetTrafficMethod: 0,
    createdAt: 0,
    updatedAt: 0,
  ),
  Plan(
    id: 104,
    groupId: 1,
    transferEnable: 1500,
    name: '射手座',
    speedLimit: 0,
    show: 1,
    sort: 4,
    renew: 1,
    content: '旗舰版 · AI首选 · 不限速\n同时在线10台设备',
    monthPrice: 8800,
    yearPrice: 84480,
    resetPrice: 4500,
    resetTrafficMethod: 0,
    createdAt: 0,
    updatedAt: 0,
  ),
]);

/// Builds a plain-text [ResponseBody] for [MockHttpAdapter].
ResponseBody plainResponse(String body, {int statusCode = 200}) {
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(body)),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.textPlainContentType],
    },
  );
}
