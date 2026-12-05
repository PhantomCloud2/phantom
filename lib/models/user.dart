import 'package:json_annotation/json_annotation.dart';
import 'package:phantom/models/plan.dart';
part 'user.g.dart';

@JsonSerializable()
class UserInfo {
  final String email;
  @JsonKey(name: 'transfer_enable')
  final int transferEnable; // 总流量
  @JsonKey(name: 'last_login_at')
  final int? lastLoginAt;
  @JsonKey(name: 'created_at')
  final int createdAt;
  final int banned; // 封禁
  @JsonKey(name: 'remind_expire')
  final int remindExpire; // 流量到期提醒
  @JsonKey(name: 'remind_traffic')
  final int remindTraffic; // 流量告急提醒
  @JsonKey(name: 'expired_at')
  final int? expiredAt;
  final int balance;
  @JsonKey(name: 'commission_balance')
  final int commissionBalance; // 剩余佣金
  @JsonKey(name: 'plan_id')
  final int? planId;
  final int? discount;
  @JsonKey(name: 'commission_rate')
  final int? commissionRate;
  @JsonKey(name: 'commission_type')
  final int? commissionType;
  @JsonKey(name: 'reset_traffic_times')
  final int? resetTrafficTimes;
  @JsonKey(name: 'telegram_id')
  final int? telegramId;
  final String uuid;
  @JsonKey(name: 'avatar_url')
  final String avatarUrl;

  const UserInfo({
    required this.email,
    required this.transferEnable,
    this.lastLoginAt,
    required this.createdAt,
    required this.banned,
    required this.remindExpire,
    required this.remindTraffic,
    this.expiredAt,
    required this.balance,
    required this.commissionBalance,
    this.planId,
    this.discount,
    this.commissionRate,
    this.commissionType,
    this.resetTrafficTimes,
    this.telegramId,
    required this.uuid,
    required this.avatarUrl,
  });

  factory UserInfo.fromJson(dynamic json) => _$UserInfoFromJson(json);
  Map<String, dynamic> toJson() => _$UserInfoToJson(this);
}

extension UserAgentStatusExtension on UserInfo {
  bool get isAgent => commissionType == 1;

  /// 仅默认系统返利规则 (`commission_type == 0`) 允许申请代理
  bool get canApplyCommissionType => (commissionType ?? 0) == 0;

  /// `expired_at == null` 代表一次性永久套餐；`expired_at <= 0` 或早于当前时间视为已过期
  bool isExpiredAt([DateTime? now]) {
    final exp = expiredAt;
    if (exp == null) return false;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return exp <= 0 || exp * 1000 <= nowMs;
  }
}

@JsonSerializable()
class Subscribe {
  @JsonKey(name: 'plan_id')
  final int? planId;
  @JsonKey(name: 'token')
  final String token;
  @JsonKey(name: 'expired_at')
  final int? expiredAt;
  @JsonKey(name: 'u')
  final int u; // 已用上行
  @JsonKey(name: 'd')
  final int d; // 已用下行
  @JsonKey(name: 'transfer_enable')
  final int transferEnable; // 总流量
  @JsonKey(name: 'email')
  final String email;
  @JsonKey(name: 'uuid')
  final String uuid;
  @JsonKey(name: 'plan')
  final Plan? plan;
  @JsonKey(name: 'subscribe_url')
  final String subscribeUrl;
  @JsonKey(name: 'reset_day')
  final int? resetDay;

  Subscribe({
    required this.planId,
    required this.token,
    this.expiredAt,
    required this.u,
    required this.d,
    required this.transferEnable,
    required this.email,
    required this.uuid,
    required this.plan,
    required this.subscribeUrl,
    required this.resetDay,
  });

  factory Subscribe.fromJson(Map<String, dynamic> json) =>
      _$SubscribeFromJson(json);

  Map<String, dynamic> toJson() => _$SubscribeToJson(this);
}

@JsonSerializable()
class UserCommonConfig {
  @JsonKey(name: 'is_telegram')
  final int isTelegram;
  @JsonKey(name: 'telegram_discuss_link')
  final String? telegramDiscussLink;
  @JsonKey(name: 'stripe_pk')
  final String? stripePk;
  @JsonKey(name: 'withdraw_methods')
  final List<String> withdrawMethods;
  @JsonKey(name: 'withdraw_close')
  final int withdrawClose;
  @JsonKey(name: 'currency')
  final String currency;
  @JsonKey(name: 'currency_symbol')
  final String currencySymbol;
  @JsonKey(name: 'commission_distribution_enable')
  final int commissionDistributionEnable;
  @JsonKey(name: 'commission_distribution_l1')
  final String? commissionDistributionL1;
  @JsonKey(name: 'commission_distribution_l2')
  final String? commissionDistributionL2;
  @JsonKey(name: 'commission_distribution_l3')
  final String? commissionDistributionL3;

  UserCommonConfig({
    required this.isTelegram,
    required this.telegramDiscussLink,
    this.stripePk,
    required List<String> withdrawMethods,
    required this.withdrawClose,
    required this.currency,
    required this.currencySymbol,
    required this.commissionDistributionEnable,
    this.commissionDistributionL1,
    this.commissionDistributionL2,
    this.commissionDistributionL3,
  }) : withdrawMethods = List.unmodifiable(withdrawMethods);

  factory UserCommonConfig.fromJson(Map<String, dynamic> json) =>
      _$UserCommonConfigFromJson(json);

  Map<String, dynamic> toJson() => _$UserCommonConfigToJson(this);
}

@JsonSerializable()
class CheckStatus {
  @JsonKey(name: 'can_checkin')
  final bool canCheckin;
  @JsonKey(name: 'checkin_days')
  final int checkinDays;
  @JsonKey(name: 'last_checkin_at')
  final int lastCheckinAt;
  @JsonKey(name: 'next_reward_gb')
  final double nextRewardGb;
  @JsonKey(name: 'next_reward_traffic')
  final String nextRewardTraffic;
  @JsonKey(name: 'total_traffic')
  final String? totalTraffic;
  @JsonKey(name: 'checkin_traffic')
  final String? checkinTraffic;

  CheckStatus({
    required this.canCheckin,
    required this.checkinDays,
    required this.lastCheckinAt,
    required this.nextRewardGb,
    required this.nextRewardTraffic,
    this.totalTraffic,
    this.checkinTraffic,
  });

  factory CheckStatus.fromJson(Map<String, dynamic> json) =>
      _$CheckStatusFromJson(json);

  Map<String, dynamic> toJson() => _$CheckStatusToJson(this);

  /// 判断今日是否已完成签到（兼容服务端 can_checkin 与 last_checkin_at 时间戳）
  bool isCheckedInToday([DateTime? now]) {
    if (!canCheckin) return true;
    if (lastCheckinAt > 0) {
      final lastDate = DateTime.fromMillisecondsSinceEpoch(
        lastCheckinAt * 1000,
      );
      final current = now ?? DateTime.now();
      return lastDate.year == current.year &&
          lastDate.month == current.month &&
          lastDate.day == current.day;
    }
    return false;
  }
}

@JsonSerializable()
class CheckIn {
  @JsonKey(name: 'checkin_days')
  final int checkinDays; // 连续签到天数
  @JsonKey(name: 'reward_traffic')
  final String rewardTraffic; // 奖励流量
  @JsonKey(name: 'total_traffic')
  final String totalTraffic; // 总流量
  @JsonKey(name: 'checkin_traffic')
  final String? checkinTraffic; // 签到累计流量
  final String message; // 签到消息

  CheckIn({
    required this.checkinDays,
    required this.rewardTraffic,
    required this.totalTraffic,
    this.checkinTraffic,
    required this.message,
  });

  factory CheckIn.fromJson(Map<String, dynamic> json) =>
      _$CheckInFromJson(json);

  Map<String, dynamic> toJson() => _$CheckInToJson(this);
}
