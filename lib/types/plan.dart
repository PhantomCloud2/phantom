import 'package:json_annotation/json_annotation.dart';
part 'plan.g.dart';

@JsonSerializable(genericArgumentFactories: true)
class Plan {
  @JsonKey(name: 'id')
  final int id;
  @JsonKey(name: 'group_id')
  final int groupId;
  @JsonKey(name: 'transfer_enable')
  final int transferEnable; // 套餐流量，和Subscribe相同
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'speed_limit')
  final int? speedLimit;
  @JsonKey(name: 'show')
  final int show;
  @JsonKey(name: 'sort')
  final int? sort;
  @JsonKey(name: 'renew')
  final int renew;
  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'month_price')
  final int? monthPrice;
  @JsonKey(name: 'quarter_price')
  final int? quarterPrice;
  @JsonKey(name: 'half_year_price')
  final int? halfYearPrice;
  @JsonKey(name: 'year_price')
  final int? yearPrice;
  @JsonKey(name: 'two_year_price')
  final int? twoYearPrice;
  @JsonKey(name: 'three_year_price')
  final int? threeYearPrice;
  @JsonKey(name: 'onetime_price')
  final int? onetimePrice;
  @JsonKey(name: 'reset_price')
  final int? resetPrice;
  @JsonKey(name: 'reset_traffic_method')
  final int? resetTrafficMethod;
  @JsonKey(name: 'capacity_limit')
  final int? capacityLimit;
  @JsonKey(name: 'created_at')
  final int createdAt;
  @JsonKey(name: 'updated_at')
  final int updatedAt;

  Plan({
    required this.id,
    required this.groupId,
    required this.transferEnable,
    required this.name,
    this.speedLimit,
    required this.show,
    required this.sort,
    required this.renew,
    required this.content,
    this.monthPrice,
    this.quarterPrice,
    this.halfYearPrice,
    this.yearPrice,
    this.twoYearPrice,
    this.threeYearPrice,
    this.onetimePrice,
    this.resetPrice,
    required this.resetTrafficMethod,
    this.capacityLimit,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Plan.fromJson(Map<String, dynamic> json) => _$PlanFromJson(json);

  Map<String, dynamic> toJson() => _$PlanToJson(this);
}

@JsonSerializable(genericArgumentFactories: true)
class Coupon {
  final int id;
  final String code;
  final String name;
  final int type;
  final int value;
  final int show;
  @JsonKey(name: 'limit_use')
  final int? limitUse;
  @JsonKey(name: 'limit_use_with_user')
  final int? limitUseWithUser;
  @JsonKey(name: 'limit_plan_ids')
  final List<String>? limitPlanIds;
  @JsonKey(name: 'limit_period')
  final List<String>? limitPeriod;
  @JsonKey(name: 'started_at')
  final int startedAt;
  @JsonKey(name: 'ended_at')
  final int endedAt;
  @JsonKey(name: 'created_at')
  final int createdAt;
  @JsonKey(name: 'updated_at')
  final int updatedAt;

  Coupon({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.value,
    required this.show,
    this.limitUse,
    this.limitUseWithUser,
    this.limitPlanIds,
    this.limitPeriod,
    required this.startedAt,
    required this.endedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Coupon.fromJson(Map<String, dynamic> json) => _$CouponFromJson(json);

  Map<String, dynamic> toJson() => _$CouponToJson(this);
}
