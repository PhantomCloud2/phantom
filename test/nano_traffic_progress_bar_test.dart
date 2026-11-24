import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/view/nano/widgets/home_subscription_effects.dart';
import 'package:phantom/view/nano/widgets/nano_sparkler_effect.dart';
import 'package:phantom/view/nano/widgets/nano_traffic_progress_bar.dart';

void main() {
  group('NanoTrafficProgressBar Tests', () {
    testWidgets(
        'renders track, gradient fill, stripes, and aligned sparkler tail effect',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: NanoTrafficProgressBar(factor: 0.68),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(NanoTrafficProgressBar), findsOneWidget);

      // Advance frames for 1100ms TweenAnimationBuilder and sparkler ticker
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 32));

      // Track uses #F0EAFF and height 6px
      final trackFinder = find.byWidgetPredicate((widget) {
        if (widget is! Container) return false;
        final decoration = widget.decoration;
        if (decoration is! BoxDecoration) return false;
        return decoration.color == const Color(0xFFF0EAFF) &&
            widget.constraints?.maxHeight == 6.0;
      });
      expect(trackFinder, findsOneWidget);

      // Fill uses #A78BFA -> #7C5CF5 horizontal gradient and height 6px
      final fillFinder = find.byWidgetPredicate((widget) {
        if (widget is! Container) return false;
        final decoration = widget.decoration;
        if (decoration is! BoxDecoration) return false;
        final gradient = decoration.gradient;
        return gradient is LinearGradient &&
            gradient.colors.length == 2 &&
            gradient.colors[0] == const Color(0xFFA78BFA) &&
            gradient.colors[1] == const Color(0xFF7C5CF5) &&
            widget.constraints?.maxHeight == 6.0;
      });
      expect(fillFinder, findsOneWidget);

      // Flow stripe painter and shared sparkler painter are present when factor > 0
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ProgressFlowStripePainter,
        ),
        findsOneWidget,
      );
      final sparklerFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is NanoSparklerPainter,
      );
      expect(sparklerFinder, findsOneWidget);

      final sparklerPainter =
          tester.widget<CustomPaint>(sparklerFinder).painter
              as NanoSparklerPainter;
      expect(sparklerPainter.calm, isFalse);
      expect(sparklerPainter.isLow, isFalse);
      expect(sparklerPainter.fallbackX, closeTo(200 * 0.68 - 0.5, 0.5));
      expect(sparklerPainter.sim.sparks, isNotEmpty);
    });

    testWidgets(
        'handles 0 factor gracefully without rendering fill or sparkler effects',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: NanoTrafficProgressBar(factor: 0.0),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(NanoTrafficProgressBar), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ProgressFlowStripePainter,
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is NanoSparklerPainter,
        ),
        findsNothing,
      );
    });

    testWidgets('hides sparkler effect when showSparkler is false',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: NanoTrafficProgressBar(
                  factor: 0.5,
                  showSparkler: false,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ProgressFlowStripePainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is NanoSparklerPainter,
        ),
        findsNothing,
      );
    });

    testWidgets('respects MediaQuery disableAnimations with calm sparkler',
        (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 200,
                  child: NanoTrafficProgressBar(factor: 0.8),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(NanoTrafficProgressBar), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ProgressFlowStripePainter,
        ),
        findsOneWidget,
      );
      final sparklerFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is NanoSparklerPainter,
      );
      expect(sparklerFinder, findsOneWidget);
      final sparklerPainter =
          tester.widget<CustomPaint>(sparklerFinder).painter
              as NanoSparklerPainter;
      expect(sparklerPainter.calm, isTrue);
      expect(sparklerPainter.sim.sparks, isEmpty);
    });

    testWidgets(
        'aligns tail sparkler painter with Home PlanSparklerProgressBar',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 200,
                  child: PlanSparklerProgressBar(factor: 0.68),
                ),
                SizedBox(
                  width: 200,
                  child: NanoTrafficProgressBar(factor: 0.68),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump(const Duration(milliseconds: 32));

      final sparklerPainters = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is NanoSparklerPainter,
      );
      expect(sparklerPainters, findsNWidgets(2));
    });
  });
}
