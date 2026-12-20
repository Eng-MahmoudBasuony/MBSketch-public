import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/color_stroke.dart';
import 'package:mbsketch/core/rendering/object_color.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'brush reverses along the tall axis and clips inside a slanted edge',
    () {
      final shape = <Offset>[
        const Offset(10, 10),
        const Offset(50, 10),
        const Offset(35, 180),
        const Offset(10, 180),
        const Offset(10, 10),
      ];
      final strokes = hatch(shape, 12).toList();
      final painted = Path();
      for (final (i, stroke) in strokes.indexed) {
        final a = stroke.sample(.2), b = stroke.sample(.8);
        expect((b.tip.dy - a.tip.dy).abs(), greaterThan(70));
        if (i > 0) {
          final previous = strokes[i - 1];
          final dy = previous.sample(.8).tip.dy - previous.sample(.2).tip.dy;
          expect(dy * (b.tip.dy - a.tip.dy), lessThan(0));
        }
        painted.addPath(stroke.sample(1).mask, Offset.zero);
      }
      expect(painted.contains(const Offset(20, 140)), isTrue);
      expect(painted.contains(const Offset(48, 140)), isFalse);
    },
  );

  test('open curves follow their bend without filling the space inside', () {
    final route = ObjectColor.prepare(const Size(200, 100), 2, [
      [const Offset(10, 10), const Offset(10, 80), const Offset(170, 80)],
    ])!;
    final ink = route.at(.4);
    expect(ink.mask.contains(const Offset(10, 42)), isTrue);
    expect(ink.mask.contains(const Offset(30, 55)), isFalse);
    expect(route.at(1).mask.contains(const Offset(30, 55)), isTrue);
    expect(route.at(.4).tip, ink.tip);
    expect(route.at(0).mask.getBounds().isEmpty, isTrue);
  });

  test('one rotated layer preserves both islands, motion and final pixels after reload', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    const settings = ProjectSettings();
    const svg =
        '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100" viewBox="0 0 200 100">';
    final finish = Graphic(
      width: 200,
      rotation: .25,
      x: 20,
      y: 30,
      svg: '$svg<rect width="200" height="100" fill="#ff6600"/></svg>',
      sourceJson: {
        traceFinishKey: true,
        colorSweepKey: true,
        objectColorKey: true,
      },
    );
    final guide = Graphic(
      width: 200,
      rotation: .25,
      x: 20,
      y: 30,
      svg:
          '$svg<path d="M 10 10 H 90 V 90 H 10 Z M 140 30 H 180 V 70 H 140 Z" fill="none" stroke="black"/></svg>',
      sourceJson: {traceOwnerKey: finish.id},
    );
    final doc = DoodleProject(
      scenes: [
        Scene(graphics: [guide, finish]),
      ],
    );
    final scene = DoodleProject.decode(doc.encode()).scenes.single;
    final plan = await ScenePlan.build(scene, settings, store);
    final route = plan.graphics.last.objectColor!;
    const a = Offset(50, 50), b = Offset(160, 50), gap = Offset(110, 50);
    var first = false, both = false;
    for (var i = 0; i < 100; i++) {
      final mask = route.at(i / 100).mask;
      if (mask.contains(gap)) break;
      if (mask.contains(a)) {
        if (mask.contains(b)) {
          both = true;
        } else {
          first = true;
        }
      }
    }
    expect(first && both, isTrue);
    final renderer = DoodleRenderer(store);
    Future<List<int>> pixels(double p, bool preview) async {
      final recorder = PictureRecorder();
      renderer.paintInk(
        Canvas(recorder),
        settings,
        plan.paintOrder,
        1 + p,
        showHand: false,
        usePreviewCache: preview,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(260, 180);
      final bytes = await image.toByteData();
      picture.dispose();
      image.dispose();
      return bytes!.buffer.asUint8List();
    }

    expect(await pixels(.3, true), orderedEquals(await pixels(.3, false)));
    expect(await pixels(.999999, false), orderedEquals(await pixels(1, false)));
    final legacy = finish.copyWith(
      sourceJson: {...finish.sourceJson}..remove(objectColorKey),
    );
    final old = await ScenePlan.build(
      Scene(graphics: [guide, legacy]),
      settings,
      store,
      previous: plan,
    );
    expect(old.graphics.last.objectColor, isNull);
  });
}
