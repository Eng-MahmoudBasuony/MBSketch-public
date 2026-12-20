import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/color_sweep.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/features/automation/domain/tracing/trace_image.dart';

import 'automation/contracts/trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the brush covers every sample once, with the tip on its leading edge',
    () {
      for (final seconds in [.2, .8, 3.5]) {
        final sweep = ColorSweep(const Size(960, 540), seconds);
        final painted = <Offset>{};
        for (var frame = 0; frame <= 120; frame++) {
          final mark = sweep.at(frame / 120);
          expect(mark.mask.getBounds().right, closeTo(mark.tip.dx, .001));
          for (var x = 15.0; x < 960; x += 30) {
            for (var y = 15.0; y < 540; y += 30) {
              final sample = Offset(x, y);
              if (mark.mask.contains(sample)) {
                painted.add(sample);
              } else if (painted.contains(sample)) {
                fail('lost $sample on frame $frame');
              }
            }
          }
          if (frame == 0) expect(painted, isEmpty);
        }
        expect(painted.length, 32 * 18);
      }
    },
  );

  test(
    'tracing persists the color pass and leaves old fades untouched',
    () async {
      const settings = ProjectSettings();
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final trace = await traceImage(await traceFixture(), settings, {
        'guide': ['M 20 20 L 900 20'],
      });
      final doc = DoodleProject(scenes: [Scene(graphics: trace.layers)]);
      final scene = DoodleProject.decode(doc.encode()).scenes.single;
      final plan = await ScenePlan.build(scene, settings, store);
      final color = plan.graphics.last;
      expect(usesColorSweep(color), isTrue);
      expect(
        guideOpacity(plan.graphics.first, plan.graphics, plan.duration, false),
        0,
      );
      expect(DoodleRenderer.drawingInterval(settings, color), isNotNull);
      final legacy = color.graphic.copyWith(
        sourceJson: {...color.graphic.sourceJson}..remove(colorSweepKey),
      );
      final fade = GraphicPlan(
        legacy,
        color.artwork,
        color.start,
        color.duration,
      );
      expect(DoodleRenderer.drawingInterval(settings, fade), isNull);

      Future<List<int>> render(
        GraphicPlan layer,
        double p,
        bool preview,
      ) async {
        final recorder = PictureRecorder();
        final pose = DoodleRenderer(store).paintInk(
          Canvas(recorder),
          settings,
          [layer],
          layer.start + layer.duration * p,
          showHand: false,
          usePreviewCache: preview,
        );
        if (layer == color && p == .5) {
          expect(pose!.point.dx, closeTo(480, .01));
        } else if (layer == fade || p == 1) {
          expect(pose, isNull);
        }
        final picture = recorder.endRecording();
        final image = await picture.toImage(960, 540);
        final bytes = await image.toByteData();
        image.dispose();
        picture.dispose();
        return bytes!.buffer.asUint8List();
      }

      final mid = await render(color, .5, true);
      expect(mid[3], 255);
      expect(mid[900 * 4 + 3], 0);
      expect(mid, orderedEquals(await render(color, .5, false)));
      expect((await render(fade, .5, false))[900 * 4 + 3], greaterThan(0));
      final settled = await render(color, 1, true);
      // Inside the black rectangle the wet wash is lighter than the dry shadow.
      const shadow = (100 * 960 + 140) * 4;
      expect(mid[shadow], greaterThan(settled[shadow]));
      expect(await render(color, .999999, false), orderedEquals(settled));
      expect(settled, orderedEquals(await render(fade, 1, false)));
    },
  );
}
