import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';

class _FakeGlobalStore extends ChangeNotifier implements GlobalStore {
  @override
  bool get isOfflineMode => false;

  @override
  bool get isLogin => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  group('Nano Theme and Color Tests', () {
    testWidgets('NanoFloatingInputField renders standard 54px height and validates properly', (tester) async {
      final formKey = GlobalKey<FormState>();
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: NanoFloatingInputField(
                controller: controller,
                hintText: 'Enter email',
                prefixIcon: Icons.mail_outline_rounded,
                validator: (val) => val == null || val.isEmpty ? 'Required' : null,
              ),
            ),
          ),
        ),
      );

      // Verify the container has height 54
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(NanoFloatingInputField),
          matching: find.byType(Container),
        ).first,
      );
      final constraints = container.constraints;
      expect(constraints?.maxHeight, 54.0);

      // Trigger validation failure
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Required'), findsOneWidget);

      // Enter text and validate success
      controller.text = 'test@example.com';
      expect(formKey.currentState!.validate(), isTrue);
      await tester.pump();
      expect(find.text('Required'), findsNothing);
    });

    testWidgets('NanoBottomNav does not render More tab on mobile navigation', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => _FakeGlobalStore()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              bottomNavigationBar: NanoBottomNav(selectedIndex: 0),
            ),
          ),
        ),
      );

      // Verify Store, Connect, My tabs exist
      expect(find.text(t.menu.store), findsOneWidget);
      expect(find.text(t.menu.connect), findsOneWidget);
      expect(find.text(t.menu.my), findsOneWidget);

      // Verify More tab does NOT exist
      expect(find.text(t.menu.more.title), findsNothing);
    });
  });
}
