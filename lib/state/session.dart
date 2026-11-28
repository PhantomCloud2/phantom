import 'package:phantom/state/account.dart';
import 'package:phantom/state/configuration.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/services/pow_service.dart';

class SessionState {
  final bool isLogin, isOfflineMode;
  final int expiredRevision;
  final AuthExpiredException? expiration;
  const SessionState({
    this.isLogin = false,
    this.isOfflineMode = false,
    this.expiredRevision = 0,
    this.expiration,
  });
}

class SessionController extends StateController<SessionState> {
  final Preferences preferences;
  final HttpClient http;
  final AuthService auth;
  final PoWService pow;
  final ConfigurationController configuration;
  final AccountController account;
  final Future<void> Function() stopConnection;
  final Future<void> Function(Map<String, dynamic> baseConfig)?
  reloadConnectionConfig;
  final void Function() clearFeatureState;
  int _generation = 0;
  bool _authenticating = false;
  bool _pendingOfflineCacheRefresh = false;
  Future<void>? _logout;
  SessionController({
    required this.preferences,
    required this.http,
    required this.auth,
    required this.pow,
    required this.configuration,
    required this.account,
    required this.stopConnection,
    this.reloadConnectionConfig,
    required this.clearFeatureState,
  }) : super(const SessionState());

  Future<void> restore() async {
    final token = preferences.read('token', '');
    if (token.isEmpty) return;
    final generation = _generation;
    http.dio.options.headers['Authorization'] = token;
    await account.refresh();
    if (generation != _generation) return;
    final shouldRefreshOfflineCache = _pendingOfflineCacheRefresh;
    _pendingOfflineCacheRefresh = false;
    state = SessionState(isLogin: true, expiredRevision: state.expiredRevision);
    if (shouldRefreshOfflineCache) {
      await _refreshOfflineSubscriptionCache(token, generation);
    }
  }

  Future<void> _refreshOfflineSubscriptionCache(
    String token,
    int generation,
  ) async {
    final subUrl = account.state.subscription?.subscribeUrl ?? '';
    if (subUrl.isEmpty ||
        !account.hasValidSubscription ||
        account.isFlowUsedUp) {
      return;
    }
    bool sessionActive() =>
        !isDisposed &&
        generation == _generation &&
        preferences.read('token', '') == token;

    try {
      final result = await account.api.getSubConfigWithRaw(subUrl);
      if (!sessionActive()) return;
      final cache = OfflineSubscriptionCache(preferences);
      final changed = cache.read(token) != result.raw;
      await cache.save(result.raw, token);
      if (!changed || !sessionActive()) return;
      await reloadConnectionConfig?.call(result.config);
    } catch (_) {
      // 离线缓存刷新或内核热重载失败不阻塞正常联网进入首页
    }
  }

  String normalizeRegistrationEmail(String input, String? domain) {
    final domains =
        configuration.state.common?.emailWhitelistDomains ?? const <String>[];
    final value = input.trim();
    if (domains.isEmpty) return value;
    final suffix = domain != null && domains.contains(domain)
        ? domain
        : domains.first;
    return '${value.split('@').first}@$suffix';
  }

  Future<void> login(String email, String password) => _authenticate(() async {
    final token = await pow.getPoWTokenIfNeeded(
      configuration.state.common?.isPow,
    );
    return (await auth.login(
      email.trim(),
      password,
      powKey: token,
    )).data.authData;
  }, email.trim());

  Future<void> register({
    required String email,
    required String password,
    required String emailCode,
    required String inviteCode,
    String? domain,
  }) {
    final normalized = normalizeRegistrationEmail(email, domain);
    return _authenticate(() async {
      final config = configuration.state.common;
      if (config?.isInviteForce == 1 && inviteCode.trim().isEmpty ||
          config?.isEmailVerify == 1 && emailCode.trim().isEmpty) {
        throw const OperationException(FailureKind.invalidInput);
      }
      final token = await pow.getPoWTokenIfNeeded(config?.isPow);
      return (await auth.register(
        normalized,
        password,
        emailCode.trim(),
        inviteCode.trim(),
        '',
        powKey: token,
      )).data.authData;
    }, normalized);
  }

  Future<void> _authenticate(
    Future<String> Function() request,
    String email,
  ) async {
    if (_authenticating || _logout != null) {
      throw const OperationException(FailureKind.busy);
    }
    _authenticating = true;
    final generation = ++_generation;
    try {
      final token = await request();
      if (generation != _generation) {
        throw const OperationException(FailureKind.cancelled);
      }
      account.clear();
      clearFeatureState();
      _pendingOfflineCacheRefresh = false;
      http.dio.options.headers['Authorization'] = token;
      await preferences.write('token', token);
      await preferences.write('email', email);
      if (generation != _generation) {
        throw const OperationException(FailureKind.cancelled);
      }
      await configuration.fetchCommonConfig();
      if (generation != _generation) {
        throw const OperationException(FailureKind.cancelled);
      }
      await account.refresh();
      if (generation != _generation) {
        throw const OperationException(FailureKind.cancelled);
      }
      await preferences.write('isLogin', true);
      if (generation != _generation) {
        throw const OperationException(FailureKind.cancelled);
      }
      state = SessionState(
        isLogin: true,
        expiredRevision: state.expiredRevision,
      );
    } catch (_) {
      if (generation == _generation) {
        await logout();
      } else {
        await Future.wait([
          preferences.remove('token'),
          preferences.remove('email'),
          preferences.remove('isLogin'),
        ]);
      }
      rethrow;
    } finally {
      _authenticating = false;
    }
  }

  Future<void> resetPassword(String email, String password, String code) async {
    final token = await pow.getPoWTokenIfNeeded(
      configuration.state.common?.isPow,
    );
    await auth.resetPwd(email.trim(), password, code.trim(), '', powKey: token);
  }

  Future<void> changePassword(String oldPassword, String password) async {
    final generation = _generation;
    await account.api.changePassword(oldPassword, password);
    if (isDisposed || generation != _generation) {
      throw const OperationException(FailureKind.cancelled);
    }
    await logout();
  }

  void enterOfflineMode() {
    final raw = OfflineSubscriptionCache(
      preferences,
    ).read(preferences.read('token', ''));
    if (raw == null) {
      throw const OperationException(FailureKind.offlineConfigMissing);
    }
    _pendingOfflineCacheRefresh = true;
    state = SessionState(
      isLogin: state.isLogin,
      isOfflineMode: true,
      expiredRevision: state.expiredRevision,
    );
  }

  void exitOfflineMode() => state = SessionState(
    isLogin: state.isLogin,
    expiredRevision: state.expiredRevision,
  );
  Future<void> expire(AuthExpiredException error) => logout(expiration: error);

  Future<void> logout({AuthExpiredException? expiration}) {
    if (_logout != null) return _logout!;
    _generation++;
    _pendingOfflineCacheRefresh = false;
    http.dio.options.headers.remove('Authorization');
    account.clear();
    clearFeatureState();
    state = SessionState(
      expiredRevision: state.expiredRevision + (expiration == null ? 0 : 1),
      expiration: expiration,
    );
    return _logout = _clearAndStop().whenComplete(() => _logout = null);
  }

  Future<void> _clearAndStop() async {
    // All cleanup runs even when stopping the native service fails.
    await Future.wait([
      preferences.remove('token'),
      preferences.remove('email'),
      preferences.remove('isLogin'),
      OfflineSubscriptionCache(preferences).clear(),
      stopConnection(),
    ]);
  }
}
