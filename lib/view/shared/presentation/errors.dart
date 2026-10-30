import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';

String describeError(Object? error) {
  if (error is AuthExpiredException) {
    return error.message.isNotEmpty ? error.message : t.auth.loginExpired;
  }
  if (error is! OperationException) return error?.toString() ?? '';
  final label = switch (error.kind) {
    FailureKind.network => t.general.netErr,
    FailureKind.timeout => t.general.backendUrlErr,
    FailureKind.cancelled => t.general.cancel,
    FailureKind.loginRequired => t.auth.loginExpired,
    FailureKind.noSubscription => t.connection.noPlanOrExpired,
    FailureKind.trafficExhausted => t.connection.flowUsedUp,
    FailureKind.portInUse => t.proxies.portInUse(
      port: error.parameters['port'] as int? ?? 0,
    ),
    FailureKind.invalidPort => t.settings.connection.invalidPort,
    FailureKind.offlineConfigMissing => t.proxies.offlineConfigEmpty,
    FailureKind.offlineConfigBroken => t.proxies.offlineConfigBroken,
    FailureKind.invalidConfig => t.proxies.fetchConfigFailed,
    FailureKind.permissionDenied => t.proxies.noPermitMsg,
    FailureKind.connectionFailed => t.proxies.connectFailed,
    FailureKind.alreadyAgent => t.applyAgent.alreadyAgent,
    FailureKind.agentRequirements => t.applyAgent.requirements.condition(
      validInviteCount: error.parameters['count'] as int? ?? 0,
      x: error.parameters['remaining'] as int? ?? 0,
    ),
    _ => t.general.reqFail,
  };
  return error.message.isNotEmpty ? '$label: ${error.message}' : label;
}
