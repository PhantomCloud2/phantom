import 'package:dio/dio.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/order.dart';
import '../http_client.dart';

class OrderService {
  final Dio _http;
  OrderService(this._http);

  // 订单列表
  Future<NyaResponse<List<Order>>> getOrderList() async {
    try {
      final response = await _http.get('/user/order/fetch');
      final data = NyaResponse<List<Order>>.fromJson(
        response.data,
        (data) => (data as List).map((item) => Order.fromJson(item)).toList(),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 取消订单
  Future<NyaResponse<bool>> cancelOrder(String tradeNo) async {
    try {
      final response = await _http.post(
        '/user/order/cancel',
        data: {'trade_no': tradeNo},
      );
      final data = NyaResponse<bool>.fromJson(
        response.data,
        (data) => data as bool,
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 订单详情
  Future<NyaResponse<Order>> getOrderDetail(String tradeNo) async {
    try {
      final response = await _http.get(
        '/user/order/detail',
        queryParameters: {'trade_no': tradeNo},
      );
      final data = NyaResponse<Order>.fromJson(
        response.data,
        (data) => Order.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 获取支付方式
  Future<NyaResponse<List<Payment>>> getPaymentMethod() async {
    try {
      final response = await _http.get('/user/order/getPaymentMethod');
      final data = NyaResponse<List<Payment>>.fromJson(
        response.data,
        (data) => (data as List).map((item) => Payment.fromJson(item)).toList(),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 支付订单
  Future<CheckOrderResponse> checkOrder(String tradeNo, int method) async {
    try {
      final response = await _http.post(
        '/user/order/checkout',
        data: {'trade_no': tradeNo, 'method': method},
      );
      final data = CheckOrderResponse.fromJson(response.data);
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }
}
