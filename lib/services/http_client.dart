import 'package:dio/dio.dart';
import 'package:phantom/services/interceptors/auth.dart';

class HttpClient {
  static final HttpClient _instance = HttpClient._internal();
  late Dio dio;
  Map<String, String> headers = {
    'Content-Type': 'application/x-www-form-urlencoded',
    'Content-Language': 'zh-CN'
  };

  String? token;

  factory HttpClient() {
    return _instance;
  }

  HttpClient._internal() {
    dio = Dio(BaseOptions(
      // baseUrl: 'http://demo.aitbook.me:7001/api/v1',
      headers: headers,
    ));

    dio.interceptors.add(AuthInterceptor());
    dio.options.headers = headers;
  }
}
