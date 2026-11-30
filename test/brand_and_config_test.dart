import 'dart:convert';
import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/services/base_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Brand Configuration & UI Tests', () {
    test('Nano and Phantom brand configs provide independent attributes', () {
      const nano = NanoBrandConfig();
      expect(nano.appName, 'Nano');
      expect(nano.defaultListenPort, 65532);
      expect(nano.httpUserAgent, 'Phantom');
      expect(nano.serviceUrls, isNotEmpty);
      expect(nano.defaultChatUrl, isNotEmpty);
      expect(nano.telegramChannelUrl, isNotEmpty);

      const phantom = PhantomBrandConfig();
      expect(phantom.appName, 'Phantom');
      expect(phantom.defaultListenPort, 65533);
      expect(phantom.httpUserAgent, 'Phantom');
      expect(phantom.serviceUrls, isNotEmpty);
      expect(phantom.defaultChatUrl, isNotEmpty);
      expect(phantom.telegramChannelUrl, isNotEmpty);

      expect(nano.serviceUrls.first, isNot(equals(phantom.serviceUrls.first)));
      expect(
        nano.retryServiceUrls,
        equals(['https://nano-api-ykbinffpdg.cn-hongkong.fcapp.run/u.json']),
      );
      expect(
        phantom.retryServiceUrls,
        equals(['https://phantom-api-htvvtklgfi.cn-hongkong.fcapp.run/u.json']),
      );
      expect(nano.defaultChatUrl, isNot(equals(phantom.defaultChatUrl)));
      expect(nano.telegramChannelUrl, isNot(equals(phantom.telegramChannelUrl)));
    });

    test('resolveLaunchSizeForDisplay adapts smoothly from small screens to 4K without looking empty or clipping', () {
      const uiConfig = NanoUiConfig();

      // Null or invalid display size falls back to windowLaunchSize
      expect(
        uiConfig.resolveLaunchSizeForDisplay(null),
        uiConfig.windowLaunchSize,
      );
      expect(
        uiConfig.resolveLaunchSizeForDisplay(Size.zero),
        uiConfig.windowLaunchSize,
      );

      // 1440x805 usable (1440x900 MacBook Air) -> >= 960 so store/checkin/invite/applyAgent use 2-column layout
      final mbaSize = uiConfig.resolveLaunchSizeForDisplay(const Size(1440, 805));
      expect(mbaSize, const Size(1003, 628));
      expect(mbaSize.width - 240, greaterThanOrEqualTo(640));
      expect(mbaSize.width / mbaSize.height, greaterThanOrEqualTo(1.45));

      // 1512x875 usable (14" MacBook Pro)
      final mbp14Size = uiConfig.resolveLaunchSizeForDisplay(const Size(1512, 875));
      expect(mbp14Size, const Size(1012, 638));

      // 1920x1032 usable (1080p desktop or 4K @ 200%) -> compact enough to avoid empty Home margins, >= 1040 for full Checkin 2-col
      final fhdSize = uiConfig.resolveLaunchSizeForDisplay(const Size(1920, 1032));
      expect(fhdSize, const Size(1041, 653));
      expect(fhdSize.width - 240, greaterThanOrEqualTo(800));

      // 2560x1392 usable (2K / 4K @ 150%) -> avoids bloated 1280x860 empty canvas
      final qhdSize = uiConfig.resolveLaunchSizeForDisplay(const Size(2560, 1392));
      expect(qhdSize, const Size(1069, 673));

      // 3840x2112 usable (4K @ 100%) -> capped at 1100x700 so 4 pages get full 2-column without empty Home canvas
      final uhd4kSize = uiConfig.resolveLaunchSizeForDisplay(const Size(3840, 2112));
      expect(uhd4kSize, const Size(1100, 700));
      expect(uhd4kSize.width - 240, greaterThanOrEqualTo(860));

      // 1280x672 usable (small 720p laptop) -> reaches 960px (720px content) for 2-column layout within usable bounds
      final smallSize = uiConfig.resolveLaunchSizeForDisplay(const Size(1280, 672));
      expect(smallSize, const Size(960, 558));
      expect(smallSize.width - 240, greaterThanOrEqualTo(640));
      expect(smallSize.width, lessThanOrEqualTo(1280 * 0.94));
      expect(smallSize.height, lessThanOrEqualTo(672 * 0.94));

      // 1000x600 compact screen -> still secures >= 900px (660px content) for 2-column layout
      final compactScreen = uiConfig.resolveLaunchSizeForDisplay(const Size(1000, 600));
      expect(compactScreen, const Size(900, 523));
      expect(compactScreen.width - 240, greaterThanOrEqualTo(640));
      expect(compactScreen.width, lessThanOrEqualTo(1000 * 0.94));
      expect(compactScreen.height, lessThanOrEqualTo(600 * 0.94));

      // Portrait monitor (1080x1872) -> fits 960px width while preserving landscape proportions
      final portraitSize = uiConfig.resolveLaunchSizeForDisplay(const Size(1080, 1872));
      expect(portraitSize.width, greaterThan(portraitSize.height));
      expect(portraitSize, const Size(960, 662));

      // Ultra-narrow portrait monitor (850x1600) -> falls back below 960 cleanly
      final narrowPortrait = uiConfig.resolveLaunchSizeForDisplay(const Size(850, 1600));
      expect(narrowPortrait.width, greaterThan(narrowPortrait.height));
      expect(narrowPortrait, const Size(799, 551));

      // Tiny display (800x500) -> bounded within 94% usable space without exceeding screen
      final tinyScreen = uiConfig.resolveLaunchSizeForDisplay(const Size(800, 500));
      expect(tinyScreen.width, lessThanOrEqualTo(800 * 0.94));
      expect(tinyScreen.height, lessThanOrEqualTo(500 * 0.94));
    });
  });

  group('Remote BaseConfig Decoding & Safety Tests', () {
    test('handles String JSON response in _validateBaseConfigCandidate defensively', () async {
      final dio = Dio();
      dio.httpClientAdapter = MockHttpAdapter((options) {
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
      dio.httpClientAdapter = MockHttpAdapter((options) {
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
        brand: const _TestBrandConfig(),
      );

      expect(result['url'], 'https://valid-api.com');
    });

    test('fetches retryServiceUrls with standard User-Agent and JSON parsing', () async {
      for (final brand in [BrandConfig.nano, BrandConfig.phantom]) {
        final dio = Dio();
        String? requestedConfigUrl;
        String? requestedConfigUa;
        dio.httpClientAdapter = MockHttpAdapter((options) {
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
              headers: {Headers.contentTypeHeader: ['application/json']},
            );
          }
          requestedConfigUrl = options.uri.toString();
          requestedConfigUa = options.headers['User-Agent'] as String?;
          return ResponseBody.fromString(
            jsonEncode({'url': 'https://retry-api.com'}),
            200,
            headers: {Headers.contentTypeHeader: ['application/json']},
          );
        });

        final result = await getBaseConfig(
          dio,
          'Phantom/1.0.0 (macOS; 14.0)',
          useRetryUrls: true,
          brand: brand,
        );

        expect(requestedConfigUrl, brand.retryServiceUrls.first);
        expect(requestedConfigUa, 'Phantom/1.0.0 (macOS; 14.0)');
        expect(result['url'], 'https://retry-api.com');
      }
    });
  });

  group('Brand Translation Dynamic Overrides', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'locale': 'zhCn'});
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

class _TestBrandConfig extends AppBrandConfig {
  const _TestBrandConfig();

  @override
  String get appName => 'TestBrand';

  @override
  int get defaultListenPort => 65534;

  @override
  List<String> get serviceUrls => const [
        'https://node1.test/u.json',
        'https://node2.test/u.json',
      ];

  @override
  List<String> get retryServiceUrls => const [];

  @override
  String get defaultChatUrl => 'https://chat.test/';

  @override
  String get telegramChannelUrl => 'https://t.me/test';

  @override
  String get aesKey => BrandConfig.aesKey;

  @override
  String get aesIv => BrandConfig.aesIv;
}
