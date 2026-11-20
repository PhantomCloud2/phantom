import 'dart:convert';

/// 从后端响应数据中提取原始错误信息，支持各类字段与嵌套结构，确保不过滤任何后端返回的错误内容
String extractBackendMessage(dynamic data) {
  if (data == null) return '';
  if (data is String) {
    final trimmed = data.trim();
    if (trimmed.isEmpty) return '';
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        final decoded = jsonDecode(trimmed);
        final nested = extractBackendMessage(decoded);
        if (nested.isNotEmpty) return nested;
      } catch (_) {}
    }
    return trimmed;
  }
  if (data is Map) {
    // 覆盖常见后端接口错误字段（message, msg, error, detail, errorMessage, info, reason 等）
    final direct = data['message'] ??
        data['msg'] ??
        data['error'] ??
        data['detail'] ??
        data['errorMessage'] ??
        data['info'] ??
        data['reason'];
    if (direct != null) {
      final res = extractBackendMessage(direct);
      if (res.isNotEmpty) return res;
    }
    // 处理嵌套校验错误，如 {"errors": {"field": ["错误原因"]}} 或 {"errors": ["错误原因"]}
    final errors = data['errors'];
    if (errors != null) {
      if (errors is Map) {
        for (final val in errors.values) {
          final res = extractBackendMessage(val);
          if (res.isNotEmpty) return res;
        }
      } else if (errors is List && errors.isNotEmpty) {
        final res = extractBackendMessage(errors.first);
        if (res.isNotEmpty) return res;
      } else if (errors is String && errors.trim().isNotEmpty) {
        return errors.trim();
      }
    }
  }
  if (data is List && data.isNotEmpty) {
    return extractBackendMessage(data.first);
  }
  return '';
}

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
  commissionTypeNotEligible,
  agentNotExpired,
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
