import 'package:json_annotation/json_annotation.dart';
part 'invite.g.dart';

@JsonSerializable()
class InviteCode {
  final int userId;
  final String code;
  final int pv;
  final int status;
  final int createdAt;
  final int updatedAt;

  InviteCode({
    required this.userId,
    required this.code,
    required this.pv,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory InviteCode.fromJson(Map<String, dynamic> json) => InviteCode(
    userId: (json['userId'] as num?)?.toInt() ?? 0,
    code: json['code'] as String? ?? '',
    pv: (json['pv'] as num?)?.toInt() ?? 0,
    status: (json['status'] as num?)?.toInt() ?? 0,
    createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => _$InviteCodeToJson(this);
}

@JsonSerializable()
class InviteCodeRes {
  final List<InviteCode> codes;
  final List<int> stat;

  InviteCodeRes({required List<InviteCode> codes, required List<int> stat})
    : codes = List.unmodifiable(codes),
      stat = List.unmodifiable(stat);

  /// 成功推荐人数 (stat[0])
  int get referralCount => stat.referralCount;

  /// 总返利佣金金额（分转元，stat[1] / 100）
  double get totalCommissionAmount => stat.totalCommissionAmount;

  /// 返利比例百分比 (stat[3])
  int get commissionRatePercent => stat.commissionRatePercent;

  /// 有效推荐人数 (stat[5]，带安全边界守卫)
  int get validReferralCount => stat.validReferralCount;

  /// 本月提现次数 (stat[6]，带安全边界守卫)
  int get monthlyWithdrawCount => stat.monthlyWithdrawCount;

  factory InviteCodeRes.fromJson(Map<String, dynamic> json) =>
      _$InviteCodeResFromJson(json);

  Map<String, dynamic> toJson() => _$InviteCodeResToJson(this);
}

/// 邀请统计数组扩展，消除 UI 层魔法下标和分转元计算
extension InviteStatExtension on List<int> {
  /// 成功推荐人数 (stat[0])
  int get referralCount => isNotEmpty ? this[0] : 0;

  /// 总返利佣金金额（分转元，stat[1] / 100）
  double get totalCommissionAmount => length > 1 ? this[1] / 100.0 : 0.0;

  /// 返利比例百分比 (stat[3])
  int get commissionRatePercent => length > 3 ? this[3] : 0;

  /// 有效推荐人数（已消费人数，stat[5]，带安全边界守卫）
  int get validReferralCount => length > 5 ? this[5] : 0;

  /// 本月提现次数 (stat[6]，带安全边界守卫)
  int get monthlyWithdrawCount => length > 6 ? this[6] : 0;
}

@JsonSerializable()
class WithdrawForm {
  @JsonKey(name: 'withdraw_method')
  final String withdrawMethod;

  @JsonKey(name: 'withdraw_account')
  final String withdrawAccount;

  WithdrawForm({required this.withdrawMethod, required this.withdrawAccount});

  factory WithdrawForm.fromJson(Map<String, dynamic> json) =>
      _$WithdrawFormFromJson(json);

  Map<String, dynamic> toJson() => _$WithdrawFormToJson(this);
}
