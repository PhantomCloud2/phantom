import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/device.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(dynamic data, int statusCode) {
  final str = jsonEncode(data);
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(str)),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('DeviceService heartbeat in-flight retry tests', () {
    test('succeeds on attempt 3 after 2 transient network timeouts', () async {
      var callCount = 0;
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        callCount++;
        if (callCount < 3) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
            error: 'Connection timed out',
          );
        }
        return _jsonResponse({'status': 'ok'}, 200);
      });

      final service = DeviceService(dio);
      final result = await service.heartbeat('test-machine-1', maxRetries: 2);

      expect(result, isTrue);
      expect(callCount, equals(3));
    });

    test('aborts retries immediately when receiving 401 Unauthorized', () async {
      var callCount = 0;
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        callCount++;
        return _jsonResponse({'message': 'Unauthorized'}, 401);
      });

      final service = DeviceService(dio);
      final result = await service.heartbeat('test-machine-2', maxRetries: 2);

      expect(result, isFalse);
      expect(callCount, equals(1));
    });

    test('returns false after all retry attempts are exhausted', () async {
      var callCount = 0;
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        callCount++;
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'Network unreachable',
        );
      });

      final service = DeviceService(dio);
      final result = await service.heartbeat('test-machine-3', maxRetries: 2);

      expect(result, isFalse);
      expect(callCount, equals(3));
    });

    test('aborts immediately when cancelToken is cancelled between retries', () async {
      var callCount = 0;
      final dio = Dio();
      final cancelToken = CancelToken();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        callCount++;
        cancelToken.cancel();
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
          error: 'Connection timed out',
        );
      });

      final service = DeviceService(dio);
      final result = await service.heartbeat(
        'test-machine-cancel',
        maxRetries: 2,
        cancelToken: cancelToken,
      );

      expect(result, isFalse);
      expect(callCount, equals(1));
    });
  });

  group('DeviceService connect in-flight retry tests', () {
    test('succeeds on attempt 2 after transient connection error', () async {
      var callCount = 0;
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        callCount++;
        if (callCount == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
            error: 'Timed out',
          );
        }
        return _jsonResponse({'status': 'ok'}, 200);
      });

      final service = DeviceService(dio);
      await expectLater(
        service.connect('test-machine-4', maxRetries: 1),
        completes,
      );
      expect(callCount, equals(2));
    });

    test('fast-fails on 400 device limit reached without retrying', () async {
      var callCount = 0;
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) async {
        callCount++;
        final resp = Response(
          requestOptions: options,
          statusCode: 400,
          data: {'message': '设备数量已达上限'},
        );
        throw DioException(
          requestOptions: options,
          response: resp,
          type: DioExceptionType.badResponse,
        );
      });

      final service = DeviceService(dio);
      await expectLater(
        () => service.connect('test-machine-5', maxRetries: 2),
        throwsA(isA<AppException>()),
      );
      expect(callCount, equals(1));
    });
  });
}
