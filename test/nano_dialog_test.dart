import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/pages/my/ticket/nano_ticket_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('Unified Nano dialog styling tests', () {
    testWidgets('showErrorDialog uses NanoStatusAlertDialog when BrandConfig.current is Nano', (tester) async {
      final prevBrand = BrandConfig.current;
      BrandConfig.current = BrandConfig.nano;
      addTearDown(() => BrandConfig.current = prevBrand);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showErrorDialog(
                  context,
                  message: t.proxies.offlineConfigEmpty,
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
      expect(find.byType(NanoHaloIcon), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(t.general.error), findsOneWidget);
      expect(find.text(t.proxies.offlineConfigEmpty), findsOneWidget);

      await tester.tap(find.text(t.general.confirm));
      await tester.pumpAndSettle();

      expect(find.byType(NanoStatusAlertDialog), findsNothing);
    });

    testWidgets('showErrorDialog uses NanoStatusAlertDialog when NanoTheme.light() is active', (tester) async {
      final prevBrand = BrandConfig.current;
      BrandConfig.current = BrandConfig.phantom;
      addTearDown(() => BrandConfig.current = prevBrand);

      await tester.pumpWidget(
        MaterialApp(
          theme: NanoTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showErrorDialog(context, message: 'Nano themed error'),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Nano themed error'), findsOneWidget);
    });

    testWidgets('showErrorDialog keeps Material AlertDialog for Phantom brand', (tester) async {
      final prevBrand = BrandConfig.current;
      BrandConfig.current = BrandConfig.phantom;
      addTearDown(() => BrandConfig.current = prevBrand);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showErrorDialog(context, message: 'Phantom error'),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(NanoStatusAlertDialog), findsNothing);
      expect(find.text('Phantom error'), findsOneWidget);
    });

    testWidgets('NanoStatusAlertDialog scrolls long error messages without overflow on small screens', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final longMessage = List.filled(40, '这是一段较长的错误详情用于测试小屏弹窗自动滚动与防溢出处理。').join('\n');

      await tester.pumpWidget(
        MaterialApp(
          theme: NanoTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => NanoStatusAlertDialog.show(
                  context: context,
                  icon: Icons.error_outline_rounded,
                  title: t.general.error,
                  message: longMessage,
                  confirmText: t.general.confirm,
                  isDestructive: true,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('showNanoCloseTicketConfirmDialog renders NanoStatusAlertDialog and returns bool result', (tester) async {
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: NanoTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showNanoCloseTicketConfirmDialog(context);
                },
                child: const Text('CloseTicket'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('CloseTicket'));
      await tester.pumpAndSettle();

      expect(find.byType(NanoStatusAlertDialog), findsOneWidget);
      expect(find.byType(NanoHaloIcon), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(t.ticket.detail.closeConfirmContent), findsOneWidget);

      await tester.tap(find.text(t.general.cancel));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      await tester.tap(find.text('CloseTicket'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.general.confirm));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });

    testWidgets('NanoStatusAlertDialog fits long action labels on a single line without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NanoTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => NanoStatusAlertDialog.show(
                  context: context,
                  icon: Icons.receipt_long_rounded,
                  title: 'Unpaid Order Notice',
                  message: 'You have an unpaid order waiting for payment.',
                  confirmText: 'View Previous Orders',
                  cancelText: 'Cancel',
                ),
                child: const Text('OpenLongButton'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OpenLongButton'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final confirmText = tester.widget<Text>(find.text('View Previous Orders'));
      expect(confirmText.maxLines, 1);
    });
  });
}
