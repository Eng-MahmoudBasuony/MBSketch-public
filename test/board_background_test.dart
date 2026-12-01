import 'dart:ui' as ui;

import 'package:archive/archive.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/board_background_painter.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/background_picker.dart';
import 'package:mbsketch/core/media/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'legacy boards stay default; every background survives copy and JSON',
    () {
      for (var board = 0; board < 3; board++) {
        final legacy = ProjectSettings.fromJson({'BoardType': board});
        expect(legacy.boardBackground, BoardBackground.board);
        expect(
          legacy.background,
          const [
            Color(0xffffffff),
            Color(0xff222222),
            Color(0xff006400),
          ][board],
        );
      }
      for (final value in BoardBackground.values) {
        final settings = ProjectSettings(
          board: 2,
          boardBackground: value,
          backgroundColor: 0xff123456,
        );
        final restored = ProjectSettings.fromJson(
          settings.copyWith(strokeWidth: 5).toJson(),
        );
        expect(restored.boardBackground, value);
        expect(restored.board, 2);
        expect(restored.backgroundColor, 0xff123456);
      }
      expect(
        ProjectSettings.fromJson({'MBSketchBackground': 'future'})
            .boardBackground,
        BoardBackground.board,
      );
    },
  );
  test('transparent render retains source alpha and transitions erase without white', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final project = DoodleProject(
      settings: const ProjectSettings(
        hand: 4,
        boardBackground: BoardBackground.transparent,
        transition: Transition.crossfade,
        transitionDuration: 1,
      ),
      scenes: [
        Scene(
          graphics: [
            Graphic(
              svg: '<svg width="100" height="100"><rect width="100" height="100" fill="red" fill-opacity=".5"/></svg>',
              duration: 0,
            ),
            Graphic(
              svg: '<svg width="10" height="10"><path d="M0 0L10 10"/></svg>',
              x: 300,
              duration: 1,
            ),
          ],
        ),
        Scene(),
      ],
    );
    final plan = await ProjectPlan.build(project, store);
    final renderer = DoodleRenderer(store);
    for (final export in [false, true]) {
      final image = await renderer.frame(
        plan,
        1.5,
        scale: 1,
        exportSample: export
            ? const ExportSample(
                1.5,
                sceneIndex: 0,
                sceneTime: .9666667,
                transitionSegmentIndex: 1,
                transitionProgress: .5,
              )
            : null,
      );
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      expect(data.getUint8((200 * image.width + 200) * 4 + 3), 0);
      final pixel = (50 * image.width + 50) * 4;
      expect(data.getUint8(pixel), 255);
      expect(data.getUint8(pixel + 3), closeTo(64, 2));
      image.dispose();
    }
    await expectLater(
      ExportService().mp4(plan, renderer, (_) {}),
      throwsUnsupportedError,
    );
  });
  test('PNG sequence keeps alpha without exporting checkerboard', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final plan = await ProjectPlan.build(
      DoodleProject(
        settings: const ProjectSettings(
          hand: 4,
          boardBackground: BoardBackground.transparent,
        ),
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="20" height="20"><rect width="20" height="20" fill="red"/></svg>',
                duration: 0,
              ),
            ],
          ),
        ],
      ),
      store,
    );
    final zip = await ExportService().pngSequence(
      plan,
      DoodleRenderer(store),
      (_) {},
    );
    final archive = ZipDecoder().decodeBytes(zip);
    expect(archive.files.length, 16);
    final codec = await ui.instantiateImageCodec(archive.files.first.content);
    final frame = await codec.getNextFrame();
    final bytes = (await frame.image.toByteData())!;
    expect(bytes.getUint8((500 * frame.image.width + 500) * 4 + 3), 0);
    expect(bytes.getUint8((20 * frame.image.width + 20) * 4 + 3), 255);
    frame.image.dispose();
    codec.dispose();
  });
  test('all opaque presets cover the frame and default stays white', () async {
    for (final background in BoardBackground.values.where(
      (v) => v != BoardBackground.transparent,
    )) {
      final recorder = ui.PictureRecorder();
      BoardBackgroundPainter.paint(
        Canvas(recorder),
        const Size(128, 72),
        ProjectSettings(boardBackground: background),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(128, 72);
      picture.dispose();
      final bytes = (await image.toByteData())!;
      for (final pixel in [0, 128 * 36 + 64, 128 * 72 - 1]) {
        expect(bytes.getUint8(pixel * 4 + 3), 255, reason: background.name);
      }
      if (background == BoardBackground.board) {
        expect(bytes.getUint8(0), 255);
      }
      image.dispose();
    }
  });
  testWidgets(
    'picker selects transparency without changing default automatically',
    (tester) async {
      BoardBackground? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BackgroundPicker(
                settings: const ProjectSettings(),
                onChanged: (v) => selected = v,
              ),
            ),
          ),
        ),
      );
      expect(selected, isNull);
      await tester.tap(find.text('Transparent'));
      expect(selected, BoardBackground.transparent);
      expect(tester.takeException(), isNull);
    },
  );
}
