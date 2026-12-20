import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';

PathMetric line(double x, double end) =>
    (Path()
          ..moveTo(x, 20)
          ..lineTo(end, 20))
        .computeMetrics()
        .first;

InkMotion strokes({double gap = 1}) =>
    (InkMotionBuilder()
          ..add(line(0, 20), 4, seconds: 1)
          ..add(
            line(80, 60),
            4,
            reverse: true,
            seconds: 1,
            transferSeconds: gap,
          ))
        .build()!;

void main() {
  test('lift only changes travel and leaves contact and ink clocks intact', () {
    final original = strokes();
    final motion = original.lifted;
    expect(motion.lifted, same(motion));
    expect(motion.strokeStart(2), original.strokeStart(2));
    for (var i = 0; i <= 300; i++) {
      final p = i / 300;
      expect(motion.inFlight(p), i > 100 && i < 200);
      if (!motion.inFlight(p)) {
        expect(motion.at(p), original.at(p));
      } else {
        expect(motion.pressureAt(p), 0);
        expect(motion.at(p).dy, lessThan(20));
      }
    }
    expect(motion.at(.5).dy, lessThan(original.at(.5).dy));
    expect(motion.at(1), const Offset(80, 20));
    expect(motion.at(1 / 3), const Offset(20, 20));
    expect(motion.at(2 / 3), const Offset(60, 20));
  });

  test('a continuous stroke has no invented travel time', () {
    final motion = strokes(gap: 0).lifted;
    for (var i = 0; i <= 100; i++) {
      expect(motion.inFlight(i / 100), isFalse);
    }
  });

  test('random seeks match the tip painted on reversed and forward paths', () {
    final builder = InkMotionBuilder();
    for (var i = 0; i < 160; i++) {
      builder.add(
        line(i * 3.0, i * 3 + 2.0),
        1,
        reverse: i.isOdd,
        seconds: 1,
        transferSeconds: i == 0 ? 0 : .5,
      );
    }
    final original = builder.build()!;
    for (final motion in [original, original.lifted]) {
      for (final p in [1.0, .005, .98, .41, 0.0, .41, .2, .591]) {
        final recorder = PictureRecorder();
        final tip = motion.paintAt(
          Canvas(recorder),
          p,
          const Color(0xff000000),
        );
        recorder.endRecording().dispose();
        expect(motion.at(p), tip);
      }
    }
  });
}
