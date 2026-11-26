import 'package:dio/dio.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';

/// 统一解析展示给用户的错误信息。
/// 1. 优先原样采用后端返回的错误信息（不过滤、不截断、UI 层不进行前缀拼接，如直接展示「请等待技术支持回复」）；
/// 2. 仅当后端未返回具体错误信息时，回退到具体的客户端/网络错误描述或动作兜底文案（如「网络错误」、「发送失败」）。
String describeError(Object? error, {String? fallback}) {
  if (error == null) return '';

  // 1. 若为 DioException，先提取后端返回的原始错误信息
  if (error is DioException) {
    final backendMsg = extractBackendMessage(error.response?.data);
    if (backendMsg.isNotEmpty) return backendMsg;
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => t.general.backendUrlErr,
      DioExceptionType.connectionError => t.general.netErr,
      DioExceptionType.cancel => t.general.cancel,
      _ => _cleanFallback(fallback) ?? t.general.reqFail,
    };
  }

  // 2. 认证失效异常
  if (error is AuthExpiredException) {
    return error.message.trim().isNotEmpty
        ? error.message.trim()
        : t.auth.loginExpired;
  }

  // 3. 若为带有明确 message 的应用异常，直接返回原始信息（不过滤、不拼接）
  if (error is AppException && error.message.trim().isNotEmpty) {
    return error.message.trim();
  }

  // 4. 若为非 OperationException 的异常或字符串，直接转字符串展示
  if (error is! OperationException) {
    final str = error.toString().trim();
    return str.isNotEmpty ? str : (_cleanFallback(fallback) ?? t.general.reqFail);
  }

  // 5. 检查包装的 originalError 中是否有后端返回信息
  if (error.originalError != null) {
    final nested = describeError(error.originalError, fallback: fallback);
    if (nested.isNotEmpty && nested != t.general.reqFail) return nested;
  }

  // 7. 客户端明确的错误类型映射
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
    FailureKind.invalidPeriod => t.store.bill.invalidPeriod,
    FailureKind.noPaymentMethods => t.store.cashier.noPayMethods,
    FailureKind.permissionDenied => t.proxies.noPermitMsg,
    FailureKind.connectionFailed => t.proxies.connectFailed,
    FailureKind.alreadyAgent => t.applyAgent.alreadyAgent,
    FailureKind.commissionTypeNotEligible =>
      t.applyAgent.commissionTypeNotEligible,
    FailureKind.agentNotExpired => t.applyAgent.agentActive,
    FailureKind.agentRequirements => t.applyAgent.requirements.condition(
      validInviteCount: error.parameters['count'] as int? ?? 0,
      x: error.parameters['remaining'] as int? ?? 0,
    ),
    _ => _cleanFallback(fallback) ?? t.general.reqFail,
  };
  return label;
}

String? _cleanFallback(String? fallback) {
  if (fallback == null || fallback.trim().isEmpty) return null;
  return fallback.replaceAll(RegExp(r'[:：]\s*$'), '').trim();
}

/// 别名：统一解析展示错误，底层直接调用 describeError
String resolveErrorMessage(Object? error, {String? fallback}) =>
    describeError(error, fallback: fallback);

/// 兼容动作错误：遵循「UI 层不拼接前缀，只采用后端错误信息」策略
String formatActionError(String action, Object? error) =>
    describeError(error, fallback: action);
