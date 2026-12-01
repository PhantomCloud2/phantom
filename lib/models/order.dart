import 'package:json_annotation/json_annotation.dart';
import 'package:phantom/models/plan.dart';
import 'immutable_json.dart';
part 'order.g.dart';

@JsonSerializable()
class Order {
  @JsonKey(name: 'invite_user_id')
  final int? inviteUserId;
  @JsonKey(name: 'plan_id')
  final int planId;
  @JsonKey(name: 'coupon_id')
  final int? couponId;
  @JsonKey(name: 'payment_id')
  final int? paymentId;
  final int type; // OrderType
  final String period;
  @JsonKey(name: 'trade_no')
  final String tradeNo; // 订单号
  @JsonKey(name: 'callback_no')
  final dynamic callbackNo;
  @JsonKey(name: 'total_amount')
  final double totalAmount;
  @JsonKey(name: 'handling_amount')
  final double? handlingAmount; // 支付手续费
  @JsonKey(name: 'discount_amount')
  final double? discountAmount; // 优惠金额
  @JsonKey(name: 'surplus_amount')
  final dynamic surplusAmount;
  @JsonKey(name: 'refund_amount')
  final dynamic refundAmount;
  @JsonKey(name: 'balance_amount')
  final double? balanceAmount; // 余额支付
  @JsonKey(name: 'surplus_order_ids')
  final dynamic surplusOrderIds;
  final int status; //OrderStatus
  @JsonKey(name: 'commission_status')
  final int commissionStatus; //CommissionStatus
  @JsonKey(name: 'commission_balance')
  final double commissionBalance;
  @JsonKey(name: 'actual_commission_balance')
  final dynamic actualCommissionBalance;
  @JsonKey(name: 'paid_at')
  final dynamic paidAt;
  @JsonKey(name: 'created_at')
  final int createdAt;
  @JsonKey(name: 'updated_at')
  final int updatedAt;
  final Plan plan;

  Order({
    this.inviteUserId,
    required this.planId,
    this.couponId,
    this.paymentId,
    required this.type,
    required this.period,
    required this.tradeNo,
    dynamic callbackNo,
    required this.totalAmount,
    this.handlingAmount,
    this.discountAmount,
    dynamic surplusAmount,
    dynamic refundAmount,
    this.balanceAmount,
    dynamic surplusOrderIds,
    required this.status,
    required this.commissionStatus,
    required this.commissionBalance,
    dynamic actualCommissionBalance,
    dynamic paidAt,
    required this.createdAt,
    required this.updatedAt,
    required this.plan,
  }) : callbackNo = immutableJson(callbackNo),
       surplusAmount = immutableJson(surplusAmount),
       refundAmount = immutableJson(refundAmount),
       surplusOrderIds = immutableJson(surplusOrderIds),
       actualCommissionBalance = immutableJson(actualCommissionBalance),
       paidAt = immutableJson(paidAt);

  factory Order.fromJson(Map<String, dynamic> json) => _$OrderFromJson(json);

  Map<String, dynamic> toJson() => _$OrderToJson(this);

  static double _dynamicCentsToYuan(dynamic value) {
    if (value == null) return 0.0;
    final cents = value is num
        ? value.toDouble()
        : (double.tryParse(value.toString()) ?? 0.0);
    return (cents / 100.0).clamp(0.0, double.infinity);
  }

  /// 订单总金额（分转元，totalAmount / 100）
  double get amountInYuan => totalAmount / 100.0;

  /// 余额抵扣金额（分转元，balanceAmount / 100）
  double get balanceAmountInYuan =>
      ((balanceAmount ?? 0) / 100.0).clamp(0.0, double.infinity);

  /// 优惠券抵扣金额（分转元，discountAmount / 100）
  double get discountAmountInYuan =>
      ((discountAmount ?? 0) / 100.0).clamp(0.0, double.infinity);

  /// 原套餐抵扣金额（分转元，surplusAmount / 100）
  double get surplusAmountInYuan => _dynamicCentsToYuan(surplusAmount);

  /// 退款至余额金额（分转元，refundAmount / 100）
  double get refundAmountInYuan => _dynamicCentsToYuan(refundAmount);

  /// 商品原价（分转元，按套餐与周期定价）
  double? get goodsAmountInYuan => plan.getPriceInYuan(period);

  /// 待支付状态 (status == 0)
  bool get isPending => status == 0;

  /// 开通中状态 (status == 1)
  bool get isProcessing => status == 1;

  /// 已取消状态 (status == 2)
  bool get isCancelled => status == 2;

  /// 已完成状态 (status == 3)
  bool get isCompleted => status == 3;

  /// 已折抵状态 (status == 4)
  bool get isDiscounted => status == 4;

  /// 强类型订单状态
  OrderStatus get orderStatus => OrderStatus.fromInt(status);
}

/// 订单状态枚举 (0: 待支付, 1: 开通中, 2: 已取消, 3: 已完成, 4: 已折抵)
enum OrderStatus {
  pending,
  processing,
  cancelled,
  completed,
  discounted,
  unknown;

  static OrderStatus fromInt(int value) {
    switch (value) {
      case 0:
        return OrderStatus.pending;
      case 1:
        return OrderStatus.processing;
      case 2:
        return OrderStatus.cancelled;
      case 3:
        return OrderStatus.completed;
      case 4:
        return OrderStatus.discounted;
      default:
        return OrderStatus.unknown;
    }
  }
}

@JsonSerializable()
class Payment {
  final int id;
  final String name;
  final String payment;
  final String? icon;
  @JsonKey(name: 'handling_fee_fixed')
  final double? handlingFeeFixed;
  @JsonKey(name: 'handling_fee_percent')
  final String? handlingFeePercent;

  Payment({
    required this.id,
    required this.name,
    required this.payment,
    this.icon,
    required this.handlingFeeFixed,
    required this.handlingFeePercent,
  });

  factory Payment.fromJson(Map<String, dynamic> json) =>
      _$PaymentFromJson(json);

  Map<String, dynamic> toJson() => _$PaymentToJson(this);
}
