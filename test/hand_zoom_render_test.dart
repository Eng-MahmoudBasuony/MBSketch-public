import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'all bundled hands retain IDs and nib alignment across zoom levels',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      await store.loadHands();
      for (var id = 0; id < 6 + additionalHands.length; id++) {
        expect(
          ProjectSettings.fromJson(ProjectSettings(hand: id).toJson()).hand,
          id,
        );
      }
      for (final id in [13, 14]) {
        final hand = additionalHands[id - 6];
        final image = store.hands[id]!;
        expect(
          ui.Size(image.width.toDouble(), image.height.toDouble()),
          hand.sourceSize,
        );
        final rgba = (await image.toByteData())!;
        int alpha(int x, int y) => rgba.getUint8((y * image.width + x) * 4 + 3);
        expect(alpha(hand.tip.dx.toInt(), hand.tip.dy.toInt()), 255);
        expect(alpha(image.width - 1, 0), 0);
        expect(alpha(image.width - 1, image.height - 1), 0);
      }
      for (var id = 0; id < 4; id++) {
        final name = ['Light-Skin', 'Dark-Skin', 'Cartoon', 'ScrapBook'][id];
        final bytes = await rootBundle.load('assets/hands/$name.png');
        expect(
          store.handSizes[id],
          pngLogicalSize(bytes.buffer.asUint8List(), store.hands[id]!),
        );
      }
      for (var id = 6; id < 6 + additionalHands.length; id++) {
        final hand = additionalHands[id - 6];
        final size = store.handSizes[id]!;
        expect(size.height, store.handSizes[0]!.height);
        expect(
          size.aspectRatio,
          store.hands[id]!.width / store.hands[id]!.height,
        );
        expect(
          ProjectSettings.fromJson(ProjectSettings(hand: id).toJson()).hand,
          id,
        );
        for (final zoom in [.1, .2, .5, 1.0, 2.0, 8.0]) {
          for (final point in [
            const ui.Offset(15.125, 200.875),
            const ui.Offset(-80.25, 70.125),
          ]) {
            final rect = hand.placement(point, displaySize: size);
            final nib =
                rect.topLeft +
                ui.Offset(
                  hand.tip.dx / hand.sourceSize.width * rect.width,
                  hand.tip.dy / hand.sourceSize.height * rect.height,
                );
            const pan = ui.Offset(-19.75, 7.125);
            expect(
              ((nib * zoom + pan) - (point * zoom + pan)).distance,
              lessThan(1e-9),
            );
          }
        }
      }
    },
  );

  test(
    'minified moving hand texture does not alias between black and white',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (var y = 0; y < 256; y++) {
        for (var x = 0; x < 256; x++) {
          canvas.drawRect(
            ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
            ui.Paint()
              ..color = ui.Color((x + y).isEven ? 0xff000000 : 0xffffffff),
          );
        }
      }
      final picture = recorder.endRecording();
      final texture = await picture.toImage(256, 256);
      picture.dispose();
      final png = (await texture.toByteData(format: ui.ImageByteFormat.png))!;
      texture.dispose();
      final encoded = base64Encode(png.buffer.asUint8List());
      await store.loadCustomHand(encoded);
      final project = DoodleProject(
        settings: ProjectSettings(hand: 5, customHand: encoded),
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="10" height="10"><path d="M0 0 L10 0"/></svg>',
                x: 150,
                y: 100,
                width: 10,
                height: 10,
                duration: 2,
              ),
            ],
          ),
        ],
      );
      final plan = await ProjectPlan.build(project, store);
      final renderer = DoodleRenderer(store);
      for (final t in [.3, .5, .7]) {
        final frame = await renderer.frame(plan, t, scale: .2);
        final data = (await frame.toByteData())!;
        var min = 255, max = 0;
        for (var y = 25; y < 60; y++) {
          for (var x = 38; x < 72; x++) {
            final value = data.getUint8((y * frame.width + x) * 4);
            if (value < min) min = value;
            if (value > max) max = value;
          }
        }
        frame.dispose();
        expect(max - min, lessThan(20), reason: 'subpixel movement at t=$t');
      }
    },
  );

  test(
    'preview and export share hand rendering during camera zoom out',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      await store.loadHands();
      final renderer = DoodleRenderer(store);
      final recorder = ui.PictureRecorder();
      final review = ui.Canvas(recorder);
      for (final id in [0, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14]) {
        final project = DoodleProject(
          settings: ProjectSettings(hand: id),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg width="100" height="100"><path d="M0 0 L100 100"/></svg>',
                  x: 100,
                  y: 100,
                  width: 100,
                  height: 100,
                  duration: 2,
                ),
              ],
              cameras: [CameraMove(start: 0, end: 2, fromZoom: 1, toZoom: .2)],
            ),
          ],
        );
        final plan = await ProjectPlan.build(project, store);
        for (final t in [.5, 1.5]) {
          final preview = await renderer.frame(plan, t, scale: .4);
          final exported = await renderer.frame(
            plan,
            t,
            scale: .4,
            exportSample: ExportSample(t, sceneIndex: 0, sceneTime: t),
          );
          expect(
            (await preview.toByteData())!.buffer.asUint8List(),
            (await exported.toByteData())!.buffer.asUint8List(),
            reason: 'hand=$id t=$t',
          );
          if (id == 0 || id == 12) {
            review.drawImage(
              preview,
              ui.Offset(
                t == .5 ? 0 : preview.width.toDouble(),
                id == 0 ? 0 : preview.height.toDouble(),
              ),
              ui.Paint(),
            );
          }
          preview.dispose();
          exported.dispose();
        }
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(768, 432);
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory('artifacts/hand-orientation').create(recursive: true);
      await File('artifacts/hand-orientation/zoom-render-review.png')
          .writeAsBytes(data.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    },
  );
}
