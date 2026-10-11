import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:phantom/core/crypto.dart';
import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/types/index.dart';
import 'package:phantom/types/user.dart';
import '../http_client.dart';

class UserService {
  final _http = HttpClient().dio;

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
      final errMsg = e.errorMessage;
      throw errMsg;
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
      final errMsg = e.errorMessage;
      throw errMsg;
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
      final errMsg = e.errorMessage;
      throw errMsg;
    }
  }

  // 订阅配置文件
  Future<Map<String, dynamic>> getSubConfig(String subUrl) async =>
      (await getSubConfigWithRaw(subUrl)).config;

  // 订阅配置文件 + 未解密的原始密文（连接成功后用于写入离线缓存）
  Future<({String raw, Map<String, dynamic> config})> getSubConfigWithRaw(
    String subUrl,
  ) async {
    try {
      // 获取 baseUrl 的域名部分
      final originalUrl = HttpClient().dio.options.baseUrl;
      final baseUri = Uri.parse(originalUrl);
      final baseDomain =
          '${baseUri.scheme}://${baseUri.host}${baseUri.hasPort ? ':${baseUri.port}' : ''}';

      // 解析 subUrl 并替换域名部分
      final subUri = Uri.parse(subUrl);
      final newSubUrl =
          '$baseDomain${subUri.path}${subUri.hasQuery ? '?${subUri.query}' : ''}';

      debugPrint('开始获取配置请求：$newSubUrl');

      final response = await HttpClient().dio.get<String>(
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
      if (data == null) throw t.general.serverErr;
      return (raw: rawBody, config: data);
    } on DioException catch (e) {
      final errMsg = e.errorMessage;
      throw errMsg;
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
      final errMsg = e.errorMessage;
      throw errMsg;
    }
  }

  // 未完成的工单、订单
  Future<NyaResponse<List<int>>> getStat() async {
    final response = await _http.get('/user/getStat');
    final data = NyaResponse<List<int>>.fromJson(
      response.data,
      (data) => List<int>.from(data),
    );
    return data;
  }

  // 客户端下载地址（旧）
  Future<NyaResponse<AppVersionOld>> getAppVersionOld(String token) async {
    final response = await _http.get(
      '/client/app/getVersion',
      queryParameters: {'token': token},
    );
    final data = NyaResponse<AppVersionOld>.fromJson(
      response.data,
      (data) => AppVersionOld.fromJson(data),
    );
    return data;
  }

  // 客户端下载地址（新）
  Future<NyaResponse<List<AppVersion>>> getAppVersion(String token) async {
    final originalUrl = HttpClient().dio.options.baseUrl;
    final filteredUrl = originalUrl.replaceAll(
      '/api/v1',
      '/hoyoverse-api/hsr/player-crash/report',
    );

    final response = await _http.get(filteredUrl);

    final data = NyaResponse<List<AppVersion>>.fromJson(
      response.data,
      (data) =>
          (data as List).map((item) => AppVersion.fromJson(item)).toList(),
    );
    return data;
  }

  // 检查签到状态
  Future<NyaResponse<CheckStatus>> checkInStatus() async {
    final response = await _http.get('/user/checkinStatus');
    final data = NyaResponse<CheckStatus>.fromJson(
      response.data,
      (data) => CheckStatus.fromJson(data),
    );
    return data;
  }

  // 签到
  Future<NyaResponse<CheckIn>> checkIn() async {
    final response = await _http.post('/user/checkin');
    final data = NyaResponse<CheckIn>.fromJson(
      response.data,
      (data) => CheckIn.fromJson(data),
    );
    return data;
  }
}
