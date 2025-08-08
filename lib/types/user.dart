import 'package:json_annotation/json_annotation.dart';
import 'package:phantom/types/plan.dart';
part 'user.g.dart';

@JsonSerializable(genericArgumentFactories: true)
class UserInfo {
  late String email;
  @JsonKey(name: 'transfer_enable')
  late int transferEnable; // 总流量
  @JsonKey(name: 'last_login_at')
  late int? lastLoginAt;
  @JsonKey(name: 'created_at')
  late int createdAt;
  late int banned; // 封禁
  @JsonKey(name: 'remind_expire')
  late int remindExpire; // 流量到期提醒
  @JsonKey(name: 'remind_traffic')
  late int remindTraffic; // 流量告急提醒
  @JsonKey(name: 'expired_at')
  late int? expiredAt;
  late int balance;
  @JsonKey(name: 'commission_balance')
  late int commissionBalance; // 剩余佣金
  @JsonKey(name: 'plan_id')
  late int? planId;
  late int? discount;
  @JsonKey(name: 'commission_rate')
  late int? commissionRate;
  @JsonKey(name: 'commission_type')
  late int? commissionType;
  @JsonKey(name: 'telegram_id')
  late int? telegramId;
  late String uuid;
  @JsonKey(name: 'avatar_url')
  late String avatarUrl;

  UserInfo();

  factory UserInfo.fromJson(dynamic json) => _$UserInfoFromJson(json);
  Map<String, dynamic> toJson() => _$UserInfoToJson(this);
}

@JsonSerializable(genericArgumentFactories: true)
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
    required this.withdrawMethods,
    required this.withdrawClose,
    required this.currency,
    required this.currencySymbol,
    required this.commissionDistributionEnable,
    this.commissionDistributionL1,
    this.commissionDistributionL2,
    this.commissionDistributionL3,
  });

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
  final int nextRewardGb;
  @JsonKey(name: 'next_reward_traffic')
  final String nextRewardTraffic;

  CheckStatus({
    required this.canCheckin,
    required this.checkinDays,
    required this.lastCheckinAt,
    required this.nextRewardGb,
    required this.nextRewardTraffic,
  });

  factory CheckStatus.fromJson(Map<String, dynamic> json) =>
      _$CheckStatusFromJson(json);

  Map<String, dynamic> toJson() => _$CheckStatusToJson(this);
}

@JsonSerializable()
class CheckIn {
  @JsonKey(name: 'checkin_days')
  final int checkinDays; // 连续签到天数
  @JsonKey(name: 'reward_traffic')
  final String rewardTraffic; // 奖励流量
  @JsonKey(name: 'total_traffic')
  final String totalTraffic; // 总流量
  final String message; // 签到消息

  CheckIn({
    required this.checkinDays,
    required this.rewardTraffic,
    required this.totalTraffic,
    required this.message,
  });

  factory CheckIn.fromJson(Map<String, dynamic> json) =>
      _$CheckInFromJson(json);

  Map<String, dynamic> toJson() => _$CheckInToJson(this);
}
