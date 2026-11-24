import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/widgets/nano_notice_bell.dart';
import 'package:phantom/view/nano/widgets/nano_notice_sheet.dart';

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  final int _unpaidOrders;
  final int _repliedTickets;

  _FakeGlobalStore({int unpaidOrders = 0, int repliedTickets = 0})
    : _unpaidOrders = unpaidOrders,
      _repliedTickets = repliedTickets;

  @override
  int get unpaidOrdersCount => _unpaidOrders;

  @override
  int get repliedTicketsCount => _repliedTickets;

  @override
  bool get hasPendingNotifications => _unpaidOrders > 0 || _repliedTickets > 0;

  @override
  bool get isLogin => true;

  @override
  bool get isOfflineMode => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('NanoNoticeBell', () {
    testWidgets('renders placeholder when count is 0', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: NanoNoticeBell(countOverride: 0, onTap: () {})),
        ),
      );

      expect(find.byIcon(Icons.notifications_rounded), findsNothing);
      expect(find.byType(SizedBox), findsWidgets);
    });

    testWidgets('renders badge with correct number when count is 5', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: NanoNoticeBell(countOverride: 5, onTap: () {})),
        ),
      );

      expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('renders 9+ when count is greater than 9', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: NanoNoticeBell(countOverride: 12, onTap: () {})),
        ),
      );

      expect(find.text('9+'), findsOneWidget);
    });

    testWidgets('triggers onTap callback when pressed', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NanoNoticeBell(countOverride: 2, onTap: () => tapped = true),
          ),
        ),
      );

      await tester.tap(find.byType(NanoNoticeBell));
      expect(tapped, isTrue);
    });

    testWidgets('reactively displays when store has notifications', (
      tester,
    ) async {
      final fakeStore = _FakeGlobalStore(unpaidOrders: 1, repliedTickets: 0);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [globalStoreProvider.overrideWith((ref) => fakeStore)],
          child: MaterialApp(
            home: Scaffold(body: NanoNoticeBell(onTap: () {})),
          ),
        ),
      );

      expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });
  });

  group('NanoNoticeSheet', () {
    testWidgets('renders both unpaid and ticket notices properly', (
      tester,
    ) async {
      final fakeStore = _FakeGlobalStore(unpaidOrders: 2, repliedTickets: 1);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [globalStoreProvider.overrideWith((ref) => fakeStore)],
          child: const MaterialApp(
            home: Scaffold(body: NanoNoticeSheet(isDialog: true)),
          ),
        ),
      );

      // 验证标题与副标题文案
      expect(find.text(t.home.notify), findsOneWidget);
      expect(find.text(t.stats.pendingCount(count: '3')), findsOneWidget);

      // 验证未支付卡片与工单卡片
      expect(find.text(t.stats.unpaid), findsOneWidget);
      expect(find.text(t.stats.goPay), findsOneWidget);
      expect(find.text(t.stats.ticket(count: '1')), findsOneWidget);
      expect(find.text(t.stats.goView), findsOneWidget);
    });

    testWidgets('renders empty state when all notices are completed', (
      tester,
    ) async {
      final fakeStore = _FakeGlobalStore(unpaidOrders: 0, repliedTickets: 0);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [globalStoreProvider.overrideWith((ref) => fakeStore)],
          child: const MaterialApp(
            home: Scaffold(body: NanoNoticeSheet(isDialog: true)),
          ),
        ),
      );

      expect(find.text(t.stats.allDone), findsOneWidget);
    });
  });
}
