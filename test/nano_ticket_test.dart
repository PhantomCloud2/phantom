import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/models/ticket_quota.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/state/account.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/pages/my/ticket/create.dart';
import 'package:phantom/view/nano/pages/my/ticket/nano_ticket_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

class _FakeUserStatService implements UserService {
  final List<int> stat;
  _FakeUserStatService(this.stat);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<NyaResponse<List<int>>> getStat() async {
    return NyaResponse<List<int>>(status: 'success', message: '', data: stat);
  }
}

class _FakeTicketListService implements TicketService {
  final List<Ticket> tickets;
  bool called = false;
  _FakeTicketListService(this.tickets);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<NyaResponse<List<Ticket>>> getTicketList() async {
    called = true;
    return NyaResponse<List<Ticket>>(
      status: 'success',
      message: '',
      data: tickets,
    );
  }

  @override
  Future<NyaResponse<TicketQuota>> getTicketQuota() async {
    return NyaResponse<TicketQuota>(
      status: 'success',
      message: '',
      data: TicketQuota.defaultUnlimited(used: tickets.length),
    );
  }
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('TicketQuota Model Tests', () {
    test('Correctly parses limited quota JSON', () {
      final json = {
        'plan_id': 1,
        'plan_name': 'Pro Plan',
        'limit': 5,
        'used': 2,
        'remaining': 3,
        'is_unlimited': false,
      };

      final quota = TicketQuota.fromJson(json);
      expect(quota.planId, 1);
      expect(quota.planName, 'Pro Plan');
      expect(quota.limit, 5);
      expect(quota.used, 2);
      expect(quota.remaining, 3);
      expect(quota.isUnlimited, false);
    });

    test('Correctly parses unlimited quota JSON', () {
      final json = {
        'plan_id': null,
        'plan_name': null,
        'limit': null,
        'used': 3,
        'remaining': null,
        'is_unlimited': true,
      };

      final quota = TicketQuota.fromJson(json);
      expect(quota.limit, isNull);
      expect(quota.used, 3);
      expect(quota.remaining, isNull);
      expect(quota.isUnlimited, true);
    });

    test('defaultUnlimited provides clean fallback', () {
      final quota = TicketQuota.defaultUnlimited(used: 1);
      expect(quota.limit, isNull);
      expect(quota.used, 1);
      expect(quota.remaining, isNull);
      expect(quota.isUnlimited, true);
    });
  });

  group('Ticket Formatting & Presentation Tests', () {
    test('formatUnixToDateMinute outputs YYYY-MM-DD HH:mm without seconds', () {
      // 2026-11-09 10:24:00 UTC -> depends on local timezone, test standard non-empty formatting
      final timestamp = 1794219840; // ~2026
      final text = formatUnixToDateMinute(timestamp);
      expect(text, matches(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$'));
    });

    test('TicketMessagePresentation provides timeMinute and dateLabel', () {
      final msg = TicketMessage(
        id: 1,
        ticketId: 10,
        isMe: true,
        message: '测试消息',
        createdAt: 1794219840,
        updatedAt: 1794219840,
      );

      expect(msg.timeMinute, matches(r'^\d{2}:\d{2}$'));
      expect(msg.dateKey, matches(r'^\d{4}-\d{2}-\d{2}$'));
      expect(msg.dateLabel, matches(r'^\d{1,2}月\d{1,2}日$'));
    });
  });

  group('Ticket UI Level & Status Styles Tests', () {
    test('TicketLevel has correct colors, gradients, and labels', () {
      expect(TicketLevel.high.label, '高');
      expect(TicketLevel.medium.label, '中');
      expect(TicketLevel.low.label, '低');

      expect(TicketLevel.high.dotColor, const Color(0xFFE5484D));
      expect(TicketLevel.medium.dotColor, const Color(0xFFF08C00));
      expect(TicketLevel.low.dotColor, const Color(0xFF6D3AE0));
    });

    test('NanoTicketStatusStyle handles closed, replied, and waitingReply', () {
      final waitingTicket = Ticket(
        id: 1,
        level: 2,
        replyStatus: 1, // not replied
        status: 0,      // open
        subject: '问题1',
        message: null,
        createdAt: 1794219840,
        updatedAt: 1794219840,
        userId: 1,
      );
      final waitingStyle = NanoTicketStatusStyle.fromTicket(waitingTicket);
      expect(waitingStyle.label, '待回复');
      expect(waitingStyle.fg, const Color(0xFF1B4BC4));

      final repliedTicket = Ticket(
        id: 2,
        level: 1,
        replyStatus: 0, // replied
        status: 0,      // open
        subject: '问题2',
        message: null,
        createdAt: 1794219840,
        updatedAt: 1794219840,
        userId: 1,
      );
      final repliedStyle = NanoTicketStatusStyle.fromTicket(repliedTicket);
      expect(repliedStyle.label, '已回复');
      expect(repliedStyle.fg, const Color(0xFF0B6470));

      final closedTicket = Ticket(
        id: 3,
        level: 0,
        replyStatus: 0,
        status: 1,      // closed
        subject: '问题3',
        message: null,
        createdAt: 1794219840,
        updatedAt: 1794219840,
        userId: 1,
      );
      final closedStyle = NanoTicketStatusStyle.fromTicket(closedTicket);
      expect(closedStyle.label, '已完成');
      expect(closedStyle.fg, const Color(0xFF14653A));
    });
  });

  group('AccountController fetchStat Pure Frontend Replied Tests', () {
    test('stat[1] == 0 does not call ticketApi and sets repliedTicketsCount to 0', () async {
      final userService = _FakeUserStatService([0, 0]);
      final ticketService = _FakeTicketListService([]);
      final controller = AccountController(userService, ticketApi: ticketService);

      await controller.fetchStat();

      expect(ticketService.called, false);
      expect(controller.state.repliedTicketsCount, 0);
    });

    test('stat[1] > 0 with waiting reply tickets keeps repliedTicketsCount at 0', () async {
      final waitingTicket = Ticket(
        id: 1,
        level: 1,
        replyStatus: 1, // 待客服回复
        status: 0,
        subject: '问题待客服回复',
        message: null,
        createdAt: 1000,
        updatedAt: 1000,
        userId: 1,
      );

      final userService = _FakeUserStatService([0, 1]);
      final ticketService = _FakeTicketListService([waitingTicket]);
      final controller = AccountController(userService, ticketApi: ticketService);

      await controller.fetchStat();

      expect(ticketService.called, true);
      expect(controller.state.repliedTicketsCount, 0);
    });

    test('stat[1] > 0 with replied tickets correctly calculates repliedTicketsCount', () async {
      final waitingTicket = Ticket(
        id: 1,
        level: 1,
        replyStatus: 1, // 待回复
        status: 0,
        subject: '待回复工单',
        message: null,
        createdAt: 1000,
        updatedAt: 1000,
        userId: 1,
      );
      final repliedTicket = Ticket(
        id: 2,
        level: 2,
        replyStatus: 0, // 客服已回复
        status: 0,
        subject: '已回复工单',
        message: null,
        createdAt: 1000,
        updatedAt: 1000,
        userId: 1,
      );
      final closedTicket = Ticket(
        id: 3,
        level: 0,
        replyStatus: 0, // 已关闭
        status: 1,
        subject: '已关闭工单',
        message: null,
        createdAt: 1000,
        updatedAt: 1000,
        userId: 1,
      );

      final userService = _FakeUserStatService([0, 2]);
      final ticketService = _FakeTicketListService([
        waitingTicket,
        repliedTicket,
        closedTicket,
      ]);
      final controller = AccountController(userService, ticketApi: ticketService);

      await controller.fetchStat();

      expect(ticketService.called, true);
      expect(controller.state.repliedTicketsCount, 1);
    });
  });

  testWidgets('NanoCreateTicketPage constrains submit button width on desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ticketServiceProvider.overrideWith(
            (ref) => _FakeTicketListService(const []),
          ),
        ],
        child: const MaterialApp(home: NanoCreateTicketPage()),
      ),
    );
    await tester.pump();

    final submitTextFinder = find.text(t.ticket.submit);
    final submitBtnRect = tester.getRect(
      find.ancestor(of: submitTextFinder, matching: find.byType(Container)).first,
    );
    expect(submitBtnRect.width, closeTo(360.0, 0.5));
    expect((submitBtnRect.center.dx - 640.0).abs(), lessThan(1.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('showNanoSnackBar adapts width to content and centers within desktop content pane avoiding sidebar', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          globalStoreProvider.overrideWith((ref) => FakeGlobalStore(isLogin: false)),
        ],
        child: MaterialApp(
          theme: NanoTheme.light(),
          home: NanoResponsiveLayout(
            selectedIndex: 11,
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: () => showNanoSnackBar(
                          context,
                          t.ticket.quotaExhaustedToast,
                          isError: true,
                        ),
                        child: const Text('short'),
                      ),
                      ElevatedButton(
                        onPressed: () => showNanoSnackBar(
                          context,
                          '这是一条很长的错误提示文案，用于在桌面端宽屏窗口下验证最大宽度限制以及双行自动换行表现是否正常',
                          isError: true,
                        ),
                        child: const Text('long'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Short message -> compact pill centered in right pane (x: 240..1280 -> center 760)
    await tester.tap(find.text('short'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final shortCardFinder = find.ancestor(
      of: find.text(t.ticket.quotaExhaustedToast),
      matching: find.byType(Material),
    ).first;
    final shortRect = tester.getRect(shortCardFinder);
    expect(shortRect.width, lessThan(360.0));
    expect(shortRect.left, greaterThanOrEqualTo(240.0));
    expect((shortRect.center.dx - 760.0).abs(), lessThan(2.0));

    // 2. Long message -> capped at maxWidth 440
    await tester.tap(find.text('long'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final longCardFinder = find.ancestor(
      of: find.textContaining('这是一条很长的错误提示文案'),
      matching: find.byType(Material),
    ).first;
    final longRect = tester.getRect(longCardFinder);
    expect(longRect.width, closeTo(440.0, 0.5));
    expect(longRect.left, greaterThanOrEqualTo(240.0));
    expect((longRect.center.dx - 760.0).abs(), lessThan(2.0));
    expect(tester.takeException(), isNull);
  });
}
