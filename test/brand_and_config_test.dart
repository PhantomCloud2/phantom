import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/base_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Brand Configuration & UI Tests', () {
    test('Nano and Phantom brand configs provide independent attributes', () {
      const nano = NanoBrandConfig();
      expect(nano.appName, 'Nano');
      expect(nano.defaultListenPort, 65532);
      expect(nano.serviceUrls.first, contains('47.76.194.59'));
      expect(nano.defaultChatUrl, contains('47.86.33.31'));
      expect(nano.telegramChannelUrl, contains('KkJpoRlvXbgzZDc1'));
      expect(nano.httpUserAgent, 'Phantom');

      const phantom = PhantomBrandConfig();
      expect(phantom.appName, 'Phantom');
      expect(phantom.defaultListenPort, 65533);
      expect(phantom.serviceUrls.first, contains('8.217.204.148'));
      expect(phantom.defaultChatUrl, contains('8.217.204.148'));
      expect(phantom.telegramChannelUrl, contains('4lJv0rPdfJVjNzQ1'));
      expect(phantom.httpUserAgent, 'Phantom');
    });

    test('BrandUiConfig points to corresponding assets/images subdirectories', () {
      const nanoUi = NanoUiConfig();
      expect(nanoUi.trayIcon, 'assets/images/nano/app-logo.png');
      expect(nanoUi.windowsTrayIcon, 'assets/images/nano/app-logo.ico');
      expect(nanoUi.appLogo, 'assets/images/nano/app-logo.png');
      expect(nanoUi.logoTitle, 'assets/images/nano/logo-t.png');

      const phantomUi = PhantomUiConfig();
      expect(phantomUi.trayIcon, 'assets/images/phantom/app-logo.png');
      expect(phantomUi.windowsTrayIcon, 'assets/images/phantom/app-logo.ico');
      expect(phantomUi.appLogo, 'assets/images/phantom/app-logo.png');
      expect(phantomUi.logoTitle, 'assets/images/phantom/logo-t.png');
    });
  });

  group('Remote BaseConfig Decoding & Safety Tests', () {
    test('handles String JSON response in _validateBaseConfigCandidate defensively', () async {
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options) {
        if (options.path.contains('/guest/comm/config')) {
          return ResponseBody.fromString(
            jsonEncode({
              'status': 'success',
              'message': 'ok',
              'data': {
                'app_description': 'test',
                'app_url': 'https://example.com',
                'email_whitelist_suffix': ['gmail.com'],
                'is_email_verify': 1,
                'is_invite_force': 0,
                'is_recaptcha': 0,
                'logo': null,
                'tos_url': null,
              },
            }),
            200,
            headers: {
              Headers.contentTypeHeader: ['application/octet-stream'],
            },
          );
        } else if (options.path.contains('u.json')) {
          return ResponseBody.fromString(
            jsonEncode({
              'url': 'https://mock-api.com',
              'chatUrl': 'https://mock-chat.com',
            }),
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        }
        return ResponseBody.fromString('', 404);
      });

      final result = await getBaseConfig(
        dio,
        'Phantom/1.0.0 (macOS; 14.0)',
        brand: BrandConfig.nano,
      );

      expect(result['url'], 'https://mock-api.com');
    });

    test('skips candidates that return empty string without unhandled crash', () async {
      final dio = Dio();
      int callCount = 0;
      dio.httpClientAdapter = _MockHttpAdapter((options) {
        if (options.path.contains('u.json')) {
          callCount++;
          if (callCount == 1) {
            return ResponseBody.fromString('', 200);
          }
          return ResponseBody.fromString(
            jsonEncode({'url': 'https://valid-api.com'}),
            200,
            headers: {Headers.contentTypeHeader: ['application/json']},
          );
        } else if (options.path.contains('/guest/comm/config')) {
          return ResponseBody.fromString(
            jsonEncode({
              'status': 'success',
              'message': 'ok',
              'data': {
                'app_description': 'test',
                'app_url': 'https://example.com',
                'email_whitelist_suffix': ['gmail.com'],
                'is_email_verify': 1,
                'is_invite_force': 0,
                'is_recaptcha': 0,
                'logo': null,
                'tos_url': null,
              },
            }),
            200,
            headers: {Headers.contentTypeHeader: ['application/json']},
          );
        }
        return ResponseBody.fromString('', 404);
      });

      final result = await getBaseConfig(
        dio,
        'Phantom/1.0.0 (macOS; 14.0)',
        brand: BrandConfig.nano,
      );

      expect(result['url'], 'https://valid-api.com');
    });
  });

  group('Brand Translation Dynamic Overrides', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'locale': 'zhCn'});
    });

    test('Translation locales configuration provides supported languages', () {
      expect(AppLocale.values, contains(AppLocale.en));
      expect(AppLocale.values, contains(AppLocale.zhCn));
      expect(AppLocale.en.languageCode, 'en');
      expect(AppLocale.zhCn.languageCode, 'zh');
      expect(AppLocale.zhCn.countryCode, 'CN');
    });

    test('Nano brand injection dynamically updates all linked translations in Chinese and English', () async {
      final i18n = I18nManager();
      await i18n.initialize(appName: BrandConfig.nano.appName);

      expect(t.general.appTitle, equals('Nano'));
      expect(t.auth.login.nextLine, equals('使用您的 Nano 账号'));
      expect(t.onboarding.step.one.title, equals('欢迎使用 Nano'));
      expect(t.invite.description, contains('Nano'));
      expect(t.applyAgent.desc, contains('Nano'));
      expect(
        t.applyAgent.note.content(month: 1, minInviteCount: 3),
        contains('Nano'),
      );
      expect(t.settings.support.about.thanks, contains('Nano'));

      await i18n.changeLanguage(AppLocale.en);
      expect(t.general.appTitle, equals('Nano'));
      expect(t.auth.login.nextLine, equals('Using your Nano account'));
      expect(t.onboarding.step.one.title, equals('Welcome to Nano'));
      expect(t.invite.description, contains('Nano'));
      expect(t.applyAgent.desc, contains('Nano'));
    });

    test('Phantom brand injection dynamically updates all linked translations', () async {
      final i18n = I18nManager();
      await i18n.initialize(appName: BrandConfig.phantom.appName);

      expect(t.general.appTitle, equals('Phantom'));
      expect(t.auth.login.nextLine, equals('使用您的 Phantom 账号'));
      expect(t.onboarding.step.one.title, equals('欢迎使用 Phantom'));

      await i18n.changeLanguage(AppLocale.en);
      expect(t.auth.login.nextLine, equals('Using your Phantom account'));
      expect(t.onboarding.step.one.title, equals('Welcome to Phantom'));
    });
  });
}

class _MockHttpAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) handler;
  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}
