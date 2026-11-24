import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/auth/login.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/pages/auth/register.dart';
import 'package:phantom/view/nano/pages/auth/reset.dart';
import 'package:phantom/view/nano/widgets/logo_with_orbits.dart';

class _MockGlobalStore extends ChangeNotifier implements GlobalStore {
  @override
  bool get isOfflineMode => false;

  @override
  bool get isLogin => false;

  @override
  UserInfo? get userInfo => null;

  @override
  CommonConfig? get config => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Finder findRichTextContaining(String pattern) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is RichText && widget.text.toPlainText().contains(pattern),
  );
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('Nano Auth Legal Footer Tests', () {
    testWidgets('NanoAuthScaffold showLegalFooter=false does not render legal footer', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: NanoAuthScaffold(
            title: 'Test Title',
            subtitle: 'Test Subtitle',
            showLegalFooter: false,
            formBody: SizedBox(height: 100),
          ),
        ),
      );

      expect(findRichTextContaining('用户协议'), findsNothing);
      expect(findRichTextContaining('隐私政策'), findsNothing);
    });

    testWidgets('NanoAuthScaffold showLegalFooter=true renders legal footer inside SingleChildScrollView', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: NanoAuthScaffold(
            title: 'Test Title',
            subtitle: 'Test Subtitle',
            showLegalFooter: true,
            formBody: SizedBox(height: 100),
          ),
        ),
      );

      final agreementFinder = findRichTextContaining('用户协议');
      final privacyFinder = findRichTextContaining('隐私政策');

      expect(agreementFinder, findsOneWidget);
      expect(privacyFinder, findsOneWidget);

      // Verify that the legal footer is inside SingleChildScrollView, not fixed outside at bottom
      final scrollViewFinder = find.byType(SingleChildScrollView);
      expect(
        find.descendant(of: scrollViewFinder, matching: agreementFinder),
        findsOneWidget,
      );
      expect(
        find.descendant(of: scrollViewFinder, matching: privacyFinder),
        findsOneWidget,
      );
    });

    testWidgets('NanoLoginPage renders legal footer inside scrollable area', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          ],
          child: const MaterialApp(
            home: NanoLoginPage(),
          ),
        ),
      );

      final agreementFinder = findRichTextContaining('用户协议');
      final privacyFinder = findRichTextContaining('隐私政策');

      expect(agreementFinder, findsOneWidget);
      expect(privacyFinder, findsOneWidget);

      final scrollViewFinder = find.byType(SingleChildScrollView);
      expect(
        find.descendant(of: scrollViewFinder, matching: agreementFinder),
        findsOneWidget,
      );
      expect(
        find.descendant(of: scrollViewFinder, matching: privacyFinder),
        findsOneWidget,
      );
    });

    testWidgets('NanoRegisterPage does NOT render legal footer', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          ],
          child: const MaterialApp(
            home: NanoRegisterPage(),
          ),
        ),
      );

      expect(findRichTextContaining('用户协议'), findsNothing);
      expect(findRichTextContaining('隐私政策'), findsNothing);
    });

    testWidgets('NanoResetPage does NOT render legal footer', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          ],
          child: const MaterialApp(
            home: NanoResetPage(),
          ),
        ),
      );

      expect(findRichTextContaining('用户协议'), findsNothing);
      expect(findRichTextContaining('隐私政策'), findsNothing);
    });

    testWidgets('NanoAuthScaffold hides LogoWithOrbits on desktop and shows on non-desktop', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          ],
          child: const MaterialApp(
            home: NanoLoginPage(),
          ),
        ),
      );

      expect(
        find.byType(LogoWithOrbits),
        PlatformUtils.isDesktop ? findsNothing : findsOneWidget,
      );
    });

    testWidgets('NanoLoginPage password toggle switches obscureText state', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _MockGlobalStore()),
          ],
          child: const MaterialApp(
            home: NanoLoginPage(),
          ),
        ),
      );

      final passwordFieldFinder = find.descendant(
        of: find.byType(NanoFloatingInputField).at(1),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(passwordFieldFinder).obscureText, isTrue);

      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pump();
      expect(tester.widget<TextField>(passwordFieldFinder).obscureText, isFalse);

      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();
      expect(tester.widget<TextField>(passwordFieldFinder).obscureText, isTrue);
    });

    test('resolveNanoEmailWithDomain and validateNanoEmailInput handle whitelist domains', () {
      final config = CommonConfig(
        appDescription: 'Nano',
        appUrl: null,
        emailWhitelistSuffix: const ['gmail.com', 'outlook.com'],
        isEmailVerify: 1,
        isInviteForce: 0,
        isRecaptcha: 0,
        logo: null,
        tosUrl: null,
      );

      expect(
        resolveNanoEmailWithDomain(
          rawText: 'alice',
          config: config,
          selectedDomain: 'outlook.com',
        ),
        'alice@outlook.com',
      );
      expect(
        validateNanoEmailInput('alice', config: config),
        isNull,
      );
      expect(
        validateNanoEmailInput('alice@qq.com', config: config),
        isNotNull,
      );
      expect(
        validateNanoEmailInput('alice@gmail.com', config: config),
        isNull,
      );
    });
  });
}
