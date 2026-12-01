import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/snapping.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('export preserves .NET midpoint-to-even frame rounding', () {
    expect(referenceRound(.5), 0);
    expect(referenceRound(1.5), 2);
    expect(referenceRound(2.5), 2);
    expect(referenceRound(3.5), 4);
  });
  test(
    'export rounds per scene and includes fifteen hand-free hold frames',
    () {
      final p = DoodleProject(scenes: [Scene(), Scene()]);
      final plan = ProjectPlan(p, [
        SceneSegment(ScenePlan(p.scenes[0], [], .05), 0, 0, Transition.none),
        SceneSegment(ScenePlan(p.scenes[1], [], .05), .05, 0, Transition.none),
      ], .1);
      final samples = exportSamples(plan);
      expect(samples.length, 19);
      expect(samples[2].time, .05);
      expect(samples.last.time, closeTo(.05 + 1 / 30, 1e-9));
      expect(samples.skip(4).every((s) => s.hideHand), isTrue);
    },
  );
  test('snapping excludes selected and hidden targets and uses eight screen pixels', () {
    final moving = Graphic(
      id: 'moving',
      x: 11,
      y: 100,
      width: 100,
      height: 100,
    );
    final scene = Scene(
      graphics: [
        moving,
        Graphic(id: 'hidden', x: 10, y: 100, visible: false),
      ],
    );
    expect(
      snapSelection(
        scene,
        {'moving'},
        const Size(960, 540),
        const Offset(-5, 0),
        1,
      ).delta.dx,
      -11,
    );
    expect(
      snapSelection(
        scene,
        {'moving'},
        const Size(960, 540),
        const Offset(-5, 0),
        2,
      ).delta.dx,
      -5,
    );
  });
  test(
    'rotation is optional, round-trips and keeps legacy projects unrotated',
    () {
      final legacy = Graphic.fromJson({
        'X': 10,
        'Y': 20,
        'Width': 100,
        'Height': 40,
      });
      expect(legacy.rotation, 0);
      final rotated = legacy.copyWith(rotation: math.pi / 2);
      final restored = Graphic.fromJson(rotated.toJson());
      expect(restored.rotation, closeTo(math.pi / 2, 1e-12));
      expect(graphicContains(restored, const Offset(60, 70)), isTrue);
      expect(graphicContains(restored, const Offset(105, 40)), isFalse);
      expect(graphicBounds(restored).width, closeTo(40, 1e-9));
      expect(graphicBounds(restored).height, closeTo(100, 1e-9));
    },
  );
  test('bundled hand size retains source PNG physical resolution', () async {
    final art = ArtworkStore();
    try {
      await art.loadHands();
      expect(art.handSizes[0]!.width, closeTo(840 * 96 / 111, .1));
      expect(art.handSizes[0]!.height, greaterThan(900));
    } finally {
      await art.dispose();
    }
  });
}
