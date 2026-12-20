import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/color_sweep.dart';
import 'package:mbsketch/core/rendering/object_guides.dart';
import 'package:mbsketch/core/rendering/pen_transfer.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/features/automation/domain/tracing/separate_artwork.dart';

import 'automation/contracts/trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const a = (point: Offset.zero, scale: 1.0);
  PenTransfer? plan(double dx, {double start = 1}) => PenTransfer.plan(
    a,
    (point: Offset(dx, 0), scale: .55),
    start,
    2,
    960,
    24,
  );

  test('travel eases into contact and freezes completed ink', () {
    final flight = plan(600)!;
    expect(flight.lift, lessThan(plan(100)!.lift));
    expect(flight.paintTime(.8), .8);
    expect(flight.paintTime(1), 1);
    expect(flight.paintTime(2.1), 2.1);
    expect(flight.at(flight.lift), a);
    final mid = (flight.lift + 2) / 2;
    expect(flight.paintTime(mid), 2);
    expect(flight.at(mid)!.point.dy, isNegative);
    expect(flight.at(mid)!.point.dx, closeTo(300, 1e-8));
    expect(flight.at(2 - 1e-6)!.point.dx, closeTo(600, 1e-5));
    expect(flight.at(2), isNull);
    expect(flight.at(.99), isNull);
  });
  test('nearby contacts and very short tails keep original timing', () {
    expect(plan(5), isNull);
    expect(plan(800, start: 1.9), isNull);
    expect(plan(800, start: 1.8)!.lift, greaterThanOrEqualTo(1.8 + 2 / 24));
  });
  test('right-side sweep mirrors both pigment and tip', () {
    const size = Size(240, 120);
    final left = ColorSweep(size, 1),
        right = ColorSweep(size, 1, fromRight: true);
    for (final t in [0.0, .23, .57, .82, 1.0]) {
      final l = left.at(t), r = right.at(t);
      expect(r.tip, Offset(size.width - l.tip.dx, l.tip.dy));
      expect(
        r.mask.getBounds().width,
        closeTo(l.mask.getBounds().width, .0001),
      );
    }
  });
  test(
    'narrated trace moves the pen without painting between objects',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      const settings = ProjectSettings();
      Future<ScenePlan> build(List<Graphic> layers) =>
          ScenePlan.build(Scene(graphics: layers), settings, store);
      final source = (await build([await traceFixture()])).graphics.single;
      final trace = await separateArtwork(
        source,
        store,
        settings,
        {'separate': 'visual'},
        () => true,
        (_, _, _, _) async => [
          (name: 'left', paths: ['M 4 5 L 42 5 L 42 45 L 4 45 Z']),
          (name: 'right', paths: ['M 54 5 L 91 5 L 91 45 L 54 45 Z']),
        ],
      );
      final legacy = await build(trace.layers);
      expect(legacy.graphics.every((g) => g.transfer == null), isTrue);
      final scene = await build(
        [...trace.layers]..last = enableNarratedColor(trace.layers.last),
      );
      expect(scene.duration, legacy.duration);
      expect(legacy.graphics.every((g) => g.wrist == null), isTrue);
      final flight = scene.graphics.first.transfer!;
      expect(scene.graphics.first.wrist, isNotNull);
      expect(flight.end, scene.graphics[1].start);
      final layers = scene.graphics.map((g) => g.graphic).toList();
      final first = layers.first;
      layers.first = first.copyWith(
        duration: 2,
        sourceJson: {
          ...first.sourceJson,
          voiceClockKey: {
            'spans': [
              [0, .75],
              [1.25, 2],
            ],
            'strokes': [
              [.6, .6],
            ],
          },
        },
      );
      final paused = await build(layers);
      final resumed = paused.graphics.first.transfer!;
      expect(resumed.start, greaterThanOrEqualTo(first.delay + 1.4 - 1e-8));
      expect(resumed.paintTime(first.delay + 1), first.delay + 1);
      expect(
        paused.graphics.handAt(first.delay + .8),
        paused.graphics.handAt(first.delay + 1.2),
      );
      layers[1] = layers[1].copyWith(delay: .2);
      expect((await build(layers)).graphics.first.transfer, isNull);

      final renderer = DoodleRenderer(store);
      Future<List<int>> sample(double fraction) async {
        final t = flight.lift + (flight.end - flight.lift) * fraction;
        final recorder = PictureRecorder();
        final pose = renderer.paintInk(
          Canvas(recorder),
          settings,
          scene.paintOrder,
          t,
          showHand: false,
        );
        expect(pose!.point, flight.at(t)!.point);
        final picture = recorder.endRecording();
        final image = await picture.toImage(960, 540);
        final bytes = await image.toByteData();
        image.dispose();
        picture.dispose();
        return bytes!.buffer.asUint8List();
      }

      final late = await sample(.9);
      expect(await sample(.1), orderedEquals(late));
    },
  );
}
