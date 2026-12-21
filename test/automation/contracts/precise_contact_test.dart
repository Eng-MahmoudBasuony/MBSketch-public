import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';
import 'package:mbsketch/core/rendering/hand_contact.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each short dot has contact at every frame phase', () {
    final builder = InkMotionBuilder();
    for (final x in [0.0, 120.0, 130.0]) {
      final line = Path()
        ..moveTo(x, 0)
        ..lineTo(x + (x == 0 ? 100 : 1), 0);
      builder.add(line.computeMetrics().single, 2, tap: x > 0);
    }
    final ink = builder.build()!;
    expect(ink.holdTaps(3), same(ink));
    for (final fps in [24, 30, 60]) {
      final adjusted = ink.holdTaps(fps.toDouble());
      expect(adjusted.at(0), ink.at(0));
      expect(adjusted.at(1), ink.at(1));
      for (var phase = 0; phase < 10; phase++) {
        final hits = <int>{};
        for (var i = fps - 1; i >= 0; i--) {
          final p = (i + phase / 10) / fps;
          if (adjusted.touchingTap(p)) hits.add(adjusted.at(p).dx.floor());
        }
        expect(hits, {120, 130});
      }
    }
  });

  test('Latin dotted guides distinguish the tap from the stem', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    for (final word in ['Rainfall', 'j', 'Earth']) {
      final art = await store.load(
        Graphic(
          text: word,
          font: 'Noto Sans',
          fontSize: 48,
          sourceJson: const {writingKey: automaticGuide},
        ),
      );
      expect(art.writing!.hasTaps, word != 'Earth');
    }
  });

  test(
    'contact flight finishes before the next cue and respects gaps',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      Graphic title(double x, double delay) => Graphic(
        text: 'تردد',
        font: 'Noto Sans Arabic',
        fontSize: 48,
        x: x,
        duration: 1,
        delay: delay,
        sourceJson: const {
          writingKey: automaticGuide,
          voiceClockKey: {
            'spans': [
              [0, 1],
            ],
          },
        },
      );
      Future<ScenePlan> build(bool enabled, double delay) => ScenePlan.build(
        Scene(
          graphics: [title(10, 0), title(500, delay)],
          sourceJson: {handContactKey: enabled},
        ),
        const ProjectSettings(),
        store,
      );
      final old = await build(false, 0);
      final scene = await build(true, 0);
      expect(old.graphics.first.transfer, isNull);
      expect((await build(true, .1)).graphics.first.transfer, isNull);
      expect(scene.duration, old.duration);
      expect(scene.graphics.last.start, 1);
      final flight = scene.graphics.first.transfer!;
      final picture = PictureRecorder();
      Canvas(picture);
      final blank = Artwork(picture.endRecording(), const Size(1, 1), [], []);
      addTearDown(blank.picture.dispose);
      final mixed = [
        scene.graphics.first,
        GraphicPlan(title(500, 0), blank, 1, 1),
      ];
      expect(mixed.writingWeight(flight.lift), 1);
      expect(mixed.writingWeight((flight.lift + 1) / 2), closeTo(.5, 1e-6));
      expect(mixed.writingWeight(1), 0);
      expect(flight.end, 1);
      expect(flight.at(1), isNull);
      expect(flight.at(flight.lift), flight.from);
      expect(flight.at(1 - 1e-6)!.point.dx, closeTo(flight.to.point.dx, .001));
      expect(flight.paintTime((flight.lift + 1) / 2), 1);
    },
  );
}
