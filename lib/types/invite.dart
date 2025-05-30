import 'package:json_annotation/json_annotation.dart';
part 'invite.g.dart';

@JsonSerializable(genericArgumentFactories: true)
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

@JsonSerializable(genericArgumentFactories: true)
class InviteCodeRes {
  final List<InviteCode> codes;
  final List<int> stat;

  InviteCodeRes({
    required this.codes,
    required this.stat,
  });

  factory InviteCodeRes.fromJson(json) => _$InviteCodeResFromJson(json);

  toJson() => _$InviteCodeResToJson(this);
}

@JsonSerializable(genericArgumentFactories: true)
class WithdrawForm {
  @JsonKey(name: 'withdraw_method')
  final String withdrawMethod;

  @JsonKey(name: 'withdraw_account')
  final String withdrawAccount;

  WithdrawForm({
    required this.withdrawMethod,
    required this.withdrawAccount,
  });

  factory WithdrawForm.fromJson(Map<String, dynamic> json) =>
      _$WithdrawFormFromJson(json);

  toJson() => _$WithdrawFormToJson(this);
}
