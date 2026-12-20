import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/color_schedule.dart';
import 'package:mbsketch/core/rendering/color_work.dart';
import 'package:mbsketch/core/rendering/object_color.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';

void main() {
  const size = Size(400, 200);
  ColorContour square(String id, double x, double side) => ColorContour([
    Offset(x, 10),
    Offset(x + side, 10),
    Offset(x + side, 10 + side),
    Offset(x, 10 + side),
    Offset(x, 10),
  ], owner: id);
  final contours = [square('large', 10, 90), square('small', 200, 22)];
  final wanted = suggestedColorSeconds(size, contours);
  final brief = VoiceClock.read({
    'spans': [
      [0, .2],
    ],
  }, .2)!;
  final longer = VoiceClock.read({
    'spans': [
      [0, 2],
      [2.5, 3.5],
    ],
    'strokes': [
      [.2, .3],
    ],
  }, 3.5)!;
  const finish = .65;
  Map<String, ColorWindow> allocate({
    bool crowded = true,
    double start = .3,
    double seconds = finish,
  }) => allocateColor(
    size,
    seconds,
    contours,
    {
      'large': (start: 0.0, clock: brief, ink: 2.0),
      'small': (start: start, clock: longer, ink: .5),
    },
    24,
    crowded: crowded,
  );

  test(
    'fills the deficit only after both outlines, with no duplicate strokes',
    () {
      final base = allocate(crowded: false);
      final windows = allocate();
      expect(base['small']!.deferred, isNull);
      expect(windows.keys, ['small']);
      final w = windows['small']!;
      expect(w.deferred, 'large');
      expect(w.seconds, greaterThan(base['small']!.seconds));
      expect(w.seconds + finish, closeTo(wanted, 1e-8));
      expect(w.ink(.3), .3);
      expect(w.color(w.start + .6), 0);
      expect(w.color(w.start + 2.01), w.color(w.start + 2.49));
      expect(w.color(w.start + 3.5), 1);
      final ordered = scheduledContours(contours, windows).toList();
      expect(ordered.map((c) => c.points), [
        contours.last.points,
        contours.first.points,
      ]);
      expect(contours.first.owner, 'large');
      final route = ObjectColor.compile(
        size,
        finish,
        ordered,
        adaptive: true,
        windows: windows,
      )!;
      final schedule = route.schedule!;
      expect(schedule.progress(.25, 0), 0);
      expect(schedule.ink('large', .6), .6);
      final complete = route.at(schedule.progress(3.8, 0)).mask;
      expect(complete.contains(const Offset(50, 50)), isTrue);
      expect(complete.contains(const Offset(210, 20)), isTrue);
      expect(complete.contains(const Offset(380, 180)), isFalse);
    },
  );

  test('does not pull a future or overlapping outline into an earlier cue', () {
    final windows = allocate(start: .1);
    expect(windows['small']!.deferred, isNull);
    expect(windows['small']!.seconds + finish, lessThan(wanted));
    final order = scheduledContours(contours, windows);
    expect(order.map((c) => c.owner), ['small', 'large']);
  });

  test('no sharing without sufficient demand or capacity', () {
    expect(allocate(seconds: wanted), isEmpty);
    for (var i = 1; i < 100; i++) {
      final seconds = wanted * i / 100;
      final w = allocate(seconds: seconds)['small'];
      if (w == null) continue;
      expect(w.seconds + seconds, lessThanOrEqualTo(wanted + 1e-9));
      expect(w.seconds, lessThanOrEqualTo(2.4 * .72 + 1e-9));
    }
  });
}
