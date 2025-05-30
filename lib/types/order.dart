import 'package:json_annotation/json_annotation.dart';
import 'package:phantom/types/plan.dart';
part 'order.g.dart';

@JsonSerializable(genericArgumentFactories: true)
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
    this.callbackNo,
    required this.totalAmount,
    this.handlingAmount,
    this.discountAmount,
    this.surplusAmount,
    this.refundAmount,
    this.balanceAmount,
    this.surplusOrderIds,
    required this.status,
    required this.commissionStatus,
    required this.commissionBalance,
    this.actualCommissionBalance,
    this.paidAt,
    required this.createdAt,
    required this.updatedAt,
    required this.plan,
  });

  factory Order.fromJson(Map<String, dynamic> json) => _$OrderFromJson(json);

  Map<String, dynamic> toJson() => _$OrderToJson(this);
}

@JsonSerializable(genericArgumentFactories: true)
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
