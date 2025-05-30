import 'package:json_annotation/json_annotation.dart';
import 'package:phantom/types/plan.dart';
part 'user.g.dart';

@JsonSerializable(genericArgumentFactories: true)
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
  @JsonKey(name: 'telegram_id')
  final String? telegramId;
  final String uuid;
  @JsonKey(name: 'avatar_url')
  final String avatarUrl;

  UserInfo({
    required this.email,
    required this.transferEnable,
    required this.lastLoginAt,
    required this.createdAt,
    required this.banned,
    required this.remindExpire,
    required this.remindTraffic,
    required this.expiredAt,
    required this.balance,
    required this.commissionBalance,
    required this.planId,
    required this.discount,
    required this.commissionRate,
    required this.telegramId,
    required this.uuid,
    required this.avatarUrl,
  });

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
