import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/models/user.dart';

class AccountState {
  final UserInfo? user;
  final UserCommonConfig? config;
  final Subscribe? subscription;
  final List<int> statistics;
  AccountState({
    this.user,
    this.config,
    this.subscription,
    List<int> statistics = const [],
  }) : statistics = List.unmodifiable(statistics);
  AccountState copyWith({
    UserInfo? user,
    UserCommonConfig? config,
    Subscribe? subscription,
    List<int>? statistics,
  }) => AccountState(
    user: user ?? this.user,
    config: config ?? this.config,
    subscription: subscription ?? this.subscription,
    statistics: statistics ?? this.statistics,
  );
}

class AccountController extends StateController<AccountState> {
  final UserService api;
  final DateTime Function() now;
  int _generation = 0;
  AccountController(this.api, {DateTime Function()? now})
    : now = now ?? DateTime.now,
      super(AccountState());
  void clear() {
    _generation++;
    state = AccountState();
  }

  Future<void> fetchUserInfo() async {
    final generation = _generation;
    final result = await api.info();
    if (generation == _generation) state = state.copyWith(user: result.data);
  }

  Future<void> fetchUserCommonConfig() async {
    final generation = _generation;
    final result = await api.getUserCommonConfig();
    if (generation == _generation) state = state.copyWith(config: result.data);
  }

  Future<void> fetchSubscription() async {
    final generation = _generation;
    final result = await api.getSubscribe();
    if (generation == _generation) {
      state = state.copyWith(subscription: result.data);
    }
  }

  Future<void> fetchStat() async {
    final generation = _generation;
    final result = await api.getStat();
    if (generation == _generation) {
      state = state.copyWith(statistics: result.data);
    }
  }

  Future<void> refresh() async {
    await Future.wait([
      fetchUserInfo(),
      fetchUserCommonConfig(),
      fetchSubscription(),
    ]);
  }

  bool get isSubPermanent =>
      state.subscription != null && state.subscription!.expiredAt == null;
  int? get subRemainingDays {
    final expiredAt = state.subscription?.expiredAt;
    if (expiredAt == null) return null;
    if (expiredAt == 0) return -1;
    return ((expiredAt * 1000 - now().millisecondsSinceEpoch) /
            Duration.millisecondsPerDay)
        .floor();
  }

  bool get hasValidSubscription {
    final sub = state.subscription;
    return sub != null &&
        (sub.plan?.name.isNotEmpty ?? false) &&
        (sub.expiredAt == null ||
            sub.expiredAt! * 1000 > now().millisecondsSinceEpoch);
  }

  bool get isFlowUsedUp {
    final sub = state.subscription;
    return sub == null || sub.transferEnable - sub.u - sub.d <= 0;
  }

  Map<String, double> get flowData {
    final sub = state.subscription;
    final total = (sub?.transferEnable ?? 0) / 1073741824;
    final up = (sub?.u ?? 0) / 1073741824;
    final down = (sub?.d ?? 0) / 1073741824;
    double round(double value) => double.parse(value.toStringAsFixed(2));
    return Map.unmodifiable({
      'totalFlow': round(total),
      'usedUploadFlow': round(up),
      'usedDownFlow': round(down),
      'usedFlow': round(up + down),
      'remainFlow': round(total - up - down),
      'usedPercent': total > 0
          ? ((up + down) / total * 100).clamp(0.0, 100.0)
          : 0.0,
    });
  }
}
