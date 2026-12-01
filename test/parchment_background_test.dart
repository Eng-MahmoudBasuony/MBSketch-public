import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/board_background_painter.dart';
import 'package:mbsketch/core/rendering/parchment_background.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/background_picker.dart';

Future<ui.Image> background(ui.Size size) async {
  await ParchmentBackground.ensureLoaded();
  final recorder = ui.PictureRecorder();
  BoardBackgroundPainter.paint(
    ui.Canvas(recorder),
    size,
    const ProjectSettings(boardBackground: BoardBackground.parchment),
  );
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(size.width.round(), size.height.round());
  } finally {
    picture.dispose();
  }
}

Future<List<int>> pixel(ui.Image image, int x, int y) async {
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  ))!.buffer.asUint8List();
  final i = (y * image.width + x) * 4;
  return bytes.sublist(i, i + 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'camera movement keeps the paper identity anchored and hand colors intact',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 20, 20),
        ui.Paint()..color = const ui.Color(0xffff0000),
      );
      final picture = recorder.endRecording();
      store.hands[0] = await picture.toImage(20, 20);
      store.handSizes[0] = const ui.Size(20, 20);
      picture.dispose();
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(
            boardBackground: BoardBackground.parchment,
          ),
          scenes: [
            Scene(
              cameras: [CameraMove(toZoom: 1.5)],
              graphics: [
                Graphic(
                  svg: '<svg width="100" height="100"><path d="M0 0L100 100"/></svg>',
                  x: 200,
                  y: 160,
                  width: 100,
                  height: 100,
                  duration: 2,
                ),
              ],
            ),
          ],
        ),
        store,
      );
      final frame = await DoodleRenderer(store).frame(plan, 1, scale: 1);
      final bytes = (await frame.toByteData())!.buffer.asUint8List();
      var red = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        if (bytes[i] == 255 &&
            bytes[i + 1] == 0 &&
            bytes[i + 2] == 0 &&
            bytes[i + 3] == 255) {
          red++;
        }
      }
      expect(red, greaterThan(100));
      // Paper remains anchored while the camera moves the artwork.
      final base = await DoodleRenderer(store).frame(plan, 0, scale: 1);
      const logo = ui.Offset(900, 500);
      expect(
        await pixel(frame, logo.dx.round(), logo.dy.round()),
        await pixel(base, logo.dx.round(), logo.dy.round()),
      );
      frame.dispose();
      base.dispose();
    },
  );
  test('new preset preserves source resolution and existing background identifiers', () async {
    expect(BoardBackground.values.take(15).map((v) => v.name), [
      'board',
      'black',
      'green',
      'transparent',
      'solid',
      'notebook',
      'graph',
      'cream',
      'chalk',
      'softgrad',
      'warmwhite',
      'blueprint',
      'kraft',
      'dark',
      'linen',
    ]);
    final project = DoodleProject(
      settings: const ProjectSettings(
        boardBackground: BoardBackground.parchment,
      ),
    );
    expect(
      DoodleProject.decode(project.encode()).settings.boardBackground,
      BoardBackground.parchment,
    );
    expect(ProjectSettings.fromJson({}).boardBackground, BoardBackground.board);
    final codec = await ui.instantiateImageCodec(
      await File('assets/backgrounds/branded-parchment.png').readAsBytes(),
    );
    final source = (await codec.getNextFrame()).image;
    expect(
      ui.Size(source.width.toDouble(), source.height.toDouble()),
      ParchmentBackground.sourceSize,
    );
    source.dispose();
    codec.dispose();
  });
  test('paper fills every aspect ratio without the personal logo', () async {
    for (final size in [
      const ui.Size(960, 540),
      const ui.Size(540, 960),
      const ui.Size(540, 540),
    ]) {
      final image = await background(size);
      final corner = await pixel(image, 0, 0);
      expect(corner[0], greaterThan(200));
      expect(corner[3], 255);
      final middle = await pixel(image, image.width ~/ 2, image.height ~/ 2);
      expect(middle[0], greaterThan(200));
      expect(middle[3], 255);
      // The whole rendered paper must match a direct crop of the unchanged
      // unbranded source texture, including the former logo area.
      final codec = await ui.instantiateImageCodec(
        await File(ParchmentBackground.asset).readAsBytes(),
      );
      final original = (await codec.getNextFrame()).image;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.scale(size.height / 720);
      final designSize = ui.Size(size.width * 720 / size.height, 720);
      final scale =
          designSize.width / ParchmentBackground.paperSource.width >
              designSize.height / ParchmentBackground.paperSource.height
          ? designSize.width / ParchmentBackground.paperSource.width
          : designSize.height / ParchmentBackground.paperSource.height;
      canvas.drawImageRect(
        original,
        ui.Rect.fromCenter(
          center: ParchmentBackground.paperSource.center,
          width: designSize.width / scale,
          height: designSize.height / scale,
        ),
        ui.Offset.zero & designSize,
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final expected = await picture.toImage(
        size.width.round(),
        size.height.round(),
      );
      expect(
        (await image.toByteData())!.buffer.asUint8List(),
        (await expected.toByteData())!.buffer.asUint8List(),
      );
      expected.dispose();
      picture.dispose();
      original.dispose();
      codec.dispose();
      image.dispose();
    }
  });
  test('artwork keeps exact colors at all edges and the former logo area', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    Future<ui.Image> frame(String fill) async {
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            boardBackground: BoardBackground.parchment,
          ),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg:
                      '<svg width="960" height="540"><rect width="960" height="540" fill="$fill"/></svg>',
                  width: 960,
                  height: 540,
                  duration: 0,
                ),
              ],
            ),
          ],
        ),
        store,
      );
      return DoodleRenderer(store).frame(plan, 0, scale: 1, hideHand: true);
    }

    final base = await background(const ui.Size(960, 540));
    final white = await frame('white');
    final black = await frame('black');
    expect(await pixel(white, 480, 270), [255, 255, 255, 255]);
    expect(await pixel(black, 480, 270), [0, 0, 0, 255]);
    for (final point in [
      [0, 0],
      [959, 0],
      [0, 539],
      [959, 539],
    ]) {
      expect(await pixel(black, point[0], point[1]), [0, 0, 0, 255]);
    }
    const x = 900, y = 500;
    expect(await pixel(black, x, y), [0, 0, 0, 255]);
    final blue = await frame("#2878cc");
    expect(await pixel(blue, x, y), [40, 120, 204, 255]);
    expect(await pixel(blue, 0, 0), [40, 120, 204, 255]);
    blue.dispose();
    base.dispose();
    white.dispose();
    black.dispose();
  });
  test('paper preview and PNG export agree and 4K drawing stays at output resolution', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final plan = await ProjectPlan.build(
      DoodleProject(
        settings: const ProjectSettings(
          hand: 4,
          boardBackground: BoardBackground.parchment,
          videoWidth: 480,
          videoHeight: 270,
        ),
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="100" height="100"><path d="M10 10L90 90" fill="none" stroke="black" stroke-width="4"/></svg>',
                x: 250,
                y: 160,
                width: 200,
                height: 200,
                duration: 0,
              ),
            ],
          ),
        ],
      ),
      store,
    );
    final renderer = DoodleRenderer(store);
    final preview = await renderer.frame(plan, 0, hideHand: true);
    final zip = ZipDecoder().decodeBytes(
      await ExportService().pngSequence(plan, renderer, (_) {}),
    );
    final codec = await ui.instantiateImageCodec(zip.files.last.content);
    final exported = (await codec.getNextFrame()).image;
    expect(
      (await exported.toByteData())!.buffer.asUint8List(),
      (await preview.toByteData())!.buffer.asUint8List(),
    );
    preview.dispose();
    exported.dispose();
    codec.dispose();
    final large = await renderer.frame(plan, 0, scale: 4, hideHand: true);
    expect(large.width, 3840);
    expect(large.height, 2160);
    if (Platform.environment['PARCHMENT_EVIDENCE'] != null) {
      File('/tmp/mbsketch-parchment-preview.png').writeAsBytesSync(
        (await large.toByteData(format: ui.ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
      final study = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            boardBackground: BoardBackground.parchment,
          ),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  text: 'نفهمها خطوة بخطوة',
                  x: 245,
                  y: 75,
                  width: 470,
                  height: 55,
                  fontSize: 48,
                  color: 0xff403022,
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
      final studyImage = await renderer.frame(
        study,
        0,
        scale: 2,
        hideHand: true,
      );
      File('/tmp/mbsketch-study-paper.png').writeAsBytesSync(
        (await studyImage.toByteData(format: ui.ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
      studyImage.dispose();
    }
    large.dispose();
  });
  testWidgets(
    'picker exposes an optional paper preset without changing the existing default',
    (tester) async {
      await tester.runAsync(ParchmentBackground.ensureLoaded);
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
      await tester.pumpAndSettle();
      expect(selected, isNull);
      await tester.ensureVisible(find.text('Branded paper'));
      await tester.tap(find.text('Branded paper'));
      expect(selected, BoardBackground.parchment);
      expect(tester.takeException(), isNull);
    },
  );
}
