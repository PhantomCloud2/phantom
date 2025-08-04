import 'package:dio/dio.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/types/index.dart';
import 'package:phantom/types/plan.dart';
import '../http_client.dart';

class PlanService {
  final _http = HttpClient().dio;

  // 商品列表
  Future<NyaResponse<Plan>> getPlan(int id) async {
    try {
      final response = await _http.get('/user/plan/fetch', queryParameters: {
        'id': id,
      });
      final data = NyaResponse<Plan>.fromJson(
        response.data,
        (data) => Plan.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  Future<NyaResponse<List<Plan>>> getPlans() async {
    try {
      final response = await _http.get('/user/plan/fetch');
      final data = NyaResponse<List<Plan>>.fromJson(
        response.data,
        (data) => (data as List).map((item) => Plan.fromJson(item)).toList(),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 获取折扣
  Future<NyaResponse<Coupon>> getDiscount(String code, int planId) async {
    try {
      final response = await _http.post('/user/coupon/check', data: {
        'code': code,
        'plan_id': planId,
      });
      final data = NyaResponse<Coupon>.fromJson(
          response.data, (data) => Coupon.fromJson(data));
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 下单
  Future<NyaResponse<String>> createOrder(
      int planId, String period, String? couponCode) async {
    try {
      final response = await _http.post('/user/order/save', data: {
        'plan_id': planId,
        'period': period,
        'coupon_code': couponCode
      });
      final data = NyaResponse<String>.fromJson(
        response.data,
        (data) => data as String,
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }
}
