import 'package:dartx/dartx.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'singbox_status.freezed.dart';

@freezed
sealed class SingboxStatus with _$SingboxStatus {
  const SingboxStatus._();

  const factory SingboxStatus.stopped({
    SingboxAlert? alert,
    String? message,
  }) = SingboxStopped;
  const factory SingboxStatus.starting() = SingboxStarting;
  const factory SingboxStatus.started() = SingboxStarted;
  const factory SingboxStatus.stopping() = SingboxStopping;

  factory SingboxStatus.fromEvent(dynamic event) {
    if (event is! Map<String, dynamic>) {
      throw Exception("Unexpected event format: $event");
    }

    final status = event['status'] as String?;
    switch (status) {
      case 'Stopped':
        return _createStoppedStatus(event);
      case 'Starting':
        return const SingboxStarting();
      case 'Started':
        return const SingboxStarted();
      case 'Stopping':
        return const SingboxStopping();
      default:
        throw Exception("Unexpected status: $status");
    }
  }

  static SingboxStatus _createStoppedStatus(Map<String, dynamic> event) {
    final alertStr = event['alert'] as String?;
    final messageStr = event['message'] as String?;

    final alert = alertStr != null
        ? SingboxAlert.values.firstOrNullWhere(
            (e) => alertStr.toLowerCase() == e.name.toLowerCase(),
          )
        : null;

    return SingboxStatus.stopped(
      alert: alert,
      message: messageStr,
    );
  }
}

enum SingboxAlert {
  requestVPNPermission,
  requestNotificationPermission,
  emptyConfiguration,
  startCommandServer,
  createService,
  startService;
}
