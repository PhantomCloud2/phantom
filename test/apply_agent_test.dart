import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/state/account.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/more/apply_agent.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/phantom/pages/more/features/apply_agent.dart'
    as classic;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

UserInfo _makeUserInfo({
  int? commissionType = 0,
  int? expiredAt,
  int? resetTrafficTimes,
}) {
  return UserInfo(
    email: 'user@test.com',
    transferEnable: 1000000000,
    createdAt: 1000,
    banned: 0,
    remindExpire: 1,
    remindTraffic: 1,
    expiredAt: expiredAt,
    balance: 0,
    commissionBalance: 0,
    uuid: 'uuid-test',
    avatarUrl: '',
    commissionType: commissionType,
    resetTrafficTimes: resetTrafficTimes,
  );
}

Subscribe _makeSubscribe({
  int u = 2048,
  int d = 1024,
  int? expiredAt,
}) {
  return Subscribe(
    planId: 1,
    token: 'sub-token',
    expiredAt: expiredAt,
    u: u,
    d: d,
    transferEnable: 1000000000,
    email: 'user@test.com',
    uuid: 'uuid-test',
    plan: null,
    subscribeUrl: 'https://example.com/sub',
    resetDay: 1,
  );
}

class _FakeInviteController extends ResourceController<InviteCodeRes>
    implements InviteController {
  int applyCalls = 0;
  int renewCalls = 0;
  int resetCalls = 0;
  final Future<int?> Function()? onResetTraffic;

  _FakeInviteController(InviteCodeRes initial, {this.onResetTraffic})
      : super(() async => initial) {
    state = ResourceState(data: initial, loading: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  int get validInviteCount => state.data?.stat.validReferralCount ?? 0;

  @override
  bool get eligibleForAgent =>
      validInviteCount >= AgentPolicy.requiredReferrals;

  @override
  Future<void> refreshEligibility() async {}

  @override
  Future<void> applyForAgent() async {
    applyCalls++;
  }

  @override
  Future<void> renewAgent() async {
    renewCalls++;
  }

  @override
  Future<int?> resetTraffic() async {
    resetCalls++;
    if (onResetTraffic != null) {
      return onResetTraffic!();
    }
    return null;
  }
}

class _FakeGlobalStore extends FakeGlobalStore {
  _FakeGlobalStore({super.userInfo, super.sub})
    : super(
        isLogin: true,
        isOfflineMode: false,
        subRemainingDays: 30,
        flowData: const {'totalFlow': 10.0, 'usedFlow': 0.0, 'remainFlow': 10.0},
      );

  void updateTrafficReset({required int resetTrafficTimes}) {
    final currentUser = userInfo;
    if (currentUser != null) {
      userInfo = _makeUserInfo(
        commissionType: currentUser.commissionType,
        expiredAt: currentUser.expiredAt,
        resetTrafficTimes: resetTrafficTimes,
      );
    }
    final currentSub = sub;
    if (currentSub != null) {
      sub = _makeSubscribe(
        u: 0,
        d: 0,
        expiredAt: currentSub.expiredAt,
      );
    }
    notifyListeners();
  }
}

class _FakeTicketService implements TicketService {
  final List<(String subject, int level, String message)> createdTickets = [];
  List<Ticket> tickets;

  _FakeTicketService({List<Ticket>? tickets}) : tickets = tickets ?? [];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<NyaResponse<List<Ticket>>> getTicketList() async {
    return NyaResponse<List<Ticket>>(
      status: 'success',
      message: '',
      data: tickets,
    );
  }

  @override
  Future<NyaResponse<bool>> createTicket(
    String subject,
    int level,
    String message,
  ) async {
    createdTickets.add((subject, level, message));
    return NyaResponse<bool>(
      status: 'success',
      message: '',
      data: true,
    );
  }
}

class _FakeInviteService implements InviteService {
  InviteCodeRes inviteData;
  Map<String, dynamic> resetResult;
  final void Function()? onReset;

  _FakeInviteService({
    required this.inviteData,
    Map<String, dynamic>? resetResult,
    this.onReset,
  }) : resetResult = resetResult ?? {'reset_traffic_times': 1, 'remaining': 1};

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<NyaResponse<InviteCodeRes>> getInviteCodeList() async {
    return NyaResponse<InviteCodeRes>(
      status: 'success',
      message: '',
      data: inviteData,
    );
  }

  @override
  Future<NyaResponse<Map<String, dynamic>>> resetTraffic() async {
    onReset?.call();
    return NyaResponse<Map<String, dynamic>>(
      status: 'success',
      message: '',
      data: resetResult,
    );
  }
}

class _FakeUserService implements UserService {
  UserInfo userInfo;
  Subscribe subscribe;
  bool failInfo = false;
  bool failSubscribe = false;

  _FakeUserService({
    required this.userInfo,
    Subscribe? subscribe,
  }) : subscribe = subscribe ?? _makeSubscribe(expiredAt: userInfo.expiredAt);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<NyaResponse<UserInfo>> info() async {
    if (failInfo) {
      throw const OperationException(FailureKind.network);
    }
    return NyaResponse<UserInfo>(
      status: 'success',
      message: '',
      data: userInfo,
    );
  }

  @override
  Future<NyaResponse<Subscribe>> getSubscribe() async {
    if (failSubscribe) {
      throw const OperationException(FailureKind.network);
    }
    return NyaResponse<Subscribe>(
      status: 'success',
      message: '',
      data: subscribe,
    );
  }
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('UserAgentStatusExtension unit tests', () {
    test('checks isAgent, canApplyCommissionType and isExpiredAt edge cases', () {
      final now = DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000);

      final defaultUser = _makeUserInfo(commissionType: 0, expiredAt: null);
      expect(defaultUser.isAgent, isFalse);
      expect(defaultUser.canApplyCommissionType, isTrue);
      expect(defaultUser.isExpiredAt(now), isFalse);

      final nullTypeUser = _makeUserInfo(commissionType: null, expiredAt: null);
      expect(nullTypeUser.isAgent, isFalse);
      expect(nullTypeUser.canApplyCommissionType, isTrue);

      final firstOrderUser = _makeUserInfo(commissionType: 2, expiredAt: null);
      expect(firstOrderUser.isAgent, isFalse);
      expect(firstOrderUser.canApplyCommissionType, isFalse);

      final expiredZeroAgent = _makeUserInfo(commissionType: 1, expiredAt: 0);
      expect(expiredZeroAgent.isAgent, isTrue);
      expect(expiredZeroAgent.canApplyCommissionType, isFalse);
      expect(expiredZeroAgent.isExpiredAt(now), isTrue);

      final expiredPastAgent =
          _makeUserInfo(commissionType: 1, expiredAt: 1700000000);
      expect(expiredPastAgent.isExpiredAt(now), isTrue);

      final activeAgent =
          _makeUserInfo(commissionType: 1, expiredAt: 1700000001);
      expect(activeAgent.isExpiredAt(now), isFalse);

      final permanentAgent = _makeUserInfo(commissionType: 1, expiredAt: null);
      expect(permanentAgent.isExpiredAt(now), isFalse);
    });
  });

  group('InviteController unit tests', () {
    InviteController buildController({
      required UserInfo userInfo,
      required int validReferrals,
      _FakeUserService? userServiceOverride,
      _FakeTicketService? ticketService,
      _FakeInviteService? inviteService,
      AccountController? accountOverride,
    }) {
      final userService =
          userServiceOverride ?? _FakeUserService(userInfo: userInfo);
      final account = accountOverride ?? AccountController(userService);
      final invites = inviteService ??
          _FakeInviteService(
            inviteData: InviteCodeRes(
              codes: [],
              stat: [validReferrals, 0, 0, 40, 0, validReferrals],
            ),
          );
      return InviteController(
        invites,
        ticketService ?? _FakeTicketService(),
        account,
        () => 'https://example.com',
        () => throw UnimplementedError(),
      );
    }

    test('applyForAgent rejects commissionType == 2 even with >= 50 referrals', () async {
      final tickets = _FakeTicketService();
      final controller = buildController(
        userInfo: _makeUserInfo(commissionType: 2),
        validReferrals: 80,
        ticketService: tickets,
      );

      await expectLater(
        controller.applyForAgent(),
        throwsA(
          isA<OperationException>().having(
            (e) => e.kind,
            'kind',
            FailureKind.commissionTypeNotEligible,
          ),
        ),
      );
      expect(tickets.createdTickets, isEmpty);
    });

    test('applyForAgent creates ticket when commissionType == 0 and >= 50 referrals',
        () async {
      final tickets = _FakeTicketService();
      final controller = buildController(
        userInfo: _makeUserInfo(commissionType: 0),
        validReferrals: 50,
        ticketService: tickets,
      );

      await controller.applyForAgent();
      expect(tickets.createdTickets.length, 1);
      expect(tickets.createdTickets.first.$1, '[代理申请] 本工单由系统发出');
    });

    test('renewAgent handles expiredAt == 0 and rejects active agents', () async {
      final tickets = _FakeTicketService();
      final expiredController = buildController(
        userInfo: _makeUserInfo(commissionType: 1, expiredAt: 0),
        validReferrals: 50,
        ticketService: tickets,
      );

      await expiredController.renewAgent();
      expect(tickets.createdTickets.length, 1);
      expect(tickets.createdTickets.first.$1, '[代理续费] 本工单由系统发出');

      final futureSec =
          DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/
              1000;
      final activeController = buildController(
        userInfo: _makeUserInfo(commissionType: 1, expiredAt: futureSec),
        validReferrals: 80,
        ticketService: tickets,
      );

      await expectLater(
        activeController.renewAgent(),
        throwsA(
          isA<OperationException>().having(
            (e) => e.kind,
            'kind',
            FailureKind.agentNotExpired,
          ),
        ),
      );
    });

    test('resetTraffic updates local usage count immediately without setting loading',
        () async {
      final futureSec =
          DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/
              1000;
      final initialUser = _makeUserInfo(
        commissionType: 1,
        expiredAt: futureSec,
        resetTrafficTimes: 0,
      );
      final userService = _FakeUserService(
        userInfo: initialUser,
        subscribe: _makeSubscribe(u: 4096, d: 2048, expiredAt: futureSec),
      );
      final account = AccountController(userService);
      await account.fetchUserInfo();
      await account.fetchSubscription();
      expect(account.state.subscription!.u, 4096);

      // Even if post-reset refresh requests fail, recordTrafficReset updates local state immediately.
      userService.failInfo = true;
      userService.failSubscribe = true;

      final controller = buildController(
        userInfo: initialUser,
        validReferrals: 520,
        userServiceOverride: userService,
        accountOverride: account,
        inviteService: _FakeInviteService(
          inviteData: InviteCodeRes(
            codes: [],
            stat: [520, 0, 0, 40, 0, 520],
          ),
          resetResult: {'reset_traffic_times': 1, 'remaining': 1},
          onReset: () {
            userService.userInfo = _makeUserInfo(
              commissionType: 1,
              expiredAt: futureSec,
              resetTrafficTimes: 1,
            );
            userService.subscribe =
                _makeSubscribe(u: 0, d: 0, expiredAt: futureSec);
          },
        ),
      );
      expect(controller.state.loading, isFalse);

      final remaining = await controller.resetTraffic();
      expect(remaining, 1);
      expect(controller.state.loading, isFalse);
      expect(account.state.user?.resetTrafficTimes, 1);
      expect(account.state.subscription?.u, 0);
      expect(account.state.subscription?.d, 0);
    });
  });

  group('NanoApplyAgentPage UI and Alignment Tests', () {
    Widget buildTestPage({
      required _FakeInviteController controller,
      required _FakeGlobalStore store,
      required _FakeTicketService ticketService,
    }) {
      return ProviderScope(
        overrides: [
          inviteControllerProvider.overrideWith((ref) => controller),
          globalStoreProvider.overrideWith((ref) => store),
          ticketServiceProvider.overrideWithValue(ticketService),
        ],
        child: TranslationProvider(
          child: const MaterialApp(
            home: NanoApplyAgentPage(),
          ),
        ),
      );
    }

    testWidgets(
        'renders all 4 sections accurately in mobile view when not met (32 referrals)',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [32, 0, 0, 40, 0, 32],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 0),
      );
      final fakeTicketService = _FakeTicketService();

      await tester.pumpWidget(
        buildTestPage(
          controller: fakeController,
          store: fakeStore,
          ticketService: fakeTicketService,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Hero Header
      expect(find.text(t.applyAgent.pageTitle), findsAtLeastNWidgets(1));
      expect(find.text(t.applyAgent.heroSubtitle(count: 50)), findsOneWidget);

      // 2. Section: 申请进度
      expect(find.text(t.applyAgent.progress.title), findsOneWidget);
      expect(find.text(t.applyAgent.progress.invitedLabel), findsOneWidget);
      expect(find.text('32'), findsOneWidget);
      expect(find.text(' / 50 人'), findsOneWidget);
      expect(find.text(t.applyAgent.progress.needMore), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
      expect(find.text(t.applyAgent.notMeetCondition), findsOneWidget);

      // 3. Section: 代理专属权益
      expect(find.text(t.applyAgent.exclusiveBenefits.title), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);

      // 4. Section: 流量重置
      expect(find.text(t.applyAgent.trafficReset.title), findsOneWidget);
      expect(find.text(t.applyAgent.trafficReset.unlockNeed(need: 168)),
          findsOneWidget);
      expect(find.text(t.applyAgent.trafficReset.resetButtonLocked(need: 168)),
          findsOneWidget);

      // 5. Section: 代理权益说明
      expect(find.text(t.applyAgent.instructions.title), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) =>
            w is RichText &&
            w.text.toPlainText().contains(t.applyAgent.instructions.warmTip)),
        findsOneWidget,
      );

      // Tap on disabled apply button triggers toast and shake feedback
      await tester.tap(find.text(t.applyAgent.notMeetCondition));
      await tester.pump();
      expect(
        find.text(t.applyAgent.progress.notMetToast(remaining: 18)),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'blocks commissionType == 2 (首次返利) even when >= 50 referrals',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [520, 0, 0, 40, 0, 520],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 2),
      );

      await tester.pumpWidget(
        buildTestPage(
          controller: fakeController,
          store: fakeStore,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.applyAgent.notMeetCondition), findsOneWidget);
      expect(find.text(t.applyAgent.applyButton), findsNothing);
      expect(find.text(t.applyAgent.trafficReset.agentOnly), findsOneWidget);

      await tester.tap(find.text(t.applyAgent.notMeetCondition));
      await tester.pump();
      expect(find.text(t.applyAgent.commissionTypeNotEligible), findsOneWidget);
      expect(fakeController.applyCalls, 0);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('renders qualified state (520 referrals) for commissionType == 0 applying',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [520, 0, 0, 40, 0, 520],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 0),
      );

      await tester.pumpWidget(
        buildTestPage(
          controller: fakeController,
          store: fakeStore,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.applyAgent.progress.readyTag), findsOneWidget);
      expect(find.text(t.applyAgent.applyButton), findsOneWidget);
      expect(find.text(t.applyAgent.trafficReset.agentOnly), findsOneWidget);

      await tester.tap(find.text(t.applyAgent.applyButton));
      await tester.pump();
      expect(fakeController.applyCalls, 1);
      expect(find.text(t.applyAgent.progress.submittedToast), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(t.applyAgent.progress.inReview), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'expired agent (expiredAt == 0 and 520 referrals) allows renewal and blocks traffic reset',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [520, 0, 0, 40, 0, 520],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 1, expiredAt: 0),
        sub: _makeSubscribe(u: 1024, d: 0, expiredAt: 0),
      );

      await tester.pumpWidget(
        buildTestPage(
          controller: fakeController,
          store: fakeStore,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      // Expired agent with >= 50 referrals shows renewButton
      expect(find.text(t.applyAgent.progress.readyTag), findsOneWidget);
      expect(find.text(t.applyAgent.renewButton), findsOneWidget);

      // Tap on renew button sends ticket and enters review status
      await tester.tap(find.text(t.applyAgent.renewButton));
      await tester.pump();
      expect(fakeController.renewCalls, 1);
      expect(find.text(t.applyAgent.progress.renewSubmittedToast), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(t.applyAgent.progress.renewInReview), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));

      // Traffic reset requires renewal first when subscription is expired
      await tester.scrollUntilVisible(
        find.text(t.applyAgent.trafficReset.renewRequired),
        200,
      );
      await tester.tap(find.text(t.applyAgent.trafficReset.renewRequired));
      await tester.pump();
      expect(fakeController.resetCalls, 0);
      expect(
        find.text(t.applyAgent.trafficReset.renewRequiredToast),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('expired agent with < 50 referrals shows notMetRenewToast',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [32, 0, 0, 40, 0, 32],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 1, expiredAt: 1000),
      );

      await tester.pumpWidget(
        buildTestPage(
          controller: fakeController,
          store: fakeStore,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.applyAgent.notMeetCondition), findsOneWidget);
      await tester.tap(find.text(t.applyAgent.notMeetCondition));
      await tester.pump();
      expect(
        find.text(t.applyAgent.progress.notMetRenewToast(remaining: 18)),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'active agent with zero used traffic shows noUsedTrafficToast without calling API',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final futureSec =
          DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/
              1000;
      final initialData = InviteCodeRes(
        codes: [],
        stat: [520, 0, 0, 40, 0, 520],
      );

      final zeroTrafficStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(
          commissionType: 1,
          expiredAt: futureSec,
          resetTrafficTimes: 0,
        ),
        sub: _makeSubscribe(u: 0, d: 0, expiredAt: futureSec),
      );
      final zeroController = _FakeInviteController(initialData);

      await tester.pumpWidget(
        buildTestPage(
          controller: zeroController,
          store: zeroTrafficStore,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.applyAgent.agentActive), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(t.applyAgent.trafficReset.resetButton),
        200,
      );
      await tester.tap(find.text(t.applyAgent.trafficReset.resetButton));
      await tester.pump();
      expect(zeroController.resetCalls, 0);
      expect(
        find.text(t.applyAgent.trafficReset.noUsedTrafficToast),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'active agent with used traffic resets traffic and updates remaining quota reactively',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final futureSec =
          DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/
              1000;
      final initialData = InviteCodeRes(
        codes: [],
        stat: [520, 0, 0, 40, 0, 520],
      );

      final activeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(
          commissionType: 1,
          expiredAt: futureSec,
          resetTrafficTimes: 0,
        ),
        sub: _makeSubscribe(u: 2048, d: 1024, expiredAt: futureSec),
      );
      final activeController = _FakeInviteController(
        initialData,
        onResetTraffic: () async {
          activeStore.updateTrafficReset(resetTrafficTimes: 1);
          return 1;
        },
      );

      await tester.pumpWidget(
        buildTestPage(
          controller: activeController,
          store: activeStore,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.applyAgent.trafficReset.quotaSub(total: 2, used: 0)),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text(t.applyAgent.trafficReset.resetButton),
        200,
      );
      await tester.tap(find.text(t.applyAgent.trafficReset.resetButton));
      await tester.pump();
      expect(activeController.resetCalls, 1);
      expect(
        find.text(t.applyAgent.trafficReset.resetSuccessToast(left: 1)),
        findsOneWidget,
      );
      expect(
        find.text(t.applyAgent.trafficReset.quotaSub(total: 2, used: 1)),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'renders 2-column layout across compact (720px) and wide (1200px) desktop widths without overflow',
        (tester) async {
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [50, 0, 0, 40, 0, 50],
      );

      for (final size in const [
        Size(640, 518),
        Size(720, 700),
        Size(860, 660),
        Size(1200, 900),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          KeyedSubtree(
            key: ValueKey('apply-agent-${size.width}'),
            child: buildTestPage(
              controller: _FakeInviteController(initialData),
              store: _FakeGlobalStore(userInfo: _makeUserInfo(commissionType: 0)),
              ticketService: _FakeTicketService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.applyAgent.progress.title), findsOneWidget);
        expect(find.text(t.applyAgent.exclusiveBenefits.title), findsOneWidget);
        expect(find.text(t.applyAgent.trafficReset.title), findsOneWidget);
        expect(find.text(t.applyAgent.instructions.title), findsOneWidget);

        final progressRect = tester.getRect(
          find.text(t.applyAgent.progress.title),
        );
        final benefitsRect = tester.getRect(
          find.text(t.applyAgent.exclusiveBenefits.title),
        );
        expect(benefitsRect.left, greaterThan(progressRect.right));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'renders 2-column layout on 6.82" landscape phone with sidebar and SafeArea insets',
        (tester) async {
      tester.view.physicalSize = const Size(900, 412);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [50, 0, 0, 40, 0, 50],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 0),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inviteControllerProvider.overrideWith((ref) => fakeController),
            globalStoreProvider.overrideWith((ref) => fakeStore),
            ticketServiceProvider.overrideWithValue(_FakeTicketService()),
          ],
          child: TranslationProvider(
            child: const MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(900, 412),
                  padding: EdgeInsets.only(left: 44, right: 32, bottom: 20),
                ),
                child: NanoResponsiveLayout(
                  selectedIndex: 11,
                  currentPath: '/apply-agent',
                  child: NanoApplyAgentPage(),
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

      final progressRect = tester.getRect(
        find.text(t.applyAgent.progress.title),
      );
      final benefitsRect = tester.getRect(
        find.text(t.applyAgent.exclusiveBenefits.title),
      );
      expect(benefitsRect.left, greaterThan(progressRect.right));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'NanoApplyAgentPage dark mode uses dark hero gradient and darkened handshake icon badge',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final initialData = InviteCodeRes(
        codes: [],
        stat: [10, 0, 0, 40, 0, 10],
      );

      final fakeController = _FakeInviteController(initialData);
      final fakeStore = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 0),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inviteControllerProvider.overrideWith((ref) => fakeController),
            globalStoreProvider.overrideWith((ref) => fakeStore),
            ticketServiceProvider.overrideWithValue(_FakeTicketService()),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: NanoTheme.light(),
              darkTheme: NanoTheme.dark(),
              themeMode: ThemeMode.dark,
              home: const NanoApplyAgentPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final heroCard = tester.widget<Container>(
        find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final dec = w.decoration;
          if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
            return false;
          }
          return (dec.gradient as LinearGradient).colors.contains(
            const Color(0xFF21154A),
          );
        }),
      );
      final heroGrad =
          (heroCard.decoration as BoxDecoration).gradient as LinearGradient;
      expect(heroGrad.colors, const [Color(0xFF21154A), Color(0xFF352375)]);

      final badgeContainer = tester.widget<Container>(
        find.ancestor(
          of: find.byIcon(Icons.handshake_rounded),
          matching: find.byWidgetPredicate((w) {
            if (w is! Container) return false;
            final dec = w.decoration;
            return dec is BoxDecoration &&
                dec.shape == BoxShape.circle &&
                dec.color == const Color(0x52120B2B);
          }),
        ),
      );
      expect(badgeContainer, isNotNull);

      final handshakeIcon = tester.widget<Icon>(
        find.byIcon(Icons.handshake_rounded),
      );
      expect(handshakeIcon.color, const Color(0xFFD8CEFF));
    });
  });

  group('Classic ApplyAgentPage tests', () {
    Widget buildClassicPage({
      required _FakeInviteController controller,
      required _FakeGlobalStore store,
      required _FakeTicketService ticketService,
    }) {
      return ProviderScope(
        overrides: [
          inviteControllerProvider.overrideWith((ref) => controller),
          globalStoreProvider.overrideWith((ref) => store),
          ticketServiceProvider.overrideWithValue(ticketService),
        ],
        child: TranslationProvider(
          child: const MaterialApp(
            home: classic.ApplyAgentPage(),
          ),
        ),
      );
    }

    testWidgets('shows commissionTypeNotEligible for commissionType == 2',
        (tester) async {
      final controller = _FakeInviteController(
        InviteCodeRes(codes: [], stat: [100, 0, 0, 40, 0, 100]),
      );
      final store = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 2),
      );

      await tester.pumpWidget(
        buildClassicPage(
          controller: controller,
          store: store,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.applyAgent.commissionTypeNotEligible),
        findsNWidgets(2),
      );
      expect(find.text(t.applyAgent.applyButton), findsNothing);
    });

    testWidgets(
        'expired agent with < 50 referrals shows remaining invite condition row',
        (tester) async {
      final controller = _FakeInviteController(
        InviteCodeRes(codes: [], stat: [32, 0, 0, 40, 0, 32]),
      );
      final store = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 1, expiredAt: 0),
      );

      await tester.pumpWidget(
        buildClassicPage(
          controller: controller,
          store: store,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.applyAgent.notMeetCondition), findsOneWidget);
      expect(
        find.text(
          t.applyAgent.requirements.condition(validInviteCount: 32, x: 18),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'expired agent with >= 50 referrals submits renewal ticket and switches to renewInReview',
        (tester) async {
      final controller = _FakeInviteController(
        InviteCodeRes(codes: [], stat: [60, 0, 0, 40, 0, 60]),
      );
      final store = _FakeGlobalStore(
        userInfo: _makeUserInfo(commissionType: 1, expiredAt: 0),
      );

      await tester.pumpWidget(
        buildClassicPage(
          controller: controller,
          store: store,
          ticketService: _FakeTicketService(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.applyAgent.renewButton));
      await tester.pumpAndSettle();

      expect(controller.renewCalls, 1);
      expect(find.text(t.applyAgent.renewSubmitted), findsOneWidget);
      await tester.tap(find.text(t.general.confirm));
      await tester.pumpAndSettle();
      expect(find.text(t.applyAgent.progress.renewInReview), findsOneWidget);
    });
  });
}
