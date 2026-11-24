import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/view/nano/pages/my/invite/index.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/bouncing_button.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_painters.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_theme.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/nano_transfer_sheet.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/nano_withdraw_sheet.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/timeline_step_item.dart';

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  final UserCommonConfig? _uC;
  _FakeGlobalStore({UserCommonConfig? uC}) : _uC = uC;

  @override
  UserCommonConfig? get uC => _uC;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakePreferences implements Preferences {
  final Map<String, dynamic> _storage = {};

  @override
  T read<T>(String key, T fallback) => (_storage[key] as T?) ?? fallback;

  @override
  Future<void> write<T>(String key, T value) async {
    _storage[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _storage.remove(key);
  }
}

class _FakeInviteController extends ResourceController<InviteCodeRes>
    implements InviteController {
  _FakeInviteController(InviteCodeRes initial) : super(() async => initial) {
    state = ResourceState(data: initial, loading: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<InviteCodeRes> refresh() async => state.data!;

  @override
  Future<String?> inviteCode() async => 'PH8K2Q';

  @override
  Future<String?> inviteLink() async => 'https://phantom.app/r/PH8K2Q';

  @override
  Future<String?> downloadLink() async => 'https://phantom.app/download';
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('Invite Page & Components Tests', () {
    testWidgets('Painters render without exceptions', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 136,
                  height: 108,
                  child: CustomPaint(
                    painter: const PiggyBankPainter(
                      rebateRate: 40,
                      rebateText: '返利',
                    ),
                  ),
                ),
                const SizedBox(
                  width: 66,
                  height: 46,
                  child: CustomPaint(painter: CoinsPainter()),
                ),
                const SizedBox(
                  width: 200,
                  height: 60,
                  child: CustomPaint(
                    painter: DashedRRectPainter(color: Colors.purple),
                  ),
                ),
                const LinkOutlineIcon(color: Colors.purple),
                const DownloadOutlineIcon(color: Colors.purple),
              ],
            ),
          ),
        ),
      );

      // Verify that PiggyBankPainter, CoinsPainter, and icons are rendered
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PiggyBankPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is CoinsPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is DashedRRectPainter,
        ),
        findsOneWidget,
      );
      expect(find.byType(LinkOutlineIcon), findsOneWidget);
      expect(find.byType(DownloadOutlineIcon), findsOneWidget);
    });

    testWidgets('InviteThemeColors adapts to light and dark theme', (
      tester,
    ) async {
      late InviteThemeColors lightColors;
      late InviteThemeColors darkColors;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Builder(
            builder: (context) {
              lightColors = InviteThemeColors.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Theme(
            data: ThemeData(brightness: Brightness.dark),
            child: Builder(
              builder: (context) {
                darkColors = InviteThemeColors.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(lightColors.bg, const Color(0xFFF6F3FF));
      expect(lightColors.surface, const Color(0xFFFFFFFF));
      expect(darkColors.bg, const Color(0xFF15112A));
      expect(darkColors.surface, const Color(0xFF1F1936));
    });

    testWidgets('TimelineStepItem renders title, description, and steps', (
      tester,
    ) async {
      const colors = InviteThemeColors(
        bg: Color(0xFFF6F3FF),
        surface: Color(0xFFFFFFFF),
        soft: Color(0xFFF1ECFF),
        ink: Color(0xFF241C3D),
        mute: Color(0xFF7B7395),
        brand: Color(0xFF8458F0),
        brandDark: Color(0xFF6D3FE0),
        line: Color(0xFFEBE5FA),
        heroTop: Color(0xFFE9E0FF),
        btnGrad: LinearGradient(colors: [Colors.purple, Colors.deepPurple]),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TimelineStepItem(
                  step: 1,
                  title: '发送邀请链接',
                  description: '把链接分享给好友。',
                  isLast: false,
                  colors: colors,
                ),
                TimelineStepItem(
                  step: 2,
                  title: '充值后返利到账',
                  description: '好友充值金额的 40% 计入您的佣金余额。',
                  isLast: true,
                  colors: colors,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('发送邀请链接'), findsOneWidget);
      expect(find.text('把链接分享给好友。'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('BouncingButton responds to taps', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BouncingButton(
              onTap: () => tapped = true,
              child: const Text('Tap Me'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap Me'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('NanoInvitePage renders successfully and switches tabs',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [
          InviteCode(
            userId: 1,
            code: 'PH8K2Q',
            pv: 0,
            status: 0,
            createdAt: 0,
            updatedAt: 0,
          ),
        ],
        stat: [0, 0, 0, 40, 0, 0],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = _FakePreferences();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: TranslationProvider(
            child: const MaterialApp(home: NanoInvitePage()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header
      expect(find.text(t.invite.pageTitle), findsOneWidget);
      // Check hero card title
      expect(find.text(t.invite.heroTitle), findsOneWidget);

      // Check tab segment buttons
      expect(find.text(t.invite.tabWeb), findsOneWidget);
      expect(find.text(t.invite.tabApp), findsOneWidget);

      // Initially Web Tab is active
      expect(find.text(t.invite.myInviteLink), findsOneWidget);
      expect(find.text(t.invite.copyInviteLink), findsOneWidget);

      // Tap on App tab
      await tester.tap(find.text(t.invite.tabApp));
      await tester.pumpAndSettle();

      // Now App Tab is active
      expect(find.text(t.invite.myInviteCode), findsOneWidget);
      expect(find.text('PH8K2Q'), findsOneWidget);
      expect(find.text(t.invite.copyDownloadLink), findsOneWidget);

      // Check wallet section
      expect(find.text(t.invite.myCommission), findsOneWidget);
      expect(find.text(t.invite.transfer.title), findsOneWidget);
      expect(find.text(t.invite.withdraw.title), findsOneWidget);
      expect(find.text(t.invite.successfulRecommendations), findsOneWidget);
      expect(find.text(t.invite.totalCommission), findsOneWidget);
    });

    testWidgets('NanoInvitePage adapts to desktop widescreen layout',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [
          InviteCode(
            userId: 1,
            code: 'PH8K2Q',
            pv: 0,
            status: 0,
            createdAt: 0,
            updatedAt: 0,
          ),
        ],
        stat: [0, 0, 0, 40, 0, 0],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = _FakePreferences();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: TranslationProvider(
            child: const MaterialApp(home: NanoInvitePage()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Desktop layout renders both columns and the rules card
      expect(find.text(t.invite.pageTitle), findsOneWidget);
      expect(find.text(t.invite.heroTitle), findsOneWidget);
      expect(find.text(t.invite.myCommission), findsOneWidget);
      expect(find.text(t.invite.rulesTitle), findsOneWidget);
    });

    testWidgets('NanoTransferSheet renders and validates amount correctly',
        (tester) async {
      final initialData = InviteCodeRes(
        codes: [],
        stat: [0, 0, 0, 40, 0, 0],
      );
      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = _FakePreferences();
      final fakeStore = _FakeGlobalStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => fakeController),
            globalStoreProvider.overrideWith((ref) => fakeStore),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: Scaffold(
                body: NanoTransferSheet(availableBalance: 100.0),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check title, available balance and consumption notice
      expect(find.text(t.invite.transfer.title), findsOneWidget);
      expect(find.textContaining('100.00', findRichText: true), findsOneWidget);
      expect(find.text(t.invite.transfer.notice), findsOneWidget);

      // Tap "全部" button
      await tester.tap(find.text(t.invite.transfer.all));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is TextField && w.controller?.text == '100.00',
        ),
        findsOneWidget,
      );

      // Enter amount exceeding balance
      await tester.enterText(find.byType(TextField), '150.00');
      await tester.pumpAndSettle();
      expect(find.text(t.invite.transfer.amountExceededNotice), findsOneWidget);

      // Enter valid amount
      await tester.enterText(find.byType(TextField), '50.00');
      await tester.pumpAndSettle();
      expect(find.text(t.invite.transfer.amountExceededNotice), findsNothing);
    });

    testWidgets(
        'NanoWithdrawSheet renders method selector cards, validates TRC20 and Alipay forms',
        (tester) async {
      final initialData = InviteCodeRes(
        codes: [],
        stat: [0, 0, 0, 40, 0, 0, 0],
      );
      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = _FakePreferences();
      final uC = UserCommonConfig(
        isTelegram: 0,
        telegramDiscussLink: null,
        withdrawMethods: ['USDT', '支付宝'],
        withdrawClose: 0,
        currency: 'CNY',
        currencySymbol: '¥',
        commissionDistributionEnable: 1,
      );
      final fakeStore = _FakeGlobalStore(uC: uC);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => fakeController),
            globalStoreProvider.overrideWith((ref) => fakeStore),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: Scaffold(
                body: NanoWithdrawSheet(availableBalance: 88.50),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check title and balance
      expect(find.text(t.invite.withdraw.title), findsOneWidget);
      expect(find.textContaining('88.50', findRichText: true), findsOneWidget);

      // Check monthly withdraw count (displays count only, without progress bar)
      expect(find.text(t.invite.withdraw.monthlyCountLabel), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text(t.invite.withdraw.monthlyLimitReached), findsNothing);

      // Check method cards
      expect(find.text(t.invite.withdraw.usdtWithdraw), findsOneWidget);
      expect(find.text(t.invite.withdraw.alipayWithdraw), findsOneWidget);

      // USDT is selected by default: TRC20 form shown
      expect(find.text(t.invite.withdraw.walletAddressOnly), findsOneWidget);
      expect(find.text(t.invite.withdraw.networkProtocol), findsOneWidget);

      // Enter invalid TRC20 address
      final trc20Field = find.byType(TextField).first;
      await tester.enterText(trc20Field, 'InvalidTRC20Address');
      await tester.pumpAndSettle();
      expect(find.text(t.invite.withdraw.trc20Error), findsOneWidget);

      // Enter valid TRC20 address (34 chars, starts with T)
      await tester.enterText(
        trc20Field,
        'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
      );
      await tester.pumpAndSettle();
      expect(find.text(t.invite.withdraw.trc20Error), findsNothing);

      // Switch to Alipay by tapping Alipay method card
      await tester.tap(find.text(t.invite.withdraw.alipayWithdraw));
      await tester.pumpAndSettle();

      // Now Alipay form is active
      expect(find.text(t.invite.withdraw.alipayAccount), findsOneWidget);
      expect(find.text(t.invite.withdraw.alipaySurname), findsOneWidget);

      // Enter invalid phone/email
      final accountField = find.byType(TextField).first;
      await tester.enterText(accountField, '12345');
      await tester.pumpAndSettle();
      expect(find.text(t.invite.withdraw.alipayAccountError), findsOneWidget);

      // Enter valid phone number
      await tester.enterText(accountField, '13800138000');
      await tester.pumpAndSettle();
      expect(find.text(t.invite.withdraw.alipayAccountError), findsNothing);

      // Enter surname
      final surnameField = find.byType(TextField).at(1);
      await tester.enterText(surnameField, '赵');
      await tester.pumpAndSettle();
    });

    testWidgets(
        'NanoWithdrawSheet shows limit reached notice when monthly count >= 1',
        (tester) async {
      final initialData = InviteCodeRes(
        codes: [],
        stat: [0, 0, 0, 40, 0, 0, 1], // monthly withdraw count = 1
      );
      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = _FakePreferences();
      final uC = UserCommonConfig(
        isTelegram: 0,
        telegramDiscussLink: null,
        withdrawMethods: ['USDT', '支付宝'],
        withdrawClose: 0,
        currency: 'CNY',
        currencySymbol: '¥',
        commissionDistributionEnable: 1,
      );
      final fakeStore = _FakeGlobalStore(uC: uC);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => fakeController),
            globalStoreProvider.overrideWith((ref) => fakeStore),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: Scaffold(
                body: NanoWithdrawSheet(availableBalance: 88.50),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify count is 1 and limit notice is visible
      expect(find.text(t.invite.withdraw.monthlyCountLabel), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text(t.invite.withdraw.monthlyLimitReached), findsOneWidget);
    });
  });
}
