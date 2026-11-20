import 'package:json_annotation/json_annotation.dart';
import 'package:phantom/models/billing_period.dart';
part 'plan.g.dart';

@JsonSerializable()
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
  @JsonKey(name: 'ticket_limit')
  final int? ticketLimit;
  @JsonKey(name: 'device_limit')
  final int? deviceLimit;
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
    this.ticketLimit,
    this.deviceLimit,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Plan.fromJson(Map<String, dynamic> json) => _$PlanFromJson(json);

  Map<String, dynamic> toJson() => _$PlanToJson(this);

  /// 根据周期标识获取价格（单位：分）
  int? getPrice(String periodKey) {
    switch (periodKey) {
      case 'month_price':
        return monthPrice;
      case 'quarter_price':
        return quarterPrice;
      case 'half_year_price':
        return halfYearPrice;
      case 'year_price':
        return yearPrice;
      case 'two_year_price':
        return twoYearPrice;
      case 'three_year_price':
        return threeYearPrice;
      case 'onetime_price':
        return onetimePrice;
      case 'reset_price':
        return resetPrice;
      default:
        return null;
    }
  }

  /// 根据周期标识获取以元为单位的价格
  double? getPriceInYuan(String periodKey) {
    final price = getPrice(periodKey);
    return price != null ? price / 100.0 : null;
  }

  /// 获取所有有效配置了价格的周期列表
  List<PlanPriceItem> get availablePrices {
    final result = <PlanPriceItem>[];
    for (final key in billingPeriods) {
      final price = getPrice(key);
      if (price != null && price > 0) {
        result.add((
          periodKey: key,
          priceInCents: price,
          priceInYuan: price / 100.0,
        ));
      }
    }
    return result;
  }

  /// 获取首个可用的周期定价
  PlanPriceItem? get firstAvailablePrice =>
      availablePrices.isNotEmpty ? availablePrices.first : null;

  /// 是否已达到人数上限/无剩余名额（Xboard 后端在容量达到或超载时，返回的 capacity_limit 为 <= 0）
  bool get isCapacityFull => capacityLimit != null && capacityLimit! <= 0;

  /// 对指定用户（传入其当前在用套餐ID）而言是否已售罄
  /// 规则：若已满额，且用户未持有该套餐（或该套餐不支持续费），则为售罄；
  /// 若用户当前正持有该套餐且该套餐允许续费，则不视为售罄，允许老用户续费。
  bool isSoldOutFor({int? currentPlanId}) {
    if (!isCapacityFull) return false;
    if (currentPlanId != null && currentPlanId == id && renew == 1) {
      return false;
    }
    return true;
  }
}

/// 套餐周期价格项
typedef PlanPriceItem = ({
  String periodKey,
  int priceInCents,
  double priceInYuan,
});

@JsonSerializable()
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
    List<String>? limitPlanIds,
    List<String>? limitPeriod,
    required this.startedAt,
    required this.endedAt,
    required this.createdAt,
    required this.updatedAt,
  }) : limitPlanIds = limitPlanIds == null
           ? null
           : List.unmodifiable(limitPlanIds),
       limitPeriod = limitPeriod == null
           ? null
           : List.unmodifiable(limitPeriod);

  factory Coupon.fromJson(Map<String, dynamic> json) => _$CouponFromJson(json);

  Map<String, dynamic> toJson() => _$CouponToJson(this);
}
