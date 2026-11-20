import 'package:json_annotation/json_annotation.dart';
import 'immutable_json.dart';
part 'index.g.dart';

@JsonSerializable(genericArgumentFactories: true)
class NyaResponse<T> {
  final String status;
  final String message;
  final T data;
  final dynamic error;
  @JsonKey(name: 'min_version')
  final String? minVersion;

  NyaResponse({
    required this.status,
    required this.message,
    required this.data,
    this.error,
    this.minVersion,
  });

  factory NyaResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic json) fromJsonT,
  ) => _$NyaResponseFromJson(json, fromJsonT);

  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) =>
      _$NyaResponseToJson(this, toJsonT);
}

@JsonSerializable()
class CheckOrderResponse {
  final dynamic data;
  final int type;

  CheckOrderResponse({required this.data, required this.type});

  factory CheckOrderResponse.fromJson(Map<String, dynamic> json) =>
      _$CheckOrderResponseFromJson(json);

  Map<String, dynamic> toJson() => _$CheckOrderResponseToJson(this);
}

@JsonSerializable()
class CommonConfig {
  @JsonKey(name: 'app_description')
  final String appDescription;
  @JsonKey(name: 'app_url')
  final String? appUrl;
  @JsonKey(name: 'email_whitelist_suffix')
  final Object emailWhitelistSuffix; // int:0 | str arr
  @JsonKey(name: 'is_email_verify')
  final int isEmailVerify;
  @JsonKey(name: 'is_invite_force')
  final int isInviteForce;
  @JsonKey(name: 'is_recaptcha')
  final int isRecaptcha;
  @JsonKey(name: 'is_pow', defaultValue: 0)
  final int isPow;
  @JsonKey(name: 'pow_difficulty', defaultValue: 4)
  final int powDifficulty;
  @JsonKey(name: 'logo')
  final String? logo;
  @JsonKey(name: 'tos_url')
  final String? tosUrl;
  @JsonKey(name: 'device_limit_enable', defaultValue: 0)
  final int deviceLimitEnable;
  @JsonKey(name: 'device_heartbeat_interval', defaultValue: 900)
  final int deviceHeartbeatInterval;

  CommonConfig({
    required this.appDescription,
    required this.appUrl,
    required Object emailWhitelistSuffix,
    required this.isEmailVerify,
    required this.isInviteForce,
    required this.isRecaptcha,
    this.isPow = 0,
    this.powDifficulty = 4,
    required this.logo,
    required this.tosUrl,
    this.deviceLimitEnable = 0,
    this.deviceHeartbeatInterval = 900,
  }) : emailWhitelistSuffix = immutableJson(emailWhitelistSuffix);

  /// 解析后的邮箱白名单域名后缀列表（后端关闭时返回 0，此时返回空列表）
  List<String> get emailWhitelistDomains {
    if (emailWhitelistSuffix is List) {
      return (emailWhitelistSuffix as List).map((e) => e.toString()).toList();
    }
    return const [];
  }

  /// 是否启用了邮箱后缀白名单限制
  bool get hasEmailWhitelist => emailWhitelistDomains.isNotEmpty;

  factory CommonConfig.fromJson(Map<String, dynamic> json) =>
      _$CommonConfigFromJson(json);
  Map<String, dynamic> toJson() => _$CommonConfigToJson(this);
}

@JsonSerializable()
class DownloadLink {
  final String architecture;
  final String url;

  DownloadLink({required this.architecture, required this.url});

  factory DownloadLink.fromJson(Map<String, dynamic> json) =>
      _$DownloadLinkFromJson(json);

  Map<String, dynamic> toJson() => _$DownloadLinkToJson(this);
}

@JsonSerializable()
class AppVersion {
  final String name;
  final String? desc;
  final String icon;
  final String color;
  final String version;
  @JsonKey(name: 'min_version')
  final String? minVersion;
  final List<DownloadLink> links;

  AppVersion({
    required this.name,
    this.desc,
    required this.icon,
    required this.color,
    required this.version,
    this.minVersion,
    required List<DownloadLink> links,
  }) : links = List.unmodifiable(links);

  factory AppVersion.fromJson(Map<String, dynamic> json) =>
      _$AppVersionFromJson(json);

  Map<String, dynamic> toJson() => _$AppVersionToJson(this);
}
