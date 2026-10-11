import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/http_client.dart' as phantom_http;
import 'package:phantom/types/index.dart';
import 'package:phantom/types/plan.dart';

List<Map<String, dynamic>> getFirstPrice(Plan item) {
  List<Map<String, dynamic>> result = [];
  for (var i in item.toJson().keys) {
    if (periodText.containsKey(i)) {
      if (item.toJson()[i] != null) {
        result.add({'price': item.toJson()[i], 'period': i});
      }
    }
  }
  return result;
}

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
    final qq_ua =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36";
    final response = await dio.getUri(
      uri,
      options: Options(
        headers: {'User-Agent': qq_ua},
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
    NyaResponse<CommonConfig>.fromJson(
      response.data,
      (data) => CommonConfig.fromJson(data),
    );
    return candidate;
  } catch (e) {
    debugPrint('服务地址 ${index + 1} 获取公共配置失败，尝试下一个: $e');
    return null;
  } finally {
    dio.options.baseUrl = oldBaseUrl;
  }
}

Future<Map<String, dynamic>> getBaseConfig({bool useRetryUrls = false}) async {
  List<String> errors = [];

  final dio = phantom_http.HttpClient().dio;
  final urls = useRetryUrls ? retryServiceUrls : serviceUrls;

  // 构建 UA，与 /api 请求相同
  final packageInfo = await PackageInfo.fromPlatform();
  final ua =
      'Phantom/${packageInfo.version} '
      '(${Platform.operatingSystem}; ${Platform.operatingSystemVersion})';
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
  throw BaseConfigException('${t.general.backendUrlErr}\n${errors.join('\n')}');
}

class BaseConfigException implements Exception {
  final String message;
  const BaseConfigException(this.message);

  @override
  String toString() => message;
}

const maxDelay = 5000;
int fakeDelay(int delay) {
  // 如果延迟大于5000或等于0，直接返回原值
  if (delay > maxDelay || delay == 0) return delay;

  if (delay < 22) return delay;

  var result = delay / 4;

  if (result >= 100) return (result / 3).floor();

  if (result >= 200) return (result / 4).floor();

  if (result >= 300) return (result / 5).floor();

  if (result >= 400) return (result / 6).floor();

  if (result >= 500) return (result / 7).floor();

  return result.floor();
}

// 移除国旗emoji
String removeFlagEmojis(String input) {
  // 匹配国旗、旗帜类emoji的正则表达式
  // 包括：🏳️, 🏴, 🏴‍☠️, 🏁, 🚩, 🏳️‍🌈 等
  // 包括 ❇️
  final flagEmojiRegex = RegExp(
    r'[\u{1F1E6}-\u{1F1FF}]{2}|[\u{1F3F3}\u{1F3F4}](?:\u{E0067}\u{E0062}(?:\u{E0065}\u{E006E}\u{E0067}|\u{E0077}\u{E006C}\u{E0073}|\u{E0073}\u{E0063}\u{E0074})\u{E007F}|\u200D\u{1F308})|\u{2747}',
    unicode: true,
  );

  return input.replaceAll(flagEmojiRegex, '');
}

Color getDelayColor(int delay) {
  if (delay > maxDelay || delay == 0) return Colors.red;
  if (fakeDelay(delay) > 120) return Colors.orange;
  return Colors.green;
}

String getDelayText(int delay) {
  return (delay > maxDelay || delay == 0)
      ? t.nodes.timeout
      : '${fakeDelay(delay)} ms';
}

// 检查端口是否已被占用
Future<bool> isPortInUse(int port) async {
  if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) {
    return false;
  }
  try {
    final server = await ServerSocket.bind('0.0.0.0', port, shared: false);
    await server.close();
    return false;
  } catch (_) {
    return true;
  }
}

double authCardWidth(BoxConstraints constraints) {
  if (Platform.isWindows || Platform.isMacOS) {
    final isWideScreen = constraints.maxWidth > 735;
    return isWideScreen
        ? constraints.maxWidth * 0.5
        : constraints.maxWidth * 0.9;
  } else {
    final isWideScreen = constraints.maxWidth > 600;
    return isWideScreen
        ? constraints.maxWidth * 0.5
        : constraints.maxWidth * 0.9;
  }
}
