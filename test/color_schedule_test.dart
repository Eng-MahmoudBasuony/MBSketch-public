import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/color_schedule.dart';
import 'package:mbsketch/core/rendering/color_work.dart';
import 'package:mbsketch/core/rendering/object_guides.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/features/automation/domain/tracing/separate_artwork.dart';

import 'automation/contracts/trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shape = ColorContour(const [
    Offset(10, 10),
    Offset(180, 10),
    Offset(180, 95),
    Offset(10, 95),
    Offset(10, 10),
  ], owner: 'a');
  Map<String, ColorWindow> allocate(
    double finish,
    VoiceClock clock,
    double ink,
  ) => allocateColor(
    const Size(200, 100),
    finish,
    [shape],
    {'a': (start: 1.0, clock: clock, ink: ink)},
    24,
  );
  test('protect short or heavily loaded guides and fully funded finishes', () {
    VoiceClock full(double seconds) => VoiceClock.read({
      'spans': [
        [0, seconds],
      ],
    }, seconds)!;
    expect(allocate(12, full(1), 1), isEmpty);
    expect(allocate(.2, full(1), 4), isEmpty);
    expect(allocate(.2, full(.18), 1), isEmpty);
  });
  test(
    'balance starts after the last word anchor and freezes during silence',
    () {
      final clock = VoiceClock.read({
        'spans': [
          [0, 1.8],
          [2.3, 2.5],
        ],
        'strokes': [
          [.3, .4],
          [.6, .75],
        ],
      }, 2.5)!;
      final w = allocate(.3, clock, 1)['a']!;
      expect(w.ink(.4), .4);
      expect(w.ink(.75), .75);
      expect(w.color(2.2), 0);
      expect(w.color(2.81), inExclusiveRange(0, 1));
      expect(w.color(2.81), w.color(3.29));
      expect(w.color(3.5), 1);
      expect(w.ink(clock.progress(1.85)), 1);
    },
  );
  test(
    'reopening preserves timing, active pen and preview/export parity',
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
      final layers = trace.layers;
      final legacy = await build(layers);
      expect(legacy.graphics.last.objectColor!.schedule, isNull);
      final finish = enableNarratedColor(layers.last);
      expect(identical(enableNarratedColor(finish), finish), isTrue);
      final updated = [...layers]..last = finish;
      final doc = DoodleProject(scenes: [Scene(graphics: updated)]);
      final scene = await build(
        DoodleProject.decode(doc.encode()).scenes.single.graphics,
      );
      final color = scene.graphics.last;
      final schedule = color.objectColor!.schedule!;
      final guide = scene.graphics.first;
      expect(scene.duration, legacy.duration);
      expect(
        scene.graphics.map((g) => g.start),
        legacy.graphics.map((g) => g.start),
      );
      final w = schedule.windows[guide.graphic.id]!;
      final time = guide.start + guide.duration - w.seconds * .5;
      expect(guideProgress(guide, scene.graphics, time), 1);
      expect(paintProgress(color, time), greaterThan(0));
      expect(time, lessThan(color.start));
      expect(paintProgress(color, 0), 0);
      Future<List<int>> render(double t, bool preview) async {
        final recorder = PictureRecorder();
        final pose = DoodleRenderer(store).paintInk(
          Canvas(recorder),
          settings,
          scene.paintOrder,
          t,
          showHand: false,
          usePreviewCache: preview,
        );
        expect(pose, isNotNull);
        final pic = recorder.endRecording();
        final image = await pic.toImage(960, 540);
        final bytes = await image.toByteData();
        image.dispose();
        pic.dispose();
        return bytes!.buffer.asUint8List();
      }

      final first = await render(time, true);
      await render(scene.graphics[1].start + .05, true);
      expect(await render(time, false), orderedEquals(first));
      expect(guideProgress(guide, [guide], time), guide.progress(time));
    },
  );
}
