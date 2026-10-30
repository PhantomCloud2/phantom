/// 应用统一异常体系
sealed class AppException implements Exception {
  final String message;
  final int? code;
  final dynamic originalError;

  const AppException(this.message, {this.code, this.originalError});

  @override
  String toString() => message;
}

/// Stable application failures. Presentation maps these to localized text.
enum FailureKind {
  network,
  timeout,
  request,
  cancelled,
  loginRequired,
  noSubscription,
  trafficExhausted,
  portInUse,
  invalidPort,
  invalidConfig,
  offlineConfigMissing,
  offlineConfigBroken,
  permissionDenied,
  connectionFailed,
  unsupportedMode,
  busy,
  invalidInput,
  noPaymentMethods,
  invalidPeriod,
  alreadyAgent,
  agentRequirements,
}

class OperationException extends AppException {
  final FailureKind kind;
  final Map<String, Object?> parameters;
  const OperationException(
    this.kind, {
    String message = '',
    this.parameters = const {},
    super.originalError,
  }) : super(message);

  @override
  String toString() => message.isEmpty ? kind.name : message;
}

/// 认证异常（403 登录已失效）
class AuthExpiredException extends AppException {
  const AuthExpiredException(super.message, {super.code, super.originalError});
}
