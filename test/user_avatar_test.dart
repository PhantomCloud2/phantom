import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/view/shared/widgets/user_avatar.dart';

void main() {
  group('displayAvatarUrl presentation tests', () {
    test('QQ email takes top priority and generates qlogo url when numeric', () {
      const user = UserInfo(
        email: '12345678@qq.com',
        transferEnable: 1000,
        createdAt: 1000000,
        banned: 0,
        remindExpire: 0,
        remindTraffic: 0,
        balance: 0,
        commissionBalance: 0,
        uuid: 'test-uuid',
        avatarUrl: 'https://www.loliapi.com/acg/pp/',
      );

      expect(
        user.displayAvatarUrl,
        'https://q1.qlogo.cn/g?b=qq&s=640&nk=12345678',
      );
    });

    test('QQ email with non-numeric alias falls back to loliapi url', () {
      const user = UserInfo(
        email: 'developer@qq.com',
        transferEnable: 1000,
        createdAt: 1000000,
        banned: 0,
        remindExpire: 0,
        remindTraffic: 0,
        balance: 0,
        commissionBalance: 0,
        uuid: 'test-uuid',
        avatarUrl: 'https://cdn.example.com/ignored.png',
      );

      expect(
        user.displayAvatarUrl,
        'https://www.loliapi.com/acg/pp/',
      );
    });

    test('Non-QQ email always returns loliapi.com regardless of backend avatarUrl', () {
      const user = UserInfo(
        email: 'test@gmail.com',
        transferEnable: 1000,
        createdAt: 1000000,
        banned: 0,
        remindExpire: 0,
        remindTraffic: 0,
        balance: 0,
        commissionBalance: 0,
        uuid: 'test-uuid',
        avatarUrl: 'https://cdn.v2ex.com/gravatar/1aedb8d9dc4751e229a335e371db8058',
      );

      // 与 commit dc05e769 逻辑一致，非 QQ 邮箱始终使用 loliapi.com
      expect(user.displayAvatarUrl, 'https://www.loliapi.com/acg/pp/');
    });

    test('VIP QQ email with numeric prefix generates qlogo url', () {
      const user = UserInfo(
        email: '888888@vip.qq.com',
        transferEnable: 1000,
        createdAt: 1000000,
        banned: 0,
        remindExpire: 0,
        remindTraffic: 0,
        balance: 0,
        commissionBalance: 0,
        uuid: 'test-uuid',
        avatarUrl: '',
      );

      expect(
        user.displayAvatarUrl,
        'https://q1.qlogo.cn/g?b=qq&s=640&nk=888888',
      );
    });
  });

  group('Fallback avatar pool tests', () {
    test('contains 6 Meituan fallback images', () {
      expect(fallbackAvatarUrls.length, 6);
      expect(
        fallbackAvatarUrls,
        contains('https://img.meituan.net/content/abbf467649110967325ce6e25af71644124509.jpg'),
      );
    });

    test('getFallbackAvatarUrl randomly selects from pool with session stability', () {
      clearFallbackAvatarCache();
      final url1 = getFallbackAvatarUrl('user1@example.com');
      final url2 = getFallbackAvatarUrl('user1@example.com');
      expect(url1, equals(url2));
      expect(fallbackAvatarUrls, contains(url1));

      final urlRandom = getFallbackAvatarUrl();
      expect(fallbackAvatarUrls, contains(urlRandom));
    });
  });

  group('UserAvatar widget tests', () {
    testWidgets('renders fallback icon when avatarUrl is null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserAvatar(
              avatarUrl: null,
              radius: 24,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    });

    testWidgets('renders custom fallback when provided and avatarUrl is null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserAvatar(
              avatarUrl: null,
              radius: 24,
              fallback: Icon(Icons.star, key: Key('custom_star')),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('custom_star')), findsOneWidget);
    });

    testWidgets('handles network errors gracefully without throwing unhandled exceptions', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserAvatar(
              avatarUrl: 'https://www.loliapi.com/acg/pp/',
              radius: 24,
            ),
          ),
        ),
      );

      // In test environment, network image loading fails; errorBuilder or frameBuilder ensures fallback is displayed
      await tester.pump();
      expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
