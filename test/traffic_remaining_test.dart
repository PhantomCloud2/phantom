import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';

void main() {
  group('trafficRemainingFraction Tests', () {
    test('calculates correct fraction for typical subscription usage', () {
      final flow = {
        'totalFlow': 100.0,
        'usedFlow': 30.0,
        'remainFlow': 70.0,
        'usedPercent': 30.0,
      };
      expect(trafficRemainingFraction(flow), closeTo(0.7, 0.001));
    });

    test('returns 1.0 when no traffic has been used', () {
      final flow = {
        'totalFlow': 100.0,
        'usedFlow': 0.0,
        'remainFlow': 100.0,
        'usedPercent': 0.0,
      };
      expect(trafficRemainingFraction(flow), closeTo(1.0, 0.001));
    });

    test('returns 0.0 when traffic is completely exhausted', () {
      final flow = {
        'totalFlow': 100.0,
        'usedFlow': 100.0,
        'remainFlow': 0.0,
        'usedPercent': 100.0,
      };
      expect(trafficRemainingFraction(flow), 0.0);
    });

    test('returns 0.0 when traffic is exceeded (negative remaining)', () {
      final flow = {
        'totalFlow': 100.0,
        'usedFlow': 105.0,
        'remainFlow': -5.0,
        'usedPercent': 100.0,
      };
      expect(trafficRemainingFraction(flow), 0.0);
    });

    test('returns 0.0 when totalFlow <= 0 or empty', () {
      expect(trafficRemainingFraction({}), 0.0);
      expect(trafficRemainingFraction({'totalFlow': 0.0, 'remainFlow': 0.0}), 0.0);
      expect(trafficRemainingFraction({'totalFlow': -10.0}), 0.0);
    });

    test('clamps to min when remainFlow is positive but very small', () {
      final flow = {
        'totalFlow': 100.0,
        'usedFlow': 99.99,
        'remainFlow': 0.01, // 0.0001 fraction
        'usedPercent': 99.99,
      };
      expect(trafficRemainingFraction(flow, min: 0.02), closeTo(0.02, 0.001));
    });

    test('falls back to calculating remain from usedFlow when remainFlow missing', () {
      final flow = {
        'totalFlow': 50.0,
        'usedFlow': 20.0,
      };
      // remain = 50 - 20 = 30 -> 30/50 = 0.6
      expect(trafficRemainingFraction(flow), closeTo(0.6, 0.001));
    });

    test('falls back to calculating remain from usedPercent when usedFlow missing', () {
      final flow = {
        'totalFlow': 80.0,
        'usedPercent': 25.0,
      };
      // remain = 80 * (1 - 0.25) = 60 -> 60/80 = 0.75
      expect(trafficRemainingFraction(flow), closeTo(0.75, 0.001));
    });
  });
}
