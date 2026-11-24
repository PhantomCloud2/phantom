// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'singbox_stats.freezed.dart';
part 'singbox_stats.g.dart';

@freezed
abstract class SingboxStats with _$SingboxStats {
  const SingboxStats._();

  @JsonSerializable(fieldRename: FieldRename.kebab)
  const factory SingboxStats({
    required int connectionsIn,
    required int connectionsOut,
    required int uplink,
    required int downlink,
    required int uplinkTotal,
    required int downlinkTotal,
  }) = _SingboxStats;

  factory SingboxStats.fromJson(Map<String, dynamic> json) =>
      _$SingboxStatsFromJson(json);

  String get formattedUplink => _formatTraffic(uplink);
  String get formattedDownlink => _formatTraffic(downlink);
  String get formattedUplinkTotal => _formatTraffic(uplinkTotal);
  String get formattedDownlinkTotal => _formatTraffic(downlinkTotal);

  static String _formatTraffic(int bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    int unitIndex = 0;
    double traffic = bytes.toDouble();

    while (traffic >= 1024 && unitIndex < units.length - 1) {
      traffic /= 1024;
      unitIndex++;
    }

    return '${traffic.toStringAsFixed(2)} ${units[unitIndex]}';
  }
}
