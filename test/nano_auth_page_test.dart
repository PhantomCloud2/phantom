import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/auth/login.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/pages/auth/register.dart';
import 'package:phantom/view/nano/pages/auth/reset.dart';
import 'package:phantom/view/nano/widgets/logo_with_orbits.dart';

import 'support/fakes.dart';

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

  Future<void> pumpAuthPage(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          globalStoreProvider.overrideWith(
            (ref) => FakeGlobalStore(isLogin: false),
          ),
        ],
        child: MaterialApp(home: page),
      ),
    );
  }

  group('Nano Auth Legal Footer Tests', () {
    testWidgets('NanoLoginPage renders legal footer inside scrollable area', (tester) async {
      await pumpAuthPage(tester, const NanoLoginPage());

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

    testWidgets('NanoRegisterPage and NanoResetPage do NOT render legal footer', (tester) async {
      for (final page in const [NanoRegisterPage(), NanoResetPage()]) {
        await pumpAuthPage(tester, page);
        expect(findRichTextContaining('用户协议'), findsNothing);
        expect(findRichTextContaining('隐私政策'), findsNothing);
      }
    });

    testWidgets('NanoAuthScaffold hides LogoWithOrbits on desktop and shows on non-desktop', (tester) async {
      await pumpAuthPage(tester, const NanoLoginPage());

      expect(
        find.byType(LogoWithOrbits),
        PlatformUtils.isDesktop ? findsNothing : findsOneWidget,
      );
    });

    testWidgets('NanoLoginPage password toggle switches obscureText state', (tester) async {
      await pumpAuthPage(tester, const NanoLoginPage());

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

    testWidgets('NanoAuthScaffold caps card and submit button width on compact desktop panes (580px)', (tester) async {
      tester.view.physicalSize = const Size(580, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await pumpAuthPage(tester, const NanoLoginPage());
      await tester.pump();

      final btnRect = tester.getRect(find.byType(NanoGradientArrowButton));
      expect(btnRect.width, lessThanOrEqualTo(460.0));
      expect(tester.takeException(), isNull);
    });
  });
}
