import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/services/http_client.dart';

class PoWService {
  /// 请求服务端题目并在后台子线程计算，返回 "challenge:nonce"
  static Future<String> getPoWToken() async {
    final http = HttpClient().dio;
    final response = await http.get('/passport/comm/powChallenge');
    final data = response.data['data'];
    final String challenge = data['challenge'] as String;
    final int difficulty = (data['difficulty'] as num?)?.toInt() ?? 4;

    // 在独立 Isolate 中计算，主线程 UI 保持丝滑不卡顿
    final int nonce = await compute(_solvePoW, {
      'challenge': challenge,
      'difficulty': difficulty,
    });

    return '$challenge:$nonce';
  }

  static int _solvePoW(Map<String, dynamic> params) {
    final String challenge = params['challenge'] as String;
    final int difficulty = params['difficulty'] as int;
    final target = '0' * difficulty;

    int nonce = 0;
    while (true) {
      final digest = sha256.convert(utf8.encode('$challenge$nonce')).toString();
      if (digest.startsWith(target)) {
        return nonce;
      }
      nonce++;
    }
  }
}
