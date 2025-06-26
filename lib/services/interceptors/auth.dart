import 'package:dio/dio.dart';

class AuthInterceptor extends Interceptor {
  final Map<String, String> headers;
  const AuthInterceptor({required this.headers});

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    options.queryParameters['t_'] =
        DateTime.now().millisecondsSinceEpoch.toString();

    print('发起请求： ${options.uri}');
    options.data != null ? print('请求参数： ${options.data.toString()}') : null;
    handler.next(options);
  }

  @override
  void onResponse(response, handler) {
    // 在响应返回后做一些处理
    // print('收到响应: ${response.statusCode}');

    return handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401) {
      // token过期处理逻辑
      // 可以在这里实现自动刷新token的逻辑
      // 或者跳转到登录页面
    }
    if (err.response is Map) {
      final String errMsg = err.response?.data['message'] ?? err.message;
      print('[HTTP Interceptor] 请求错误: $errMsg');
    } else {
      print('[HTTP Interceptor] 其他错误: $err');
    }

    // print('具体数据: ${err.toString()}');

    handler.next(err);
  }
}
