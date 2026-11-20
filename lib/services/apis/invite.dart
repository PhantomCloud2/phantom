import 'package:dio/dio.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/invite.dart';
import '../http_client.dart';

class InviteService {
  final Dio _http;
  InviteService(this._http);

  // 邀请码列表
  Future<NyaResponse<InviteCodeRes>> getInviteCodeList() async {
    try {
      final response = await _http.get('/user/invite/fetch');

      final data = NyaResponse<InviteCodeRes>.fromJson(
        response.data,
        (data) => InviteCodeRes.fromJson(data),
      );

      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 生成邀请码
  Future<NyaResponse<bool>> createInviteCode() async {
    try {
      final response = await _http.get('/user/invite/save');

      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 划转
  Future<NyaResponse<bool>> transferCommission(String amount) async {
    try {
      final response = await _http.post(
        '/user/transfer',
        data: {'transfer_amount': amount},
      );

      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 提现
  Future<NyaResponse<bool>> withdrawCommission(
    String withdrawMethod,
    String withdrawAccount,
  ) async {
    try {
      final response = await _http.post(
        '/user/ticket/withdraw',
        data: {
          'withdraw_method': withdrawMethod,
          'withdraw_account': withdrawAccount,
        },
      );

      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 代理流量重置
  Future<NyaResponse<Map<String, dynamic>>> resetTraffic() async {
    try {
      final response = await _http.post('/user/agent/resetTraffic');
      final data = NyaResponse<Map<String, dynamic>>.fromJson(
        response.data,
        (data) => (data as Map<String, dynamic>),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }
}
