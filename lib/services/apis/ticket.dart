import 'package:dio/dio.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/types/index.dart';
import 'package:phantom/types/ticket.dart';
import '../http_client.dart';

class TicketService {
  final _http = HttpClient().dio;

  // 工单列表
  Future<NyaResponse<List<Ticket>>> getTicketList() async {
    try {
      final response = await _http.get(
        '/user/ticket/fetch',
      );
      final data = NyaResponse<List<Ticket>>.fromJson(
        response.data,
        (data) => (data as List).map((item) => Ticket.fromJson(item)).toList(),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 工单详情
  Future<NyaResponse<Ticket>> getTicket(int id) async {
    try {
      final response =
          await _http.get('/user/ticket/fetch', queryParameters: {"id": id});
      final data = NyaResponse<Ticket>.fromJson(
        response.data,
        (data) => Ticket.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      final errMsg = e.response?.data['message'] ?? t.general.serverErr;
      throw errMsg;
    }
  }

  // 关闭工单
  Future<NyaResponse<bool>> closeTicket(int id) async {
    try {
      final response = await _http.post('/user/ticket/close', data: {"id": id});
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

  // 新建工单
  Future<NyaResponse<bool>> createTicket(
      String subject, int level, String message) async {
    try {
      final response = await _http.post('/user/ticket/save',
          data: {"subject": subject, "level": level, "message": message});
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

  // 回复工单
  Future<NyaResponse<bool>> replyTicket(int id, String message) async {
    try {
      final response = await _http
          .post('/user/ticket/reply', data: {"id": id, "message": message});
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
