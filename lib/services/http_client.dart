import 'package:dio/dio.dart';
import 'package:phantom/services/interceptors/auth.dart';

class HttpClient {
  static final HttpClient _instance = HttpClient._internal();
  late Dio dio;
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
      ),
    );
    dio.interceptors.add(AuthInterceptor(headers: headers));
  }
}
