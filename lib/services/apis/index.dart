import 'package:dio/dio.dart';
import 'package:phantom/models/index.dart';
import '../http_client.dart';

class CommonService {
  final Dio _http;
  CommonService(this._http);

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
      throw e.toAppException();
    }
  }
}
