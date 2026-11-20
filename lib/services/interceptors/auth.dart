import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/core/errors/app_exception.dart';

class AuthInterceptor extends Interceptor {
  final Future<void> Function(AuthExpiredException)? onSessionExpired;
  final bool Function(RequestOptions)? isCurrentSession;
  AuthInterceptor({this.onSessionExpired, this.isCurrentSession});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.queryParameters['t_'] = DateTime.now().millisecondsSinceEpoch
        .toString();
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final status = err.response?.statusCode;
    final path = err.requestOptions.path;
    if ((status == 401 || status == 403) &&
        !path.contains('/passport/') &&
        !path.contains('/user/device/heartbeat') &&
        !path.contains('/user/device/disconnect') &&
        (isCurrentSession?.call(err.requestOptions) ?? true)) {
      final message = extractBackendMessage(err.response?.data);
      final failure = AuthExpiredException(
        message,
        code: status,
        originalError: err,
      );
      // Invalidation starts synchronously. Release this response before waiting
      // for native shutdown: shutdown may itself be awaiting this request.
      try {
        Future<void>? cleanup;
        try {
          cleanup = onSessionExpired?.call(failure);
        } finally {
          handler.next(err);
        }
        await cleanup;
      } catch (error) {
        debugPrint('Session cleanup failed: $error');
      }
    } else {
      handler.next(err);
    }
  }
}
