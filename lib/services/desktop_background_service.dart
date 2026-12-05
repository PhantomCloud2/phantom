import 'dart:async';
import 'dart:io' as dart_io;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/services.dart';

/// 桌面端次元壁并发测速图源列表（不使用移动端 [myHeroBackgroundUrls]）
const List<String> desktopRandomBackgroundUrls = [
  'https://img.paulzzh.com/touhou/random',
  'https://t.alcy.cc/ycy',
  'https://app.zichen.zone/api/acg/api.php',
  'https://dmoe.cc/random.php',
];

typedef DesktopImageFetcher = Future<Uint8List> Function(
  String url, {
  CancelToken? cancelToken,
});

/// 校验字节流是否为常见图片格式，避免重定向到 HTML/JSON 错误页被误判为成功。
bool isValidDesktopBackgroundImageBytes(Uint8List bytes) {
  if (bytes.length < 12) return false;
  // JPEG: FF D8 FF
  if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return true;
  }
  // GIF87a / GIF89a
  if (bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return true;
  }
  // RIFF....WEBP
  if (bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return true;
  }
  // BMP: BM
  if (bytes[0] == 0x42 && bytes[1] == 0x4D) return true;
  // ISO BMFF (AVIF / HEIC): ....ftyp
  if (bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    return true;
  }
  return false;
}

/// 并发请求多个桌面端随机背景接口，返回最先成功获取的有效图片字节流并取消其余慢速请求。
class DesktopBackgroundService {
  final List<String> urls;
  final String Function(Uri uri)? findProxy;
  final DesktopImageFetcher? _customFetcher;
  Dio? _dio;
  Future<Dio>? _dioInitFuture;
  bool _disposed = false;

  DesktopBackgroundService({
    this.urls = desktopRandomBackgroundUrls,
    this.findProxy,
    DesktopImageFetcher? fetcher,
  }) : _customFetcher = fetcher;

  Future<Dio> _ensureDio() {
    if (_disposed) {
      return Future.error(
        StateError('DesktopBackgroundService has been disposed'),
      );
    }
    if (_dio != null) return Future.value(_dio!);
    return _dioInitFuture ??= _createDio();
  }

  Future<Dio> _createDio() async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        sendTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 12),
        followRedirects: true,
        maxRedirects: 5,
        responseType: ResponseType.bytes,
        headers: const {'Accept': 'image/*,*/*;q=0.8'},
      ),
    );

    final secCtx = dart_io.SecurityContext(withTrustedRoots: true);
    const bundledCerts = [
      'assets/certs/sectigo_root_r46.pem',
      'assets/certs/usertrust_rsa_root.pem',
      'assets/certs/isrg_root_x1.pem',
    ];
    for (final path in bundledCerts) {
      try {
        final bytes = await rootBundle.load(path);
        secCtx.setTrustedCertificatesBytes(bytes.buffer.asUint8List());
      } catch (_) {}
    }

    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = dart_io.HttpClient(context: secCtx);
        client.connectionTimeout = const Duration(seconds: 6);
        if (findProxy != null) {
          client.findProxy = findProxy!;
        }
        return client;
      },
    );

    if (_disposed) {
      dio.close(force: true);
      throw StateError('DesktopBackgroundService has been disposed');
    }
    _dio = dio;
    return dio;
  }

  Future<Uint8List> _defaultFetch(
    String url, {
    CancelToken? cancelToken,
  }) async {
    final dio = await _ensureDio();
    final response = await dio.get<List<int>>(
      url,
      cancelToken: cancelToken,
      options: Options(responseType: ResponseType.bytes),
    );

    final statusCode = response.statusCode ?? 0;
    if (statusCode < 200 || statusCode >= 300) {
      throw StateError('HTTP $statusCode from $url');
    }

    final contentType = response.headers.value('content-type')?.toLowerCase();
    if (contentType != null &&
        contentType.isNotEmpty &&
        !contentType.startsWith('image/') &&
        !contentType.startsWith('application/octet-stream')) {
      throw StateError('Unexpected content-type "$contentType" from $url');
    }

    final raw = response.data;
    if (raw == null || raw.isEmpty) {
      throw StateError('Empty response from $url');
    }
    return raw is Uint8List ? raw : Uint8List.fromList(raw);
  }

  /// 并发连接所有图源，优先返回最快成功的一份图片并取消其他未完成请求；仅在全部失败时抛出异常。
  Future<Uint8List> fetchFastest({
    List<CancelToken>? activeTokensOut,
  }) async {
    if (_disposed) {
      throw StateError('DesktopBackgroundService has been disposed');
    }
    if (urls.isEmpty) {
      throw StateError('No desktop background URLs configured');
    }

    final fetcher = _customFetcher ?? _defaultFetch;
    final completer = Completer<Uint8List>();
    final tokens = <CancelToken>[
      for (var i = 0; i < urls.length; i++) CancelToken(),
    ];
    activeTokensOut?.addAll(tokens);

    var remaining = urls.length;
    final errors = <Object>[];

    void cancelOthers(int winnerIndex) {
      for (var i = 0; i < tokens.length; i++) {
        if (i != winnerIndex && !tokens[i].isCancelled) {
          tokens[i].cancel('Faster background image succeeded');
        }
      }
    }

    for (var i = 0; i < urls.length; i++) {
      final index = i;
      final url = urls[i];
      final token = tokens[i];

      unawaited(() async {
        try {
          final bytes = await fetcher(url, cancelToken: token);
          if (!isValidDesktopBackgroundImageBytes(bytes)) {
            throw StateError('Invalid image bytes from $url');
          }
          if (!completer.isCompleted) {
            completer.complete(bytes);
            cancelOthers(index);
          }
        } catch (error) {
          errors.add(error);
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.completeError(
              StateError('All desktop background sources failed: $errors'),
            );
          }
        }
      }());
    }

    return completer.future;
  }

  void dispose() {
    _disposed = true;
    _dioInitFuture = null;
    _dio?.close(force: true);
    _dio = null;
  }
}
