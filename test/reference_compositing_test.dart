import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/paint_reveal.dart';
import 'package:mbsketch/core/rendering/reference_compositing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Containment is conservative, nested, label-independent and respects manual barriers', () {
    Artwork art({bool filled = true, bool ink = true}) {
      final rec = PictureRecorder();
      Canvas(rec);
      return Artwork(
        rec.endRecording(),
        const Size(100, 100),
        [if (ink) Path()..addRect(const Rect.fromLTWH(1, 1, 98, 98))],
        [],
        contourReveal: PaintReveal(
          [],
          [],
          filled
              ? (Path()..addRect(const Rect.fromLTWH(2, 2, 96, 96)))
              : Path(),
          ink,
        ),
      );
    }

    final filled = art(),
        outline = art(filled: false),
        highlight = art(ink: false);
    final child = Graphic(
      name: 'نص English →',
      x: 30,
      y: 30,
      width: 10,
      height: 10,
      sourceJson: const {'FlutterReferenceSource': {}},
    );
    final inner = child.copyWith(x: 20, y: 20, width: 50, height: 50);
    final outer = child.copyWith(x: 0, y: 0, width: 100, height: 100);
    try {
      expect(
        referencePaintOrder([child, inner, outer], [outline, filled, filled]),
        [2, 1, 0],
      );
      expect(referencePaintOrder([child, outer], [outline, outline]), [0, 1]);
      expect(referencePaintOrder([child, outer], [outline, highlight]), [0, 1]);
      expect(
        referencePaintOrder(
          [child, outer.copyWith(rotation: .2)],
          [outline, filled],
        ),
        [0, 1],
      );
      expect(
        referencePaintOrder([child.copyWith(x: -5), outer], [outline, filled]),
        [0, 1],
      );
      expect(
        referencePaintOrder(
          [child, outer.copyWith(sourceJson: const {})],
          [outline, filled],
        ),
        [0, 1],
      );
      expect(
        referencePaintOrder(
          [
            child,
            outer.copyWith(
              sourceJson: const {
                'FlutterReferenceSource': {},
                'FlutterReferenceCompositing': 'layerOrder',
              },
            ),
          ],
          [outline, filled],
        ),
        [0, 1],
      );
      expect(
        referencePaintOrder(
          [child, child.copyWith(sourceJson: const {}), outer],
          [outline, outline, filled],
        ),
        [0, 1, 2],
      );
    } finally {
      filled.dispose();
      outline.dispose();
      highlight.dispose();
    }
  });

  test('Saved reference frame drawn after its folder cannot erase it', () async {
    final source = DoodleProject.decode(
      utf8.decode(
        gzip.decode(
          await File('test/fixtures/reference/frame-after-folder.json.gz')
              .readAsBytes(),
        ),
      ),
    );
    final project = source.copyWith(
      settings: source.settings.copyWith(showBrand: false),
    );
    final store = ArtworkStore();
    try {
      final encoded = project.encode();
      final plan = await ProjectPlan.build(project, store);
      final scene = plan.segments.single.plan;
      expect(scene.graphics.map((g) => g.start), [0, 2]);
      expect(
        scene.paintOrder.map((g) => g.graphic.id),
        scene.graphics.reversed.map((g) => g.graphic.id),
      );
      final renderer = DoodleRenderer(store);
      Future<Uint8List> frame(
        double t,
        bool exported, {
        bool hand = false,
      }) async {
        final recorder = PictureRecorder();
        renderer.paintProject(
          Canvas(recorder),
          const Size(960, 540),
          plan,
          t,
          hideHand: !hand,
          usePreviewCache: !exported,
          exportSample: exported
              ? ExportSample(t, sceneIndex: 0, sceneTime: t, hideHand: !hand)
              : null,
        );
        final picture = recorder.endRecording(),
            image = await picture.toImage(960, 540);
        final bytes = (await image.toByteData())!.buffer.asUint8List();
        if (Platform.environment['REFERENCE_COMPOSITING_EVIDENCE'] == '1') {
          await Directory('artifacts/reference-compositing')
              .create(recursive: true);
          await File(
            'artifacts/reference-compositing/frame-$t-${hand ? 'hand' : 'art'}.png',
          ).writeAsBytes(
            (await image.toByteData(format: ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
        }
        image.dispose();
        picture.dispose();
        return bytes;
      }

      // Explicit layer-order override reproduces the former occlusion, proving
      // the fixture actually exercises a white-filled frame above its folder.
      final legacy = ScenePlan(scene.scene, [
        for (final g in scene.graphics)
          GraphicPlan(
            g.graphic.copyWith(
              sourceJson: {
                ...g.graphic.sourceJson,
                'FlutterReferenceCompositing': 'layerOrder',
              },
            ),
            g.artwork,
            g.start,
            g.duration,
          ),
      ], scene.duration);
      final rec = PictureRecorder();
      renderer.paintScene(
        Canvas(rec),
        project.settings,
        legacy,
        4,
        showHand: false,
      );
      final pic = rec.endRecording(), old = await pic.toImage(960, 540);
      final oldBytes = (await old.toByteData())!.buffer.asUint8List();
      expect(oldBytes[(150 * 960 + 65) * 4], greaterThan(230));
      old.dispose();
      pic.dispose();
      final baseline = await frame(2, false);
      for (final t in [2.5, 3.5, 3.99, 4.0, 5.0, scene.duration]) {
        final actual = await frame(t, false), exported = await frame(t, true);
        expect(actual, exported);
        // Solid blue inside the original folder, not its transparent exterior.
        for (var y = 150; y < 160; y++) {
          for (var x = 65; x < 75; x++) {
            final i = (y * 960 + x) * 4;
            for (var c = 0; c < 4; c++) {
              expect(
                actual[i + c],
                closeTo(baseline[i + c], 3),
                reason:
                    'Folder obscured at $t ($x,$y); allow only antialias/background blending',
              );
            }
          }
        }
        if (t >= 4) {
          final white = (300 * 960 + 300) * 4;
          expect(
            actual[white],
            greaterThan(230),
            reason: 'Intentional panel fill remains',
          );
        }
      }
      await store.loadHands();
      final withHand = await frame(3, false, hand: true);
      expect(withHand, isNot(await frame(3, false)));
      expect(withHand, await frame(3, true, hand: true));
      expect(project.encode(), encoded);
    } finally {
      await store.dispose();
    }
  });
}
