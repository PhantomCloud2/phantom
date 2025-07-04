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
      final errMsg = e.response?.data['message'] ?? '服务器错误，请稍后重试';
      throw errMsg;
    }
  }
}
