import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/application/startup_motion.dart';
import 'package:mbsketch/features/startup/presentation/startup/widgets/startup_illustration.dart';

void main() {
  test('slow displayed motion has no easing plateaus', () {
    var previous = StartupIllustrationGeometry.progress(.90);
    for (var i = 1; i <= 1000; i++) {
      final next = StartupIllustrationGeometry.progress(.90 + i * .000001);
      expect(next, greaterThan(previous));
      previous = next;
    }
    expect(StartupIllustrationGeometry.progress(0), 0);
    expect(StartupIllustrationGeometry.progress(1), 1);
  });
  test('slow loading advances monotonically without completing or jumping', () {
    final motion = StartupMotion();
    for (var frame = 0; frame < 600; frame++) {
      final before = motion.progress;
      motion.advance(1 / 60, ready: false);
      expect(motion.progress, greaterThan(before));
      expect(motion.progress, lessThan(1));
    }
    final before = motion.progress;
    motion.advance(5, ready: false);
    expect(motion.progress - before, lessThan(.025));
    for (var frame = 0; frame < 300; frame++) {
      motion.advance(1 / 60, ready: true);
    }
    expect(motion.progress, 1);
  });
  test(
    'invalid intervals do not change motion and readiness finishes once',
    () {
      final motion = StartupMotion();
      for (final seconds in [double.nan, double.infinity, -1.0, 0.0]) {
        motion.advance(seconds, ready: true);
      }
      expect(motion.progress, 0);
      for (var frame = 0; frame < 300; frame++) {
        motion.advance(1 / 60, ready: true);
      }
      expect(motion.progress, 1);
      motion.advance(1, ready: false);
      expect(motion.progress, 1);
    },
  );
}
