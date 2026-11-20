import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../http_client.dart';

class DeviceService {
  final Dio _http;
  DeviceService(this._http);

  /// 客户端发起连接前设备鉴权，针对网络抖动进行 1 次原位快速重试（4xx业务错误如设备超额立即抛出）
  Future<void> connect(String machineId, {int maxRetries = 1}) async {
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        await _http.post(
          '/user/device/connect',
          data: {'machine_id': machineId},
          options: Options(
            sendTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 8),
          ),
        );
        return;
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;
        // 4xx 属于确定性业务异常（如设备超限、token非法），不进行重试，立即向上抛出
        if (statusCode != null && statusCode >= 400 && statusCode < 500) {
          throw e.toAppException();
        }
        if (attempt == maxRetries) {
          throw e.toAppException();
        }
        await Future.delayed(const Duration(milliseconds: 1500));
      }
    }
  }

  /// 客户端断开连接时释放设备租约（支持传入缓存的 token，确保退出登录已清空全局 Header 时仍能鉴权释放）
  Future<void> disconnect(String machineId, {String? token}) async {
    try {
      await _http.post(
        '/user/device/disconnect',
        data: {'machine_id': machineId},
        options: Options(
          headers: token != null && token.isNotEmpty
              ? {'Authorization': token}
              : null,
          sendTimeout: const Duration(seconds: 2),
          receiveTimeout: const Duration(seconds: 2),
        ),
      );
    } catch (_) {}
  }

  /// 极小压缩/微型心跳上报 ({"m": machineId})，发送时遇网络异常自动原位重试（最多3次）
  Future<bool> heartbeat(
    String machineId, {
    int maxRetries = 2,
    CancelToken? cancelToken,
  }) async {
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      if (cancelToken?.isCancelled == true) return false;
      try {
        final response = await _http.post<void>(
          '/user/device/heartbeat',
          data: {'m': machineId},
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.plain,
            sendTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 8),
            validateStatus: (status) => status != null && status < 500,
          ),
        );
        final status = response.statusCode ?? 200;
        if (status >= 200 && status < 300) {
          debugPrint('[DeviceHeartbeat] 心跳上报成功 (machine_id: $machineId, HTTP $status, attempt: ${attempt + 1})');
          return true;
        }
        if (status == 401 || status == 403) {
          debugPrint('[DeviceHeartbeat] 鉴权失效 (HTTP $status)，中止重试');
          return false;
        }
        debugPrint('[DeviceHeartbeat] 心跳上报非2xx响应: HTTP $status (attempt: ${attempt + 1})');
      } catch (e) {
        if (cancelToken?.isCancelled == true) return false;
        if (e is DioException) {
          final statusCode = e.response?.statusCode;
          if (statusCode == 401 || statusCode == 403) {
            debugPrint('[DeviceHeartbeat] 鉴权失效 (HTTP $statusCode)，中止重试');
            return false;
          }
        }
        debugPrint('[DeviceHeartbeat] 心跳上报第 ${attempt + 1} 次异常: $e');
      }
      if (attempt < maxRetries && cancelToken?.isCancelled != true) {
        await Future.delayed(Duration(seconds: (attempt + 1) * 2));
      }
    }
    return false;
  }
}
