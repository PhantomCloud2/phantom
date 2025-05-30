import 'package:json_annotation/json_annotation.dart';
part 'auth.g.dart';

@JsonSerializable()
class LoginAndRegSuccess {
  @JsonKey(name: 'auth_data')
  final String authData;

  @JsonKey(name: 'is_admin')
  final int? isAdmin;

  final String token;

  LoginAndRegSuccess({
    required this.authData,
    required this.isAdmin,
    required this.token,
  });

  factory LoginAndRegSuccess.fromJson(dynamic json) =>
      _$LoginAndRegSuccessFromJson(json);
}

@JsonSerializable()
class SendEmailCode {
  final bool status;
  final String key;

  SendEmailCode({
    required this.status,
    required this.key,
  });

  factory SendEmailCode.fromJson(dynamic json) => _$SendEmailCodeFromJson(json);
}
