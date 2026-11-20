import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('extractBackendMessage tests (不过滤任何后端返回字段)', () {
    test('extracts direct message', () {
      expect(extractBackendMessage({'message': '请等待技术支持回复'}), '请等待技术支持回复');
    });

    test('extracts msg field', () {
      expect(extractBackendMessage({'msg': '工单已关闭'}), '工单已关闭');
    });

    test('extracts error field', () {
      expect(extractBackendMessage({'error': '余额不足'}), '余额不足');
    });

    test('extracts detail field', () {
      expect(extractBackendMessage({'detail': '无权限操作'}), '无权限操作');
    });

    test('extracts nested errors map and list', () {
      expect(
        extractBackendMessage({
          'errors': {
            'email': ['该邮箱已被占用']
          }
        }),
        '该邮箱已被占用',
      );
      expect(
        extractBackendMessage({
          'errors': ['验证码错误']
        }),
        '验证码错误',
      );
    });

    test('extracts unparsed JSON string', () {
      expect(
        extractBackendMessage('{"message": "请等待技术支持回复"}'),
        '请等待技术支持回复',
      );
    });

    test('returns plain text string as-is', () {
      expect(
        extractBackendMessage('Gateway Error 502'),
        'Gateway Error 502',
      );
    });
  });

  group('describeError tests', () {
    test('returns backend message directly without filtering', () {
      const err = OperationException(
        FailureKind.request,
        message: '请等待技术支持回复',
      );
      expect(describeError(err), '请等待技术支持回复');
    });

    test('extracts backend message from DioException response directly', () {
      final dioErr = DioException(
        requestOptions: RequestOptions(path: '/user/ticket/reply'),
        response: Response(
          requestOptions: RequestOptions(path: '/user/ticket/reply'),
          data: {'msg': '请等待技术支持回复'},
          statusCode: 400,
        ),
        type: DioExceptionType.badResponse,
      );
      expect(describeError(dioErr), '请等待技术支持回复');
    });

    test('extracts backend message from nested originalError', () {
      final dioErr = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          data: {'error': '系统繁忙，请稍后再试'},
          statusCode: 500,
        ),
        type: DioExceptionType.badResponse,
      );
      final opErr = OperationException(FailureKind.request, originalError: dioErr);
      expect(describeError(opErr), '系统繁忙，请稍后再试');
    });

    test('returns label when message and backend data are empty', () {
      const err = OperationException(FailureKind.request, message: '');
      expect(describeError(err), '请求失败');
    });

    test('returns network label when network error occurs', () {
      const err = OperationException(FailureKind.network);
      expect(describeError(err), '网络错误');
    });

    test('returns timeout label when timeout occurs', () {
      const err = OperationException(FailureKind.timeout);
      expect(describeError(err), '无法连接至服务器');
    });

    test('handles AuthExpiredException with message and fallback', () {
      const withMsg = AuthExpiredException('自定义失效信息');
      expect(describeError(withMsg), '自定义失效信息');

      const noMsg = AuthExpiredException('');
      expect(describeError(noMsg), '登录过期，请重新登录');
    });

    test('handles non-OperationException objects', () {
      expect(describeError('普通错误字符串'), '普通错误字符串');
      expect(describeError(null), '');
    });
  });

  group('resolveErrorMessage & formatActionError (不过滤后端信息、UI层不拼接)', () {
    test('returns backend error directly without UI-layer prefix concatenation', () {
      const err = OperationException(
        FailureKind.request,
        message: '请等待技术支持回复',
      );
      expect(
        resolveErrorMessage(err, fallback: '发送失败'),
        '请等待技术支持回复',
      );
      expect(
        formatActionError('发送失败', err),
        '请等待技术支持回复',
      );
      expect(
        formatActionError('发送失败: ', err),
        '请等待技术支持回复',
      );
      expect(
        formatActionError(
          '登录失败：',
          const OperationException(FailureKind.request, message: '密码错误'),
        ),
        '密码错误',
      );
    });

    test('returns clean fallback without colon only when error has no backend message', () {
      const err = OperationException(FailureKind.request, message: '');
      expect(resolveErrorMessage(err, fallback: '发送失败'), '发送失败');
      expect(resolveErrorMessage(err, fallback: '登录失败：'), '登录失败');
      expect(formatActionError('关闭失败', err), '关闭失败');
      expect(formatActionError('加载失败', err), '加载失败');
    });

    test('returns network or timeout error directly when no backend message', () {
      const netErr = OperationException(FailureKind.network);
      expect(resolveErrorMessage(netErr, fallback: '发送失败'), '网络错误');
      expect(formatActionError('发送失败', netErr), '网络错误');

      const timeoutErr = OperationException(FailureKind.timeout);
      expect(resolveErrorMessage(timeoutErr, fallback: '发送失败'), '无法连接至服务器');
      expect(formatActionError('发送失败', timeoutErr), '无法连接至服务器');
    });

    test('falls back to reqFail when no fallback provided and message is empty', () {
      const err = OperationException(FailureKind.request, message: '');
      expect(resolveErrorMessage(err), '请求失败');
    });
  });
}
