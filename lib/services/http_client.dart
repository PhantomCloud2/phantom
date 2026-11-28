import 'dart:io' as dart_io;
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/services.dart';
import 'package:phantom/core/errors/app_exception.dart';

import 'package:phantom/services/interceptors/auth.dart';

class HttpClient {
  final Dio dio;
  final String Function(Uri uri)? findProxy;
  bool _initialized = false;
  HttpClient({
    Dio? dio,
    Future<void> Function(AuthExpiredException)? onSessionExpired,
    this.findProxy,
  }) : dio =
           dio ??
           Dio(
             BaseOptions(
               headers: {'Content-Type': 'application/x-www-form-urlencoded'},
               connectTimeout: const Duration(seconds: 6),
               sendTimeout: const Duration(seconds: 6),
               receiveTimeout: const Duration(seconds: 6),
             ),
           ) {
    this.dio.interceptors.add(
      AuthInterceptor(
        onSessionExpired: onSessionExpired,
        isCurrentSession: (request) {
          final currentAuth = this.dio.options.headers['Authorization'];
          return currentAuth != null &&
              currentAuth.toString().isNotEmpty &&
              request.headers['Authorization'] == currentAuth;
        },
      ),
    );
  }

  /// 补充内置根证书，app 启动时调用一次。
  Future<void> init() async {
    if (_initialized) return;

    final secCtx = dart_io.SecurityContext(withTrustedRoots: true);
    const bundledCerts = [
      'assets/certs/sectigo_root_r46.pem',
      'assets/certs/usertrust_rsa_root.pem',
      'assets/certs/isrg_root_x1.pem',
    ];
    for (final path in bundledCerts) {
      try {
        final bytes = await rootBundle.load(path);
        secCtx.setTrustedCertificatesBytes(bytes.buffer.asUint8List());
      } catch (_) {}
    }

    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = dart_io.HttpClient(context: secCtx);
        client.connectionTimeout = const Duration(seconds: 6);
        if (findProxy != null) {
          client.findProxy = findProxy!;
        }
        return client;
      },
    );
    _initialized = true;
  }

  /// 将桌面端运行中的混合代理端口格式化为 `dart:io` `findProxy` 规则；回环地址始终直连。
  static String formatMixedProxy(Uri uri, int? port) {
    if (port == null || port <= 0 || port > 65535) return 'DIRECT';
    final host = uri.host.toLowerCase();
    if (host.isEmpty ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1') {
      return 'DIRECT';
    }
    return 'PROXY 127.0.0.1:$port; DIRECT';
  }
}

extension DioExceptionExtension on DioException {
  AppException toAppException() {
    final message = extractBackendMessage(response?.data);
    final status = response?.statusCode;
    if ((status == 401 || status == 403) &&
        !requestOptions.path.contains('/passport/')) {
      return AuthExpiredException(message, code: status, originalError: this);
    }
    final kind = switch (type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => FailureKind.timeout,
      DioExceptionType.connectionError => FailureKind.network,
      DioExceptionType.cancel => FailureKind.cancelled,
      _ => FailureKind.request,
    };
    return OperationException(kind, message: message, originalError: this);
  }
}
