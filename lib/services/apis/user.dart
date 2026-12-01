import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:phantom/core/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/user.dart';
import '../http_client.dart';

class UserService {
  final Dio _http;
  UserService(this._http);

  // 用户信息
  Future<NyaResponse<UserInfo>> info() async {
    try {
      final response = await _http.get('/user/info');
      final data = NyaResponse<UserInfo>.fromJson(
        response.data,
        (data) => UserInfo.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
    // } on DioException catch (e) {
    //   if (e.response != null) {
    //     final errMsg = e.response?.data['message'] ?? 'Unknown error';
    //     throw Exception(errMsg);
    //   } else {
    //     throw Exception('网络请求失败: ${e}');
    //   }
    // }
  }

  // 用户设置
  Future<NyaResponse<UserCommonConfig>> getUserCommonConfig() async {
    try {
      final response = await _http.get('/user/comm/config');
      final data = NyaResponse<UserCommonConfig>.fromJson(
        response.data,
        (data) => UserCommonConfig.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 订阅信息
  Future<NyaResponse<Subscribe>> getSubscribe() async {
    try {
      final response = await _http.get('/user/getSubscribe');
      final data = NyaResponse<Subscribe>.fromJson(
        response.data,
        (data) => Subscribe.fromJson(data),
      );
      return data;
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 订阅配置文件 + 未解密的原始密文（连接成功后用于写入离线缓存）
  Future<({String raw, Map<String, dynamic> config})> getSubConfigWithRaw(
    String subUrl,
  ) async {
    try {
      // 用 baseUrl 的协议/主机/端口替换 subUrl 的域名部分（Uri 会自动保留 IPv6 的方括号）
      final originalUrl = _http.options.baseUrl;
      final baseUri = Uri.parse(originalUrl);
      final subUri = Uri.parse(subUrl);
      final newSubUrl = Uri(
        scheme: baseUri.scheme,
        userInfo: baseUri.userInfo.isNotEmpty ? baseUri.userInfo : null,
        host: baseUri.host,
        port: baseUri.hasPort ? baseUri.port : null,
        path: subUri.path,
        query: subUri.hasQuery ? subUri.query : null,
      ).toString();

      debugPrint('开始获取配置请求：$newSubUrl');

      final response = await _http.get<String>(
        newSubUrl,
        options: Options(
          responseType: ResponseType.plain,
          connectTimeout: const Duration(seconds: 8),
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );

      final rawBody = (response.data ?? '').trim();

      // 服务器直接返回 base64 密文
      final data = decryptSubConfig(rawBody);
      if (data == null) {
        throw const OperationException(FailureKind.invalidConfig);
      }
      return (raw: rawBody, config: data);
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 订阅密文 -> 配置，解密或解析失败返回 null（在线 / 离线模式共用）
  static Map<String, dynamic>? decryptSubConfig(String rawBody) {
    final decrypted = _tryDecryptAes128(
      rawBody,
      AppCrypto.aesKey,
      AppCrypto.aesIv,
    );
    if (decrypted == null) return null;

    try {
      final data = jsonDecode(decrypted);
      if (data is Map<String, dynamic>) return data;
    } catch (err) {
      debugPrint('订阅配置 JSON 解析失败: $err');
    }
    return null;
  }

  // AES-128-CBC base64 密文解密
  static String? _tryDecryptAes128(String input, String keyStr, String ivStr) {
    try {
      final key = encrypt.Key.fromUtf8(keyStr);
      final iv = encrypt.IV.fromUtf8(ivStr);
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc),
      );

      final encrypted = encrypt.Encrypted.fromBase64(input);
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (err) {
      debugPrint('AES 解密失败: $err');
    }
    return null;
  }

  // 修改密码
  Future<NyaResponse<bool>> changePassword(
    String oldPassword,
    String newPassword,
  ) async {
    try {
      final response = await _http.post(
        '/user/changePassword',
        data: {'old_password': oldPassword, 'new_password': newPassword},
      );
      final data = NyaResponse<bool>.fromJson(response.data, (data) => (data));
      return data;
      // return NyaResponse<void>.fromJson(response.data, (data) => null);
    } on DioException catch (e) {
      throw e.toAppException();
    }
  }

  // 未完成的工单、订单
  Future<NyaResponse<List<int>>> getStat() async {
    try {
      final response = await _http.get('/user/getStat');
      final data = NyaResponse<List<int>>.fromJson(
        response.data,
        (data) => List<int>.from(data),
      );
      return data;
    } on DioException catch (error) {
      throw error.toAppException();
    }
  }

  static const List<String> fallbackAppVersionUrls = [
    'https://35.73.13.150/hoyoverse-api/hsr/player-crash/report',
    'https://[2406:da14:1301:700:8c29:3f1a:6020:3062]/hoyoverse-api/hsr/player-crash/report',
  ];

  static NyaResponse<List<AppVersion>> _parseAppVersionResponse(dynamic raw) {
    final dynamic payload = raw is String ? jsonDecode(raw) : raw;
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('版本检测响应格式错误');
    }
    return NyaResponse<List<AppVersion>>.fromJson(
      payload,
      (data) =>
          (data as List).map((item) => AppVersion.fromJson(item)).toList(),
    );
  }

  // 客户端下载地址（新）
  Future<NyaResponse<List<AppVersion>>> getAppVersion(String token) async {
    try {
      final originalUrl = _http.options.baseUrl;
      final filteredUrl = originalUrl.replaceAll(
        '/api/v1',
        '/hoyoverse-api/hsr/player-crash/report',
      );

      final response = await _http.get(filteredUrl);
      return _parseAppVersionResponse(response.data);
    } on DioException catch (error) {
      throw error.toAppException();
    }
  }

  /// 按顺序尝试多个版本检测地址，任一地址返回合法版本列表即停止。
  Future<NyaResponse<List<AppVersion>>> getAppVersionFromUrls(
    List<String> urls, {
    String? userAgent,
  }) async {
    Object? lastError;
    final options = Options(
      headers: userAgent != null && userAgent.isNotEmpty
          ? {'User-Agent': userAgent}
          : null,
      connectTimeout: const Duration(seconds: 6),
      sendTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
    );
    for (final url in urls) {
      try {
        final response = await _http.get(url, options: options);
        return _parseAppVersionResponse(response.data);
      } on DioException catch (error) {
        lastError = error.toAppException();
        debugPrint('版本检测请求失败 ($url): $lastError');
      } catch (error) {
        lastError = error;
        debugPrint('版本检测解析失败 ($url): $error');
      }
    }
    if (lastError != null) {
      throw lastError;
    }
    throw const OperationException(FailureKind.network);
  }

  // 检查签到状态
  Future<NyaResponse<CheckStatus>> checkInStatus() async {
    try {
      final response = await _http.get('/user/checkinStatus');
      final data = NyaResponse<CheckStatus>.fromJson(
        response.data,
        (data) => CheckStatus.fromJson(data),
      );
      return data;
    } on DioException catch (error) {
      throw error.toAppException();
    }
  }

  // 签到
  Future<NyaResponse<CheckIn>> checkIn() async {
    try {
      final response = await _http.post('/user/checkin');
      final data = NyaResponse<CheckIn>.fromJson(
        response.data,
        (data) => CheckIn.fromJson(data),
      );
      return data;
    } on DioException catch (error) {
      throw error.toAppException();
    }
  }
}
