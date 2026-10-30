import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/models/index.dart';

String _htmlUnescapeLikePython(String input) {
  var output = input
      .replaceAll('&quot;', '"')
      .replaceAll('&#34;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&')
      .replaceAll('&nbsp;', ' ');

  output = output.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (match) {
    return String.fromCharCode(int.parse(match.group(1)!, radix: 16));
  });

  output = output.replaceAllMapped(RegExp(r'&#([0-9]+);'), (match) {
    return String.fromCharCode(int.parse(match.group(1)!));
  });

  return output;
}

Map<String, dynamic> _extractQqShareConfig(String htmlText) {
  final syncDataMatch = RegExp(
    r'window\.syncData\s*=\s*(\{.*?\})\s*;',
    dotAll: true,
  ).firstMatch(htmlText);

  if (syncDataMatch != null) {
    final syncData =
        jsonDecode(syncDataMatch.group(1)!) as Map<String, dynamic>;
    final shareData = syncData['shareData'];
    if (shareData is Map<String, dynamic>) {
      final htmlContent = shareData['html_content'];
      if (htmlContent is String && htmlContent.isNotEmpty) {
        final decoded = _htmlUnescapeLikePython(htmlContent);
        final cleaned = decoded
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'<[^>]+>'), '');
        final targetMatch = RegExp(r'\{[\s\S]*?\}').firstMatch(cleaned);
        if (targetMatch != null) {
          return jsonDecode(targetMatch.group(0)!) as Map<String, dynamic>;
        }
      }
    }
  }

  throw const FormatException('未找到 window.syncData JSON');
}

Future<Map<String, dynamic>> _loadConfigCandidate(
  Dio dio,
  String url,
  String ua,
) async {
  final uri = Uri.parse(url);
  if (uri.host.contains('qq.com')) {
    final qqUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36";
    final response = await dio.getUri(
      uri,
      options: Options(
        headers: {'User-Agent': qqUserAgent},
        connectTimeout: const Duration(seconds: 3),
        sendTimeout: const Duration(seconds: 3),
        receiveTimeout: const Duration(seconds: 3),
      ),
    );
    final body = response.data is String
        ? response.data as String
        : response.data.toString();
    return _extractQqShareConfig(body);
  }

  final response = await dio.getUri(
    uri,
    options: Options(
      headers: {'User-Agent': ua},
      connectTimeout: const Duration(seconds: 3),
      sendTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 3),
    ),
  );
  final data = response.data;
  return data is Map<String, dynamic>
      ? data
      : data is String
      ? jsonDecode(data) as Map<String, dynamic>
      : throw const FormatException('响应数据格式错误');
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
    final rawData = response.data;
    final Map<String, dynamic> jsonMap;
    if (rawData is Map<String, dynamic>) {
      jsonMap = rawData;
    } else if (rawData is String && rawData.trim().isNotEmpty) {
      final decoded = jsonDecode(rawData);
      if (decoded is Map<String, dynamic>) {
        jsonMap = decoded;
      } else {
        throw const FormatException('响应数据不是有效 JSON Map');
      }
    } else {
      throw const FormatException('响应数据为空或格式不正确');
    }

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
  List<String> errors = [];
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
      continue;
    } on SocketException catch (e) {
      debugPrint('服务地址 ${i + 1}: 网络连接失败 - $e');
      // errors.add('服务地址 ${i + 1}: 网络连接失败');
    } on TimeoutException catch (e) {
      debugPrint('服务地址 ${i + 1} 请求超时 - $e');
      errors.add('服务地址 ${i + 1}: 请求超时');
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        debugPrint('服务地址 ${i + 1} 请求超时');
        // errors.add('服务地址 ${i + 1}: 请求超时');
      } else {
        debugPrint('服务地址 ${i + 1} 请求失败 - $e');
        // final status = e.response?.statusCode;
        // final msg = e.message;
        // if (status != null) {
        //   errors.add('服务地址 ${i + 1}: HTTP $status');
        // } else if (msg != null && msg.isNotEmpty) {
        //   errors.add('服务地址 ${i + 1}: $msg');
        // } else {
        //   errors.add('服务地址 ${i + 1}: 请求失败');
        // }
      }
    } on FormatException catch (e) {
      debugPrint('服务地址 ${i + 1} 响应数据格式错误 - $e');
      // errors.add('服务地址 ${i + 1}: 响应数据格式错误');
    } catch (e) {
      debugPrint('服务地址 ${i + 1} 请求失败 - $e');
      // errors.add('服务地址 ${i + 1}: 请求失败');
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
