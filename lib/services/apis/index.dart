import 'package:dio/dio.dart';
import 'package:phantom/types/index.dart';
import '../http_client.dart';

class CommonService {
  final _http = HttpClient().dio;

  // 公共设置
  Future<NyaResponse<CommonConfig>> getCommonConfig() async {
    try {
      final response = await _http.get('/guest/comm/config');
      final data = NyaResponse<CommonConfig>.fromJson(
        response.data,
        (data) => CommonConfig.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? e.message;
      throw errMsg;
    }
  }

  // sb config
  Future<dynamic> getSingboxConfig(String token) async {
    try {
      final response = await _http.get('/client/subscribe',
          queryParameters: {'token': token, 'flag': 'phantom'});
      // final data = NyaResponse<CommonConfig>.fromJson(
      //   response.data,
      //   (data) => CommonConfig.fromJson(data),
      // );
      return response;
    } on DioException catch (e) {
      final errMsg = e.message ?? '';
      throw errMsg;
    }
  }
}
