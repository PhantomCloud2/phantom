import 'package:dio/dio.dart';
import 'package:phantom/models/auth.dart';
import 'package:phantom/models/index.dart';
import '../http_client.dart';

class AuthService {
  final Dio _http;
  AuthService(this._http);

  Future<NyaResponse<LoginAndRegSuccess>> login(
    String email,
    String password, {
    String? powKey,
  }) async {
    try {
      final response = await _http.post(
        '/passport/auth/login',
        data: {'email': email, 'password': password, 'pow_key': powKey},
      );
      final r = NyaResponse<LoginAndRegSuccess>.fromJson(
        response.data,
        (data) => LoginAndRegSuccess.fromJson(data),
      );
      return r;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  Future<NyaResponse<LoginAndRegSuccess>> register(
    String email,
    String password,
    String? emailCode,
    String? inviteCode,
    String? key, {
    String? powKey,
  }) async {
    try {
      final response = await _http.post(
        '/passport/auth/register',
        data: {
          'email': email,
          'password': password,
          'email_code': emailCode,
          'invite_code': inviteCode,
          'key': key,
          'pow_key': powKey,
        },
      );
      final r = NyaResponse<LoginAndRegSuccess>.fromJson(
        response.data,
        (data) => LoginAndRegSuccess.fromJson(data),
      );
      return r;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 发送邮箱验证码（间隔60s）
  Future<NyaResponse<SendEmailCode>> sendEmailCode(
    String email,
    String? key, {
    String? scene,
  }) async {
    try {
      final Map<String, dynamic> data = {'email': email, 'key': key};
      if (scene != null && scene.isNotEmpty) {
        data['scene'] = scene;
      }
      final response = await _http.post(
        '/passport/comm/sendEmailVerify',
        data: data,
      );
      final r = NyaResponse<SendEmailCode>.fromJson(
        response.data,
        (data) => SendEmailCode.fromJson(data),
      );
      return r;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 重置密码
  Future<NyaResponse<bool>> resetPwd(
    String email,
    String password,
    String emailCode,
    String? key, {
    String? powKey,
  }) async {
    try {
      final response = await _http.post(
        '/passport/auth/forget',
        data: {
          'email': email,
          'password': password,
          'email_code': emailCode,
          'key': key,
          'pow_key': powKey,
        },
      );
      final r = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return r;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }
}
