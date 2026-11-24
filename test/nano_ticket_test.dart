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
import 'package:phantom/view/nano/pages/my/ticket/index.dart';
import 'package:phantom/view/nano/pages/my/ticket/nano_ticket_ui.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';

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

  group('NanoTicketListPage Header Tests', () {
    testWidgets(
      'Renders page title centered inline with nav buttons matching other pages',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeService = _FakeTicketListService([]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ticketServiceProvider.overrideWithValue(fakeService),
            ],
            child: TranslationProvider(
              child: const MaterialApp(
                home: NanoTicketListPage(),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        final titleFinder = find.text(t.ticket.pageTitle);
        expect(titleFinder, findsOneWidget);

        final titleWidget = tester.widget<Text>(titleFinder);
        expect(titleWidget.style?.fontSize, 17);
        expect(titleWidget.style?.fontWeight, FontWeight.w600);

        final backRect = tester.getRect(find.byIcon(Icons.arrow_back_ios_new_rounded));
        final addRect = tester.getRect(find.byIcon(Icons.add_rounded));
        final titleRect = tester.getRect(titleFinder);

        // Title is vertically aligned inside the top nav row between back and add buttons
        expect(titleRect.center.dy, closeTo(backRect.center.dy, 12));
        expect(titleRect.center.dy, closeTo(addRect.center.dy, 12));
        expect(titleRect.center.dx, closeTo(450, 12));
      },
    );
  });
}
