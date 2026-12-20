import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/stroke_forecast.dart';

void main() {
  const palm = Offset(0, 30);
  List<List<double>> clear(int count) =>
      List.generate(count, (_) => List.filled(13, 0.0));

  test(
    'changing only a future stroke changes preparation before it starts',
    () {
      final costs = clear(5);
      List<double> lead(double x) {
        final plan = GripPrediction(palm, .16)
          ..record(0, Offset.zero, 0)
          ..record(1, Offset.zero, 0)
          ..record(2, Offset(x, 0), 0);
        return plan.biases(costs).first;
      }

      expect(lead(60).first, greaterThan(lead(60).last));
      expect(lead(-60).last, greaterThan(lead(-60).first));
      expect(lead(0), everyElement(0));
    },
  );

  test('the selected wrist pose leads a stroke when two routes are clear', () {
    final costs = clear(6);
    for (final row in costs) {
      for (int i = 0; i < row.length; i++) {
        if (i != 5 && i != 7) row[i] = 1;
      }
    }
    double initial(double direction) {
      final forecast = GripPrediction(palm, .08);
      for (int i = 0; i < 6; i++) {
        forecast.record(i, Offset(i < 2 ? 0 : (i - 1) * direction, 0), -.24);
      }
      return solveGripTrack(costs, bias: forecast.biases(costs)).first;
    }

    expect(initial(30), greaterThan(.24));
    expect(initial(-30), lessThan(.24));
  });

  test(
    'smoothing a reversal does not move a constant pose or shift its peak',
    () {
      expect(smoothTurns([.25, .25, .25]), [.25, .25, .25]);
      expect(smoothTurns([0, .14, 0]), [.035, .07, .035]);
    },
  );

  test('no directional bias across gaps or past one second', () {
    final plan = GripPrediction(palm, .16);
    for (int i = 0; i < 7; i++) {
      plan.record(i, Offset.zero, 0);
    }
    plan.record(7, const Offset(40, 0), 0);
    final bias = plan.biases(clear(8));
    expect(bias.first, everyElement(0));
    expect(bias[1].first, greaterThan(0));
    final gap = GripPrediction(palm, .16)
      ..record(0, Offset.zero, 0)
      ..record(2, const Offset(40, 0), 0);
    expect(gap.biases(clear(3)).first, everyElement(0));
  });

  test(
    'upcoming ink prepares a turn while preserving the angular speed cap',
    () {
      final costs = clear(9);
      final plan = GripPrediction(palm, .16);
      for (int i = 0; i < 9; i++) {
        plan.record(i, Offset(i * 20.0, 0), 0);
        if (i >= 5) costs[i].fillRange(0, 12, 1);
      }
      final route = solveGripTrack(costs, bias: plan.biases(costs));
      expect(route[4], greaterThan(.24));
      expect(route[5], 1.08);
      for (int i = 1; i < route.length; i++) {
        expect((route[i] - route[i - 1]).abs(), lessThanOrEqualTo(.140001));
      }
    },
  );

  test(
    'spline carries velocity through a run and stops smoothly at reversal',
    () {
      const angles = [0.0, .28, .56, .84, .56];
      double at(double t) => wristSpline(angles, t);
      const h = .0001;
      expect((at(2) - at(2 - h)) / h, closeTo(.28, .0001));
      expect((at(2 + h) - at(2)) / h, closeTo(.28, .0001));
      expect(at(3 - h), closeTo(at(3 + h), .000001));
      for (int i = 0; i <= 400; i++) {
        expect(at(i / 100), inInclusiveRange(0, .84));
      }
      expect(wristSpline([.24], 0), closeTo(.24, 1e-10));
    },
  );
}
