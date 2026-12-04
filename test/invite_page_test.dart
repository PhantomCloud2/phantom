import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/state/account.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/my/invite/index.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/nano_transfer_sheet.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/nano_withdraw_sheet.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

import 'support/fakes.dart';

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
      final fakePrefs = InMemoryPreferences();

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

    testWidgets('NanoInvitePage renders 2-column layout across compact and wide desktop widths without overflow',
        (tester) async {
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

      for (final size in const [
        Size(640, 518),
        Size(720, 700),
        Size(860, 660),
        Size(1440, 900),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('invite-${size.width}'),
            overrides: [
              preferencesProvider.overrideWithValue(InMemoryPreferences()),
              inviteControllerProvider
                  .overrideWith((ref) => _FakeInviteController(initialData)),
            ],
            child: TranslationProvider(
              child: const MaterialApp(home: NanoInvitePage()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.invite.pageTitle), findsOneWidget);
        final heroRect = tester.getRect(find.text(t.invite.heroTitle));
        final walletRect = tester.getRect(find.text(t.invite.myCommission));
        expect(walletRect.left, greaterThan(heroRect.right));
        expect(find.text(t.invite.rulesTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'NanoInvitePage renders 2-column layout on 6.82" landscape phone with sidebar and SafeArea insets',
        (tester) async {
      tester.view.physicalSize = const Size(900, 412);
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
      final fakePrefs = InMemoryPreferences();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => fakeController),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(900, 412),
                  padding: EdgeInsets.only(left: 44, right: 32, bottom: 20),
                ),
                child: NanoResponsiveLayout(
                  selectedIndex: 9,
                  currentPath: '/invite',
                  child: NanoInvitePage(),
                ),
              ),
            ),
          ),
        ),
      );

      // NanoSidebar avatar halo runs a continuous ticker, so advance fixed frames.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // 900 - 240 sidebar = 660 (>= 640); left hero and right wallet must sit side-by-side
      final heroRect = tester.getRect(find.text(t.invite.heroTitle));
      final walletRect = tester.getRect(find.text(t.invite.myCommission));
      expect(walletRect.left, greaterThan(heroRect.right));
      expect(find.text(t.invite.rulesTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NanoTransferSheet renders and validates amount correctly',
        (tester) async {
      final initialData = InviteCodeRes(
        codes: [],
        stat: [0, 0, 0, 40, 0, 0],
      );
      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = InMemoryPreferences();
      final fakeStore = FakeGlobalStore();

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
      final fakePrefs = InMemoryPreferences();
      final uC = UserCommonConfig(
        isTelegram: 0,
        telegramDiscussLink: null,
        withdrawMethods: ['USDT', '支付宝'],
        withdrawClose: 0,
        currency: 'CNY',
        currencySymbol: '¥',
        commissionDistributionEnable: 1,
      );
      final fakeStore = FakeGlobalStore(uC: uC);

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
      expect(find.text('赵'), findsOneWidget);
    });

    testWidgets(
        'NanoWithdrawSheet shows limit reached notice when monthly count >= 1',
        (tester) async {
      final initialData = InviteCodeRes(
        codes: [],
        stat: [0, 0, 0, 40, 0, 0, 1], // monthly withdraw count = 1
      );
      final fakeController = _FakeInviteController(initialData);
      final fakePrefs = InMemoryPreferences();
      final uC = UserCommonConfig(
        isTelegram: 0,
        telegramDiscussLink: null,
        withdrawMethods: ['USDT', '支付宝'],
        withdrawClose: 0,
        currency: 'CNY',
        currencySymbol: '¥',
        commissionDistributionEnable: 1,
      );
      final fakeStore = FakeGlobalStore(uC: uC);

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

    testWidgets(
        'NanoWithdrawSheet shows backend minimum commission error instead of reqFail when balance is 0',
        (tester) async {
      const backendMsg = '当前系统要求的最少提现佣金为：¥100CNY';
      final initialData = InviteCodeRes(
        codes: [],
        stat: [0, 0, 0, 40, 0, 0, 0],
      );
      final fakeAccount = _makeWithdrawAccountController();
      final fakeInviteApi = _makeMinCommissionRejectingService(backendMsg);
      final controller = InviteController(
        fakeInviteApi,
        _FakeTicketService(),
        fakeAccount,
        () => 'https://phantom.app',
        () async => throw UnimplementedError(),
      )..state = ResourceState(data: initialData, loading: false);

      final fakePrefs = InMemoryPreferences();
      final fakeStore = FakeGlobalStore(uC: fakeAccount.state.config);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(fakePrefs),
            inviteControllerProvider.overrideWith((ref) => controller),
            globalStoreProvider.overrideWith((ref) => fakeStore),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: Scaffold(
                body: NanoWithdrawSheet(availableBalance: 0),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.invite.withdraw.submit));
      await tester.pumpAndSettle();

      expect(fakeInviteApi.withdrawCalls, 1);
      expect(find.text(backendMsg), findsOneWidget);
      expect(find.text(t.general.reqFail), findsNothing);
    });
  });

  group('InviteController.withdraw tests', () {
    test('forwards withdraw request when commissionBalance is 0 and surfaces backend error',
        () async {
      const backendMsg = '当前系统要求的最少提现佣金为：¥100CNY';
      final fakeAccount = _makeWithdrawAccountController();
      final fakeInviteApi = _makeMinCommissionRejectingService(backendMsg);
      final controller = InviteController(
        fakeInviteApi,
        _FakeTicketService(),
        fakeAccount,
        () => 'https://phantom.app',
        () async => throw UnimplementedError(),
      );

      Object? caught;
      try {
        await controller.withdraw(
          method: 'USDT',
          destination: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
          surname: '',
        );
      } catch (e) {
        caught = e;
      }

      expect(fakeInviteApi.withdrawCalls, 1);
      expect(caught, isA<OperationException>());
      expect(describeError(caught), backendMsg);
    });
  });
}

AccountController _makeWithdrawAccountController() {
  final account = AccountController(_FakeUserService());
  account.state = AccountState(
    user: UserInfo(
      email: 'user@test.com',
      transferEnable: 1000000,
      createdAt: 0,
      banned: 0,
      remindExpire: 0,
      remindTraffic: 0,
      balance: 0,
      commissionBalance: 0,
      uuid: 'uuid',
      avatarUrl: '',
    ),
    config: UserCommonConfig(
      isTelegram: 0,
      telegramDiscussLink: null,
      withdrawMethods: ['USDT', '支付宝'],
      withdrawClose: 0,
      currency: 'CNY',
      currencySymbol: '¥',
      commissionDistributionEnable: 1,
    ),
  );
  return account;
}

_FakeInviteService _makeMinCommissionRejectingService(String message) {
  return _FakeInviteService(
    onWithdraw: (method, account) async {
      throw DioException(
        requestOptions: RequestOptions(path: '/user/ticket/withdraw'),
        response: Response(
          requestOptions: RequestOptions(path: '/user/ticket/withdraw'),
          statusCode: 422,
          data: {
            'status': 'fail',
            'message': message,
            'data': null,
            'error': null,
          },
        ),
        type: DioExceptionType.badResponse,
      ).toAppException();
    },
  );
}

class _FakeInviteService implements InviteService {
  int withdrawCalls = 0;
  final Future<NyaResponse<bool>> Function(String method, String account)?
      onWithdraw;

  _FakeInviteService({this.onWithdraw});

  @override
  Future<NyaResponse<bool>> withdrawCommission(
    String withdrawMethod,
    String withdrawAccount,
  ) async {
    withdrawCalls++;
    if (onWithdraw != null) {
      return onWithdraw!(withdrawMethod, withdrawAccount);
    }
    return NyaResponse(status: 'success', message: 'ok', data: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTicketService implements TicketService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserService implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
