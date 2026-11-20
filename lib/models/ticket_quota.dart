import 'package:json_annotation/json_annotation.dart';

part 'ticket_quota.g.dart';

@JsonSerializable()
class TicketQuota {
  @JsonKey(name: 'plan_id')
  final int? planId;
  @JsonKey(name: 'plan_name')
  final String? planName;
  final int? limit;
  @JsonKey(defaultValue: 0)
  final int used;
  final int? remaining;
  @JsonKey(name: 'is_unlimited', defaultValue: true)
  final bool isUnlimited;

  const TicketQuota({
    this.planId,
    this.planName,
    this.limit,
    this.used = 0,
    this.remaining,
    this.isUnlimited = true,
  });

  factory TicketQuota.fromJson(Map<String, dynamic> json) =>
      _$TicketQuotaFromJson(json);

  Map<String, dynamic> toJson() => _$TicketQuotaToJson(this);

  /// 默认无限配额（用作降级兜底）
  factory TicketQuota.defaultUnlimited({int used = 0}) => TicketQuota(
        limit: null,
        used: used,
        remaining: null,
        isUnlimited: true,
      );
}
