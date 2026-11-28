import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/models/index.dart';

Map<String, dynamic> _decodeJsonMap(dynamic rawData) {
  if (rawData is Map<String, dynamic>) {
    return rawData;
  }
  if (rawData is String && rawData.trim().isNotEmpty) {
    final decoded = jsonDecode(rawData);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const FormatException('响应数据不是有效 JSON Map');
  }
  throw const FormatException('响应数据为空或格式不正确');
}

Future<Map<String, dynamic>> _loadConfigCandidate(
  Dio dio,
  String url,
  String ua,
) async {
  final response = await dio.get(
    url,
    options: Options(
      headers: {'User-Agent': ua},
      connectTimeout: const Duration(seconds: 3),
      sendTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 3),
    ),
  );
  return _decodeJsonMap(response.data);
}

Future<Map<String, dynamic>?> _validateBaseConfigCandidate(
  Dio dio,
  Map<String, dynamic> candidate,
  int index,
  String ua,
) async {
  final url = candidate['url'];
  if (url is! String || url.isEmpty) {
    debugPrint('服务地址 ${index + 1}: 配置缺少有效 url');
    return null;
  }

  final oldBaseUrl = dio.options.baseUrl;
  dio.options.baseUrl = url;
  try {
    final response = await dio.get(
      '/guest/comm/config',
      options: Options(
        headers: {'User-Agent': ua},
        connectTimeout: const Duration(seconds: 6),
        sendTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
      ),
    );
    final jsonMap = _decodeJsonMap(response.data);

    NyaResponse<CommonConfig>.fromJson(
      jsonMap,
      (data) => CommonConfig.fromJson(data as Map<String, dynamic>),
    );
    return candidate;
  } catch (e) {
    debugPrint('服务地址 ${index + 1} 获取公共配置失败，尝试下一个: $e');
    return null;
  } finally {
    dio.options.baseUrl = oldBaseUrl;
  }
}

Future<Map<String, dynamic>> getBaseConfig(
  Dio dio,
  String ua, {
  bool useRetryUrls = false,
  AppBrandConfig? brand,
}) async {
  final errors = <String>[];
  final activeBrand = brand ?? BrandConfig.current;

  final urls = useRetryUrls
      ? activeBrand.retryServiceUrls
      : activeBrand.serviceUrls;
  for (int i = 0; i < urls.length; i++) {
    try {
      final candidate = await _loadConfigCandidate(dio, urls[i], ua);
      final verified = await _validateBaseConfigCandidate(
        dio,
        candidate,
        i,
        ua,
      );
      if (verified != null) {
        return verified;
      }
    } on SocketException catch (e) {
      debugPrint('服务地址 ${i + 1}: 网络连接失败 - $e');
    } on TimeoutException catch (e) {
      debugPrint('服务地址 ${i + 1} 请求超时 - $e');
      errors.add('服务地址 ${i + 1}: 请求超时');
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        debugPrint('服务地址 ${i + 1} 请求超时');
      } else {
        debugPrint('服务地址 ${i + 1} 请求失败 - $e');
      }
    } on FormatException catch (e) {
      debugPrint('服务地址 ${i + 1} 响应数据格式错误 - $e');
    } catch (e) {
      debugPrint('服务地址 ${i + 1} 请求失败 - $e');
    }
  }

  // 所有URL都失败了
  throw BaseConfigException(errors.join('\n'));
}

class BaseConfigException implements Exception {
  final String message;
  const BaseConfigException(this.message);

  @override
  String toString() => message;
}
