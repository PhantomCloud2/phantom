import 'package:json_annotation/json_annotation.dart';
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
  ) =>
      _$NyaResponseFromJson(json, fromJsonT);

  Map<String, dynamic> toJson(
    Object? Function(T value) toJsonT,
  ) =>
      _$NyaResponseToJson(this, toJsonT);
}

@JsonSerializable()
class CheckOrderResponse {
  final dynamic data;
  final int type;

  CheckOrderResponse({
    required this.data,
    required this.type,
  });

  factory CheckOrderResponse.fromJson(
    Map<String, dynamic> json,
  ) =>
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

  CommonConfig({
    required this.appDescription,
    required this.appUrl,
    required this.emailWhitelistSuffix,
    required this.isEmailVerify,
    required this.isInviteForce,
    required this.isRecaptcha,
    this.isPow = 0,
    this.powDifficulty = 4,
    required this.logo,
    required this.tosUrl,
  });

  factory CommonConfig.fromJson(Map<String, dynamic> json) =>
      _$CommonConfigFromJson(json);
  Map<String, dynamic> toJson() => _$CommonConfigToJson(this);
}

@JsonSerializable()
class AppVersionOld {
  @JsonKey(name: 'windows_version')
  final String? windowsVersion;
  @JsonKey(name: 'windows_download_url')
  final String? windowsDownloadUrl;
  @JsonKey(name: 'macos_version')
  final String? macosVersion;
  @JsonKey(name: 'macos_download_url')
  final String? macosDownloadUrl;
  @JsonKey(name: 'android_version')
  final String? androidVersion;
  @JsonKey(name: 'android_download_url')
  final String? androidDownloadUrl;

  AppVersionOld({
    this.windowsVersion,
    this.windowsDownloadUrl,
    this.macosVersion,
    this.macosDownloadUrl,
    this.androidVersion,
    this.androidDownloadUrl,
  });

  factory AppVersionOld.fromJson(Map<String, dynamic> json) =>
      _$AppVersionOldFromJson(json);

  Map<String, dynamic> toJson() => _$AppVersionOldToJson(this);
}

@JsonSerializable()
class DownloadLink {
  final String architecture;
  final String url;

  DownloadLink({
    required this.architecture,
    required this.url,
  });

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
    required this.links,
  });

  factory AppVersion.fromJson(Map<String, dynamic> json) =>
      _$AppVersionFromJson(json);

  Map<String, dynamic> toJson() => _$AppVersionToJson(this);
}
