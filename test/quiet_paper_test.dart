import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/board_background_painter.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'new projects use soft paper; legacy and explicit backgrounds survive',
    () {
      final fresh = DoodleProject();
      expect(fresh.settings.boardBackground, BoardBackground.quietPaper);
      expect(
        DoodleProject.decode(fresh.encode()).settings.boardBackground,
        BoardBackground.quietPaper,
      );
      expect(
        DoodleProject.decode('{"Scenes":[]}').settings.boardBackground,
        BoardBackground.board,
      );
      for (final value in BoardBackground.values) {
        final saved = DoodleProject(
          settings: ProjectSettings(boardBackground: value),
        );
        expect(
          DoodleProject.decode(saved.encode()).settings.boardBackground,
          value,
        );
      }
    },
  );

  test(
    'paper is uniformly F5F3EE with only faint grain at every aspect ratio',
    () async {
      for (final size in [
        const ui.Size(960, 540),
        const ui.Size(540, 960),
        const ui.Size(540, 540),
      ]) {
        final recorder = ui.PictureRecorder();
        BoardBackgroundPainter.paint(
          ui.Canvas(recorder),
          size,
          DoodleProject().settings,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        final bytes = (await image.toByteData())!.buffer.asUint8List();
        var grain = 0;
        var plain = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          for (var c = 0; c < 3; c++) {
            expect(
              (bytes[i + c] - [245, 243, 238][c]).abs(),
              lessThanOrEqualTo(3),
            );
          }
          expect(bytes[i + 3], 255);
          if (bytes[i] == 245) {
            plain++;
          } else {
            grain++;
          }
        }
        expect(plain, greaterThan(grain));
        expect(grain, greaterThan(100));
        image.dispose();
        picture.dispose();
      }
    },
  );

  test(
    'soft paper is stable over time and identical in preview and PNG export',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final project = DoodleProject(
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="100" height="100"><rect width="100" height="100" fill="#2878cc"/></svg>',
                x: 0,
                y: 0,
                width: 100,
                height: 100,
                duration: 0,
              ),
            ],
          ),
        ],
      );
      final plan = await ProjectPlan.build(project, store);
      final renderer = DoodleRenderer(store);
      final first = await renderer.frame(plan, 0, hideHand: true);
      final later = await renderer.frame(plan, 1, hideHand: true);
      final data = (await first.toByteData())!.buffer.asUint8List();
      expect((await later.toByteData())!.buffer.asUint8List(), data);
      expect(data.sublist(0, 4), [40, 120, 204, 255]);
      final zip = ZipDecoder().decodeBytes(
        await ExportService().pngSequence(plan, renderer, (_) {}),
      );
      final codec = await ui.instantiateImageCodec(zip.files.last.content);
      final exported = (await codec.getNextFrame()).image;
      expect((await exported.toByteData())!.buffer.asUint8List(), data);
      if (Platform.environment['PAPER_EVIDENCE'] != null) {
        final study = await ProjectPlan.build(
          DoodleProject(
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    text: 'نفهمها خطوة بخطوة',
                    x: 245,
                    y: 75,
                    width: 470,
                    height: 55,
                    duration: 0,
                  ),
                  Graphic(
                    svg: File(
                      'test/fixtures/svg_filters/hook_02_enter_action.svg',
                    ).readAsStringSync(),
                    x: 155,
                    y: 185,
                    width: 220,
                    height: 245,
                    duration: 0,
                  ),
                  Graphic(
                    svg: File(
                      'test/fixtures/svg_filters/hook_03_behind_command.svg',
                    ).readAsStringSync(),
                    x: 460,
                    y: 185,
                    width: 340,
                    height: 245,
                    duration: 0,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final image = await renderer.frame(study, 0, scale: 2, hideHand: true);
        File('/tmp/mbsketch-soft-paper.png').writeAsBytesSync(
          (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
        image.dispose();
      }
      first.dispose();
      later.dispose();
      exported.dispose();
      codec.dispose();
    },
  );
}
