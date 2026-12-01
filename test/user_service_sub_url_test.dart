import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/core/crypto.dart';
import 'package:phantom/services/apis/user.dart';

import 'support/fakes.dart';

String _encryptConfig(Map<String, dynamic> payload) {
  final key = encrypt.Key.fromUtf8(AppCrypto.aesKey);
  final iv = encrypt.IV.fromUtf8(AppCrypto.aesIv);
  final encrypter = encrypt.Encrypter(
    encrypt.AES(key, mode: encrypt.AESMode.cbc),
  );
  return encrypter.encrypt(jsonEncode(payload), iv: iv).base64;
}

void main() {
  group('UserService.getSubConfigWithRaw', () {
    test('preserves brackets when baseUrl uses an IPv6 literal', () async {
      Uri? requestedUri;
      final payload = {'outbounds': <dynamic>[]};
      final encrypted = _encryptConfig(payload);

      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://[2406:da14:1301:700:eb4c:905f:c9b1:2e71]/api/v1',
        ),
      );
      dio.httpClientAdapter = MockHttpAdapter((options) async {
        requestedUri = options.uri;
        return ResponseBody.fromString(
          encrypted,
          200,
          headers: {
            Headers.contentTypeHeader: ['text/plain'],
          },
        );
      });

      final service = UserService(dio);
      final result = await service.getSubConfigWithRaw(
        'https://old.example.com/api/v1/client/subscribe?token=abc&flag=sing-box',
      );

      expect(
        requestedUri.toString(),
        'https://[2406:da14:1301:700:eb4c:905f:c9b1:2e71]/api/v1/client/subscribe?token=abc&flag=sing-box',
      );
      expect(result.config, equals(payload));
      expect(result.raw, equals(encrypted));
    });

    test('preserves explicit port and omits query when subUrl has no query', () async {
      Uri? requestedUri;
      final encrypted = _encryptConfig({'outbounds': <dynamic>[]});

      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://[2406:da14:1301:700:eb4c:905f:c9b1:2e71]:8443/api/v1',
        ),
      );
      dio.httpClientAdapter = MockHttpAdapter((options) async {
        requestedUri = options.uri;
        return ResponseBody.fromString(encrypted, 200);
      });

      final service = UserService(dio);
      await service.getSubConfigWithRaw('/api/v1/client/subscribe');

      expect(
        requestedUri.toString(),
        'https://[2406:da14:1301:700:eb4c:905f:c9b1:2e71]:8443/api/v1/client/subscribe',
      );
    });

    test('preserves IPv4/domain behavior', () async {
      Uri? requestedUri;
      final encrypted = _encryptConfig({'outbounds': <dynamic>[]});

      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com:8443/api/v1'));
      dio.httpClientAdapter = MockHttpAdapter((options) async {
        requestedUri = options.uri;
        return ResponseBody.fromString(encrypted, 200);
      });

      final service = UserService(dio);
      await service.getSubConfigWithRaw(
        'https://other.example.com/sub?token=xyz',
      );

      expect(
        requestedUri.toString(),
        'https://api.example.com:8443/sub?token=xyz',
      );
    });
  });
}
