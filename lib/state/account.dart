import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/models/user.dart';

class AccountState {
  final UserInfo? user;
  final UserCommonConfig? config;
  final Subscribe? subscription;
  final List<int> statistics;
  final int repliedTicketsCount;
  AccountState({
    this.user,
    this.config,
    this.subscription,
    List<int> statistics = const [],
    this.repliedTicketsCount = 0,
  }) : statistics = List.unmodifiable(statistics);
  AccountState copyWith({
    UserInfo? user,
    UserCommonConfig? config,
    Subscribe? subscription,
    List<int>? statistics,
    int? repliedTicketsCount,
  }) => AccountState(
    user: user ?? this.user,
    config: config ?? this.config,
    subscription: subscription ?? this.subscription,
    statistics: statistics ?? this.statistics,
    repliedTicketsCount: repliedTicketsCount ?? this.repliedTicketsCount,
  );
}

class AccountController extends StateController<AccountState> {
  final UserService api;
  final TicketService? ticketApi;
  final DateTime Function() now;
  int _generation = 0;
  AccountController(this.api, {this.ticketApi, DateTime Function()? now})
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
    if (generation != _generation) return;

    final stats = result.data;
    int repliedCount = 0;

    // 当且仅当存在未结工单且注入了 ticketApi 时，精细化统计客服已回复的工单数
    if (stats.length > 1 && stats[1] > 0 && ticketApi != null) {
      try {
        final ticketList = await ticketApi!.getTicketList();
        if (generation == _generation) {
          repliedCount = ticketList.data
              .where((t) => t.isOpen && t.isReplied)
              .length;
        }
      } catch (_) {
        // 网络异常降级：避免在工单未确认已回复时误弹提示
        repliedCount = 0;
      }
    }

    if (generation == _generation) {
      state = state.copyWith(
        statistics: stats,
        repliedTicketsCount: repliedCount,
      );
    }
  }

  Future<void> refresh() async {
    await Future.wait([
      fetchUserInfo(),
      fetchUserCommonConfig(),
      fetchSubscription(),
    ]);
  }

  void recordTrafficReset({required int resetTrafficTimes}) {
    final user = state.user;
    final sub = state.subscription;
    state = state.copyWith(
      user: user == null
          ? null
          : UserInfo(
              email: user.email,
              transferEnable: user.transferEnable,
              lastLoginAt: user.lastLoginAt,
              createdAt: user.createdAt,
              banned: user.banned,
              remindExpire: user.remindExpire,
              remindTraffic: user.remindTraffic,
              expiredAt: user.expiredAt,
              balance: user.balance,
              commissionBalance: user.commissionBalance,
              planId: user.planId,
              discount: user.discount,
              commissionRate: user.commissionRate,
              commissionType: user.commissionType,
              resetTrafficTimes: resetTrafficTimes,
              telegramId: user.telegramId,
              uuid: user.uuid,
              avatarUrl: user.avatarUrl,
            ),
      subscription: sub == null
          ? null
          : Subscribe(
              planId: sub.planId,
              token: sub.token,
              expiredAt: sub.expiredAt,
              u: 0,
              d: 0,
              transferEnable: sub.transferEnable,
              email: sub.email,
              uuid: sub.uuid,
              plan: sub.plan,
              subscribeUrl: sub.subscribeUrl,
              resetDay: sub.resetDay,
            ),
    );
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
