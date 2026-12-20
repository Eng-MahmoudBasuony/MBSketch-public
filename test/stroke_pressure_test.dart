import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

PathMetric metric(List<Offset> points) =>
    (Path()..addPolygon(points, false)).computeMetrics().single;

InkMotion stroke(List<Offset> points, {bool reverse = false}) {
  final builder = InkMotionBuilder();
  builder.add(metric(points), 4, reverse: reverse);
  return builder.build()!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const vertical = [Offset.zero, Offset(0, 120)];
  final down = stroke(vertical);

  test(
    'direction follows the board, including reversed and rotated strokes',
    () {
      final up = stroke(vertical, reverse: true);
      expect(up.pressureAt(.5), lessThan(down.pressureAt(.5)));
      expect(
        down.pressureAt(.5, rotation: math.pi),
        closeTo(up.pressureAt(.5), 1e-8),
      );
      expect(up.at(.5), down.at(.5));
    },
  );

  test('a corner eases pressure without changing the path or its clock', () {
    final turn = stroke([
      Offset.zero,
      const Offset(0, 60),
      const Offset(60, 60),
    ]);
    expect(turn.pressureAt(.5), lessThan(turn.pressureAt(.3)));
    expect(turn.pressureAt(.5), lessThan(turn.pressureAt(.7)));
    expect(turn.at(.5), const Offset(0, 60));
    expect(turn.pressureAt(0), 0);
    expect(turn.pressureAt(1), 0);
  });

  test('short dot peaks once and tapers on both sides', () {
    final dot = stroke([Offset.zero, const Offset(1, 0)]);
    expect(dot.pressureAt(.2), closeTo(dot.pressureAt(.8), 1e-6));
    expect(dot.pressureAt(.5), greaterThan(dot.pressureAt(.2)));
    expect(dot.pressureAt(.5), greaterThan(.7));
  });

  test('the tip travels in air between consecutive ink strokes', () {
    final builder = InkMotionBuilder();
    builder.add(metric(vertical), 4, seconds: 1);
    builder.add(metric(vertical), 4, seconds: 1, transferSeconds: 1);
    final pen = builder.build()!;
    expect(pen.at(.45), isNot(pen.at(.55)));
    for (final t in [.35, .45, .55, .65]) {
      expect(pen.pressureAt(t), 0);
    }
    expect(pen.pressureAt(.8), greaterThan(0));
  });

  test('a dot entirely between samples contributes only during contact', () {
    final builder = InkMotionBuilder();
    builder.add(metric(vertical), 4, seconds: .4);
    builder.add(
      metric([Offset.zero, const Offset(1, 0)]),
      4,
      seconds: .01,
      transferSeconds: .095,
    );
    builder.add(metric(vertical), 4, seconds: .4, transferSeconds: .095);
    final motion = builder.build()!;
    expect(motion.pressureAt(.48), 0);
    expect(motion.pressureAt(.52), 0);
    final mean = motion.averagePressure(.48, .52);
    expect(mean, inExclusiveRange(.05, .25));
    expect(motion.averagePressure(.41, .48), 0);
    expect(motion.averagePressure(.5, .5), motion.pressureAt(.5));
  });

  for (final arabic in [true, false]) {
    test(
      'shaped ${arabic ? "Arabic" : "Latin"} writing preserves contact after seeking',
      () async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final art = await store.load(
          Graphic(
            text: arabic ? 'بيت قلم' : 'flutter pub get',
            font: arabic ? 'Noto Sans Arabic' : 'Noto Sans',
            fontSize: 100,
            sourceJson: {writingKey: arabic ? arabicGuide : latinGuide},
          ),
        );
        final pen = art.writing!;
        final values = List.generate(401, (i) => pen.pressureAt(i / 400));
        expect(values, everyElement(inInclusiveRange(0, 1)));
        expect(values.sublist(1, 400), contains(0));
        expect(values.any((p) => p > .5), isTrue);
        final track = WristMotion.track(
          3,
          (t) => (point: pen.at(t / 3), pressure: pen.pressureAt(t / 3)),
          articulated: true,
          mechanics: true,
        );
        final before = track.jointsAt(.8);
        track.jointsAt(2.6);
        expect(track.jointsAt(.8), before);
        expect(track.at(3), restingWrist);
      },
    );
  }
}
