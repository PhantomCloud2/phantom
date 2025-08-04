import 'package:dio/dio.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/types/index.dart';
import 'package:phantom/types/invite.dart';
import '../http_client.dart';

class InviteService {
  final _http = HttpClient().dio;

  // 邀请码列表
  Future<NyaResponse<InviteCodeRes>> getInviteCodeList() async {
    try {
      final response = await _http.get(
        '/user/invite/fetch',
      );

      final data = NyaResponse<InviteCodeRes>.fromJson(
        response.data,
        (data) => InviteCodeRes.fromJson(data),
      );

      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 生成邀请码
  Future<NyaResponse<bool>> createInviteCode() async {
    try {
      final response = await _http.get(
        '/user/invite/save',
      );

      final data = NyaResponse<bool>.fromJson(
        response.data,
        (data) => (data),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 划转
  Future<NyaResponse<bool>> transferCommission(String amount) async {
    try {
      final response =
          await _http.post('/user/transfer', data: {'transfer_amount': amount});

      final data = NyaResponse<bool>.fromJson(
        response.data,
        (data) => (data),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 提现
  Future<NyaResponse<bool>> withdrawCommission(
      String withdrawMethod, String withdrawAccount) async {
    try {
      final response = await _http.post('/user/ticket/withdraw', data: {
        'withdraw_method': withdrawMethod,
        'withdraw_account': withdrawAccount
      });

      final data = NyaResponse<bool>.fromJson(
        response.data,
        (data) => (data),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }
}
