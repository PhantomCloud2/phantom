import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:phantom/app.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';

class AuthInterceptor extends Interceptor {
  final Map<String, String> headers;
  const AuthInterceptor({required this.headers});

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    options.queryParameters['t_'] =
        DateTime.now().millisecondsSinceEpoch.toString();

    debugPrint('发起请求： ${options.uri}');
    options.data != null
        ? debugPrint('请求参数： ${options.data.toString()}')
        : null;
    handler.next(options);
  }

  @override
  void onResponse(response, handler) {
    // 在响应返回后做一些处理
    // debugPrint('收到响应: ${response.statusCode}');

    return handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    String errMsg = '';
    if (err.response?.data is Map) {
      errMsg =
          err.response?.data['message'] ?? err.message ?? t.general.reqFail;
    } else {
      errMsg = err.message ?? t.general.netErr;
      debugPrint('[HTTP Interceptor] 其他错误: $err');
    }

    if (err.response?.statusCode == 403) {
      // token过期处理逻辑
      debugPrint('[HTTP Interceptor] 401 错误，准备跳转到登录页面');

      // 清除本地存储的token
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('token');

      // 使用WidgetsBinding确保在UI线程中执行跳转
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = navigatorKey.currentContext;
        if (context != null && context.mounted) {
          // 使用GoRouter的正确方法进行路由跳转
          context.go('/auth/login');

          // 显示错误消息
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errMsg.isNotEmpty ? errMsg : t.auth.loginExpired),
              duration: const Duration(seconds: 3),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      });
    }

    debugPrint(
        '[HTTP Interceptor] 请求错误: $errMsg，代码：${err.response?.statusCode}');
    handler.next(err);
  }
}
