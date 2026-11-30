import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';

import 'support/fakes.dart';

void main() {
  group('Nano Theme and Color Tests', () {
    testWidgets('NanoBottomNav does not render More tab on mobile navigation', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalStoreProvider.overrideWith((ref) => FakeGlobalStore()),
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
