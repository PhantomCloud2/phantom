import 'dart:io' as dart_io;
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/services.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/interceptors/auth.dart';

class HttpClient {
  static final HttpClient _instance = HttpClient._internal();
  late Dio dio;
  bool _initialized = false;
  // String? _ctLang;
  factory HttpClient() {
    return _instance;
  }

  Map<String, String> get headers => {
    'Content-Type': 'application/x-www-form-urlencoded',
    // 'Content-Language': _ctLang ?? 'zh-CN',
    // 'User-Agent': 'Phantom/${_packageInfo?.version ?? '1.0.0'} '
    //     '(${Platform.operatingSystem}; ${Platform.operatingSystemVersion})',
  };

  HttpClient._internal() {
    dio = Dio(
      BaseOptions(
        headers: headers,
        connectTimeout: const Duration(seconds: 6),
        sendTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
      ),
    );
    dio.interceptors.add(AuthInterceptor(headers: headers));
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
        return client;
      },
    );
    _initialized = true;
  }
}

extension DioExceptionExtension on DioException {
  String get errorMessage {
    final data = response?.data;
    if (data is Map) {
      return data['message']?.toString() ?? message ?? t.general.serverErr;
    } else if (data is String && data.isNotEmpty) {
      return data;
    }
    return message ?? t.general.serverErr;
  }
}

