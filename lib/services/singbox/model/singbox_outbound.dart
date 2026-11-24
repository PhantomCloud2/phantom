// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:phantom/services/singbox/model/singbox_proxy_type.dart';

part 'singbox_outbound.freezed.dart';
part 'singbox_outbound.g.dart';

@freezed
abstract class SingboxOutboundGroup with _$SingboxOutboundGroup {
  @JsonSerializable(fieldRename: FieldRename.kebab)
  const factory SingboxOutboundGroup({
    required String tag,
    @JsonKey(fromJson: ProxyType.fromJson) required ProxyType type,
    String? selected,
    @Default([]) List<SingboxOutboundGroupItem> items,
  }) = _SingboxOutboundGroup;

  factory SingboxOutboundGroup.fromJson(Map<String, dynamic> json) =>
      _$SingboxOutboundGroupFromJson(json);
}

@freezed
abstract class SingboxOutboundGroupItem with _$SingboxOutboundGroupItem {
  @JsonSerializable(fieldRename: FieldRename.kebab)
  const factory SingboxOutboundGroupItem({
    required String tag,
    @JsonKey(fromJson: ProxyType.fromJson) required ProxyType type,
    required int urlTestDelay,
  }) = _SingboxOutboundGroupItem;

  factory SingboxOutboundGroupItem.fromJson(Map<String, dynamic> json) =>
      _$SingboxOutboundGroupItemFromJson(json);
}

/// 检查指定节点名称是否为自动测速/智能首选节点
bool isAutoSelectNodeTag(String? tag) {
  if (tag == null || tag.isEmpty) return false;
  return tag == '智能首选' || tag.toLowerCase().contains('auto');
}

extension SingboxOutboundGroupItemExt on SingboxOutboundGroupItem {
  /// 是否为自动测速/智能首选节点（既支持 sing-box urltest 类型，又兼容中文名称 "智能首选"）
  bool get isAutoSelect => type == ProxyType.urltest || isAutoSelectNodeTag(tag);
}

