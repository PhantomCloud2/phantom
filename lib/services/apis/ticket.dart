import 'package:dio/dio.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/models/ticket_quota.dart';
import '../http_client.dart';

class TicketService {
  final Dio _http;
  TicketService(this._http);

  // 工单配额
  Future<NyaResponse<TicketQuota>> getTicketQuota() async {
    try {
      final response = await _http.get('/user/ticket/quota');
      final data = NyaResponse<TicketQuota>.fromJson(
        response.data,
        (data) => TicketQuota.fromJson(data as Map<String, dynamic>),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 工单列表
  Future<NyaResponse<List<Ticket>>> getTicketList() async {
    try {
      final response = await _http.get('/user/ticket/fetch');
      final data = NyaResponse<List<Ticket>>.fromJson(
        response.data,
        (data) => (data as List).map((item) => Ticket.fromJson(item)).toList(),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 工单详情
  Future<NyaResponse<Ticket>> getTicket(int id) async {
    try {
      final response = await _http.get(
        '/user/ticket/fetch',
        queryParameters: {"id": id},
      );
      final data = NyaResponse<Ticket>.fromJson(
        response.data,
        (data) => Ticket.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 关闭工单
  Future<NyaResponse<bool>> closeTicket(int id) async {
    try {
      final response = await _http.post('/user/ticket/close', data: {"id": id});
      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 新建工单
  Future<NyaResponse<bool>> createTicket(
    String subject,
    int level,
    String message,
  ) async {
    try {
      final response = await _http.post(
        '/user/ticket/save',
        data: {"subject": subject, "level": level, "message": message},
      );
      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 回复工单
  Future<NyaResponse<bool>> replyTicket(int id, String message) async {
    try {
      final response = await _http.post(
        '/user/ticket/reply',
        data: {"id": id, "message": message},
      );
      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }
}
