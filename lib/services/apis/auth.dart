import 'package:dio/dio.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/types/auth.dart';
import 'package:phantom/types/index.dart';
import '../http_client.dart';

class AuthService {
  final _http = HttpClient().dio;

  Future<NyaResponse<LoginAndRegSuccess>> login(
      String email, String password) async {
    try {
      final response = await _http.post(
        '/passport/auth/login',
        data: {
          'email': email,
          'password': password,
        },
      );
      final r = NyaResponse<LoginAndRegSuccess>.fromJson(
        response.data,
        (data) => LoginAndRegSuccess.fromJson(data),
      );
      return r;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  Future<NyaResponse<LoginAndRegSuccess>> register(
    String email,
    String password,
    String? emailCode,
    String? inviteCode,
    String? key,
  ) async {
    try {
      final response = await _http.post(
        '/passport/auth/register',
        data: {
          'email': email,
          'password': password,
          'email_code': emailCode,
          'invite_code': inviteCode,
          'key': key,
        },
      );
      final r = NyaResponse<LoginAndRegSuccess>.fromJson(
        response.data,
        (data) => LoginAndRegSuccess.fromJson(data),
      );
      return r;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 发送邮箱验证码（间隔60s）
  Future<NyaResponse<SendEmailCode>> sendEmailCode(
      String email, String? key) async {
    try {
      final response = await _http.post(
        '/passport/comm/sendEmailVerify',
        data: {
          'email': email,
          'key': key,
        },
      );
      final r = NyaResponse<SendEmailCode>.fromJson(
        response.data,
        (data) => SendEmailCode.fromJson(data),
      );
      return r;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 重置密码
  Future<NyaResponse<bool>> resetPwd(
    String email,
    String password,
    String emailCode,
    String? key,
  ) async {
    try {
      final response = await _http.post(
        '/passport/auth/forget',
        data: {
          'email': email,
          'password': password,
          'email_code': emailCode,
          'key': key,
        },
      );
      final r = NyaResponse<bool>.fromJson(
        response.data,
        (data) => (data),
      );
      return r;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }
}
