import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/graphic_file_export.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/timeline_layout.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/image_elements/application/image_import.dart';

Future<Uint8List> docsPng() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(10, 10, 180, 80),
    ui.Paint()..color = const ui.Color(0xffffffff),
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(20, 20, 100, 10),
    ui.Paint()..color = const ui.Color(0xff1565c0),
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(20, 45, 160, 4),
    ui.Paint()..color = const ui.Color(0xff222222),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(200, 100);
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

Future<ui.Image> previewFrame(
  DoodleRenderer renderer,
  ProjectPlan plan,
  double time,
) async {
  final recorder = ui.PictureRecorder();
  final size = plan.project.settings.size;
  renderer.paintProject(ui.Canvas(recorder), size, plan, time, hideHand: true);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(size.width.round(), size.height.round());
  } finally {
    picture.dispose();
  }
}

Graphic underline() => DrawingGeometry.graphic(
  DrawingStroke(
    tool: DrawingTool.line,
    style: const DrawingStyle(color: 0xffff0000, width: 4),
    points: const [ui.Offset(20, 55), ui.Offset(120, 55)],
  ),
  name: 'Underline',
).copyWith(delay: 1, duration: 1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() => store = ArtworkStore());
  tearDown(() async => store.dispose());

  test(
    'New and saved pen strokes use SVG sequencing without timing options',
    () async {
      final image = await ImageImport(store)
          .create('Docs', await docsPng(), const ui.Size(960, 540));
      for (final legacy in [false, true]) {
        final editor = EditorCubit(
          store,
          project: DoodleProject(
            scenes: [
              Scene(graphics: [image]),
            ],
          ),
        );
        try {
          for (var i = 0; i < 3; i++) {
            editor.add(
              underline().copyWith(
                delay: 0,
                y: 55.0 + i * 15,
                sourceJson: freezeSource(
                  legacy ? {'FlutterIndependentTiming': true} : {},
                ),
              ),
            );
          }
          final before = editor.state.project.encode();
          final reopened = DoodleProject.decode(before);
          final plan = await ScenePlan.build(
            reopened.scenes.single,
            reopened.settings,
            store,
          );
          expect(plan.graphics.map((g) => g.start), [0, 5, 6, 7]);
          for (final t in [5.5, 6.5, 7.5]) {
            expect(
              plan.graphics
                  .skip(1)
                  .where((g) => t >= g.start && t < g.start + g.duration)
                  .length,
              1,
            );
          }
          expect(editor.state.project.encode(), before);
          editor.undo();
          expect(editor.state.scene.graphics.length, 3);
          editor.redo();
          expect(editor.state.project.encode(), before);
          editor.add(
            underline().copyWith(
              delay: 10,
              sourceJson: freezeSource({'FlutterIndependentTiming': true}),
            ),
          );
          final delayed = await ScenePlan.build(
            editor.state.scene,
            reopened.settings,
            store,
          );
          expect(
            delayed.graphics.last.start,
            18,
            reason: 'Delay means after previous drawing, just like SVG',
          );
        } finally {
          await editor.close();
        }
      }
    },
  );

  test('Saved image scenes preview sequentially and export without mutating source data', () async {
    final image = (await ImageImport(store).create(
      'Docs',
      await docsPng(),
      const ui.Size(960, 540),
    )).copyWith(locked: true, duration: 30);
    final strokes = [
      for (var i = 0; i < 3; i++)
        underline().copyWith(
          delay: 0,
          y: 55.0 + i * 15,
          sourceJson: freezeSource({'FlutterIndependentTiming': true}),
        ),
    ];
    final project = DoodleProject.decode(
      DoodleProject(
        scenes: [
          Scene(graphics: [image, ...strokes]),
        ],
      ).encode(),
    );
    final before = project.encode();
    final plan = await ProjectPlan.build(project, store);
    expect(plan.segments.single.plan.graphics.map((g) => g.start), [
      0,
      30,
      31,
      32,
    ]);
    final renderer = DoodleRenderer(store);
    for (final t in [30.5, 31.5, 32.5]) {
      final preview = await renderer.frame(plan, t, hideHand: true);
      final exported = await renderer.frame(
        plan,
        t,
        hideHand: true,
        exportSample: ExportSample(
          t,
          sceneIndex: 0,
          sceneTime: t,
          hideHand: true,
        ),
      );
      expect(
        (await preview.toByteData())!.buffer.asUint8List(),
        (await exported.toByteData())!.buffer.asUint8List(),
      );
      preview.dispose();
      exported.dispose();
    }
    expect(project.encode(), before);
    expect(plan.segments.single.plan.graphics.first.duration, 30);
  });

  test(
    'Locked drawings still sequence while hidden drawings do not consume time',
    () async {
      final fixed = underline().copyWith(
        delay: 0,
        locked: true,
        sourceJson: freezeSource({'FlutterIndependentTiming': true}),
      );
      final hidden = underline().copyWith(
        visible: false,
        sourceJson: freezeSource({'FlutterIndependentTiming': true}),
      );
      final editable = underline().copyWith(
        delay: 0,
        sourceJson: freezeSource({'FlutterIndependentTiming': true}),
      );
      final scene = Scene(graphics: [fixed, hidden, editable]);
      final before = scene.toJson();
      final plan = await ScenePlan.build(scene, const ProjectSettings(), store);
      expect(plan.graphics.map((g) => g.start), [0, 1]);
      expect(scene.toJson(), before);
    },
  );

  test(
    'Images and SVG share timing for delays, zero duration, locking and hiding',
    () async {
      final image = await ImageImport(store)
          .create('Docs', await docsPng(), const ui.Size(960, 540));
      final svg = underline();
      for (final entrance in Entrance.values) {
        final settings = ProjectSettings(entrance: entrance);
        Scene scene(Graphic element) => Scene(
          graphics: [
            svg.copyWith(delay: 2, duration: 3),
            element.copyWith(delay: 5, duration: 2, locked: true),
            element.copyWith(delay: 100, duration: 100, visible: false),
            element.copyWith(delay: 1, duration: 0),
            svg.copyWith(delay: 2, duration: 1),
          ],
          holdDuration: 2,
        );
        final imageScene = scene(image), svgScene = scene(svg);
        final actual = await ScenePlan.build(imageScene, settings, store);
        final reference = await ScenePlan.build(svgScene, settings, store);
        expect(
          actual.graphics.map((g) => (g.start, g.duration)),
          reference.graphics.map((g) => (g.start, g.duration)),
        );
        expect(actual.duration, reference.duration);
        final imageLayout = TimelineLayout(
          DoodleProject(settings: settings, scenes: [imageScene]),
          1,
        );
        final svgLayout = TimelineLayout(
          DoodleProject(settings: settings, scenes: [svgScene]),
          1,
        );
        expect(
          imageLayout.cards.single.duration,
          svgLayout.cards.single.duration,
        );
      }
    },
  );

  test('All image entrances persist through delayed annotations and final frame after reopen', () async {
    final imported = await ImageImport(store)
        .create('Docs', await docsPng(), const ui.Size(960, 540));
    for (final entrance in [null, ...Entrance.values]) {
      final image = imported.copyWith(
        x: 0,
        y: 0,
        delay: 1,
        duration: 2,
        sourceJson: freezeSource({
          ...imported.sourceJson,
          imageElementKey: ImageElement(
            entrance: entrance,
            fadeOut: true,
            fadeDuration: .1,
          ).toJson(),
        }),
      );
      final project = DoodleProject.decode(
        DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            transition: Transition.none,
            boardBackground: BoardBackground.transparent,
          ),
          scenes: [
            Scene(
              graphics: [image, underline().copyWith(delay: 5, duration: 3)],
              holdDuration: 2,
            ),
          ],
        ).encode(),
      );
      final saved = project.encode();
      expect(
        ImageElement.of(project.scenes.single.graphics.first)!.entranceStyle,
        entrance,
      );
      final plan = await ProjectPlan.build(project, store);
      expect(plan.segments.single.plan.graphics.map((g) => g.start), [1, 8]);
      expect(plan.duration, 13);
      final renderer = DoodleRenderer(store);
      for (final t in [0.0, 1.0, 2.0, 3.0, 7.0, 9.5, 11.0, 13.0]) {
        final preview = await previewFrame(renderer, plan, t);
        final exported = await renderer.frame(
          plan,
          t,
          scale: 1,
          hideHand: true,
          exportSample: ExportSample(
            t,
            sceneIndex: 0,
            sceneTime: t,
            hideHand: true,
          ),
        );
        final pixels = (await preview.toByteData())!.buffer.asUint8List();
        expect(pixels, (await exported.toByteData())!.buffer.asUint8List());
        int alpha(int x, int y) => pixels[(y * preview.width + x) * 4 + 3];
        if (t < 1) expect(alpha(15, 15), 0);
        if (t >= 3) {
          expect(
            alpha(15, 15),
            255,
            reason: 'Completed image persists for $entrance at $t',
          );
        }
        if (t == 2) {
          if (entrance == Entrance.fadeIn) {
            expect(alpha(15, 15), closeTo(128, 1));
          }
          if (entrance == Entrance.handDrawn) {
            expect(alpha(15, 15), 255);
            expect(alpha(180, 15), 0);
          }
          if (entrance == Entrance.popIn) {
            expect(
              alpha(195, 50),
              255,
              reason: 'Shared Pop In curve overshoots before settling',
            );
            expect(alpha(100, 50), 255);
          }
        }
        if (Platform.environment['IMAGE_ELEMENT_EVIDENCE'] == '1') {
          await Directory('artifacts/image-elements').create(recursive: true);
          await File(
            'artifacts/image-elements/${entrance?.name ?? 'instant'}-$t.png',
          ).writeAsBytes(
            (await preview.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
        }
        preview.dispose();
        exported.dispose();
      }
      expect(project.encode(), saved);
      expect(
        rasterBytes(rasterArtwork(project.scenes.single.graphics.first)!),
        rasterBytes(rasterArtwork(imported)!),
      );
    }
  });

  test('Invalid image input is rejected before adding a graphic', () async {
    for (final bytes in [
      Uint8List(0),
      Uint8List.fromList([255, 216, 255, 192, 0, 2]),
      Uint8List.fromList([1, 2, 3, 4]),
    ]) {
      await expectLater(
        ImageImport(store).create('bad.jpg', bytes, const ui.Size(960, 540)),
        throwsFormatException,
      );
    }
  });

  test('PNG remains embedded, alpha intact, crop reversible and metadata immutable', () async {
    final bytes = await docsPng();
    final image = await ImageImport(store)
        .create('Docs.png', bytes, const ui.Size(960, 540));
    expect(image.svg, isNull);
    expect(image.width / image.height, 2);
    expect(rasterBytes(rasterArtwork(image)!), bytes);
    expect(
      () => (image.sourceJson[rasterArtworkKey] as Map)['bytes'] = '',
      throwsUnsupportedError,
    );
    final cropped = image.copyWith(
      sourceJson: freezeSource({
        ...image.sourceJson,
        rasterArtworkKey: {
          ...rasterArtwork(image)!,
          'crop': [.1, .1, .5, .5],
        },
        imageElementKey: const ImageElement(
          padding: 5,
          radius: 3,
          borderWidth: 2,
          backgroundColor: 0xff00ff00,
        ).toJson(),
      }),
    );
    final project = DoodleProject(
      scenes: [
        Scene(graphics: [cropped, underline()]),
      ],
    );
    final restored = DoodleProject.decode(jsonEncode(project.toJson()));
    final saved = restored.scenes.single.graphics.first;
    expect(saved.id, image.id);
    expect(rasterBytes(rasterArtwork(saved)!), bytes);
    expect((await store.load(saved)).size, const ui.Size(110, 60));
    final reset = saved.copyWith(
      sourceJson: freezeSource({
        ...saved.sourceJson,
        rasterArtworkKey: {
          ...rasterArtwork(saved)!,
          'crop': [0, 0, 1, 1],
        },
        imageElementKey: const ImageElement().toJson(),
      }),
    );
    final art = await store.load(reset);
    final rendered = await art.picture.toImage(200, 100);
    final pixels = (await rendered.toByteData())!.buffer.asUint8List();
    expect(pixels[3], 0, reason: 'Transparent exterior must survive');
    expect(
      pixels[(15 * 200 + 15) * 4 + 3],
      255,
      reason: 'Intentional white fills must survive',
    );
    rendered.dispose();
    expect((await graphicFile(reset, store)).bytes, bytes);
  });

  test(
    'JPEG decoding preserves original bytes and type after save/reopen',
    () async {
      final bytes = await File('test/fixtures/images/blue.jpg').readAsBytes();
      final image = await ImageImport(store)
          .create('Docs.jpeg', bytes, const ui.Size(960, 540));
      expect((await store.load(image)).size, const ui.Size(32, 16));
      final restored = DoodleProject.decode(
        jsonEncode(
          DoodleProject(
            scenes: [
              Scene(graphics: [image]),
            ],
          ).toJson(),
        ),
      );
      final file = await graphicFile(
        restored.scenes.single.graphics.single,
        store,
      );
      expect(file.mimeType, 'image/jpeg');
      expect(file.name, 'Docs.jpg');
      expect(file.bytes, bytes);
    },
  );

  test('Image visibility and pen delays preserve SVG sequencing', () async {
    final image = (await ImageImport(store).create(
      'Docs',
      await docsPng(),
      const ui.Size(960, 540),
    )).copyWith(delay: 2, duration: 5);
    final legacy = Graphic(
      svg: '<svg width="10" height="10"><path d="M0 0L10 10" stroke="black"/></svg>',
      duration: 2,
    );
    final annotation = underline().copyWith(
      sourceJson: freezeSource({'FlutterIndependentTiming': true}),
    );
    final scene = Scene(
      graphics: [
        image,
        legacy,
        annotation,
        legacy.copyWith(id: 'next', delay: .5, duration: 1),
      ],
    );
    final plan = await ScenePlan.build(scene, const ProjectSettings(), store);
    expect(plan.graphics.map((g) => g.start), [2, 7, 10, 11.5]);
    expect(plan.duration, 12.5);
    final short = await ScenePlan.build(
      Scene(graphics: [image.copyWith(duration: .02)]),
      const ProjectSettings(entrance: Entrance.fadeIn),
      store,
    );
    expect(short.graphics.single.duration, .1);
  });

  test(
    'Lock, pen timing, grouped scaling, undo/redo and saved IDs coexist',
    () async {
      final image = (await ImageImport(store).create(
        'Docs',
        await docsPng(),
        const ui.Size(960, 540),
      )).copyWith(x: 0, y: 0);
      final editor = EditorCubit(
        store,
        project: DoodleProject(
          scenes: [
            Scene(graphics: [image]),
          ],
        ),
      );
      try {
        editor.updateGraphic(image.copyWith(locked: true));
        editor.select(image.id);
        editor.moveSelection(const ui.Offset(40, 40));
        expect(editor.state.scene.graphics.first.x, 0);
        editor.add(underline());
        final annotation = editor.state.scene.graphics.last;
        expect(annotation.svg, isNotNull);
        expect(annotation.delay, 1);
        editor.updateGraphic(
          editor.state.scene.graphics.first.copyWith(locked: false),
        );
        editor.selectAll();
        editor.group();
        final before = editor.state.scene.graphics;
        editor.beginGesture();
        editor.resizeSelection(const ui.Offset(200, 0));
        editor.endGesture();
        final after = editor.state.scene.graphics;
        expect(after.first.width, 400);
        expect(after.first.height, 200);
        expect(after.last.x, before.last.x * 2);
        expect(after.last.width, before.last.width * 2);
        expect(after.last.delay, 1);
        expect(after.last.duration, 1);
        editor.undo();
        expect(editor.state.scene.graphics.first.width, 200);
        editor.redo();
        expect(editor.state.scene.graphics.first.width, 400);
        final restored = DoodleProject.decode(
          jsonEncode(editor.state.project.toJson()),
        );
        expect(
          restored.scenes.single.graphics.map((g) => g.id),
          after.map((g) => g.id),
        );
        expect(
          restored.scenes.single.graphics.map((g) => g.groupId).toSet().length,
          1,
        );
        final plan = await ScenePlan.build(
          restored.scenes.single,
          restored.settings,
          store,
        );
        expect(plan.graphics.last.start, 6);
      } finally {
        await editor.close();
      }
    },
  );

  test('Fade and sequential pen reveal stay visible through scene hold in preview/export', () async {
    final image =
        (await ImageImport(
          store,
        ).create('Docs', await docsPng(), const ui.Size(960, 540))).copyWith(
          x: 0,
          y: 0,
          duration: 3,
          sourceJson: freezeSource({
            rasterArtworkKey: {'bytes': base64Encode(await docsPng())},
            imageElementKey: const ImageElement(
              fadeIn: true,
              fadeOut: true,
              fadeDuration: 1,
            ).toJson(),
          }),
        );
    final annotation = underline().copyWith(
      sourceJson: freezeSource({'FlutterIndependentTiming': true}),
    );
    final plan = await ProjectPlan.build(
      DoodleProject(
        settings: const ProjectSettings(
          hand: 4,
          transition: Transition.none,
          boardBackground: BoardBackground.transparent,
        ),
        scenes: [
          Scene(graphics: [image, annotation], holdDuration: 1),
        ],
      ),
      store,
    );
    final renderer = DoodleRenderer(store);
    for (final t in [0.0, 1.5, 3.0, 3.5, 4.5, 5.0, 6.0]) {
      final preview = await previewFrame(renderer, plan, t);
      final exported = await renderer.frame(
        plan,
        t,
        scale: 1,
        hideHand: true,
        exportSample: ExportSample(
          t,
          sceneIndex: 0,
          sceneTime: t,
          hideHand: true,
        ),
      );
      final a = (await preview.toByteData())!.buffer.asUint8List();
      expect(a, (await exported.toByteData())!.buffer.asUint8List());
      final alpha = a[(15 * preview.width + 15) * 4 + 3];
      expect(alpha, t == 0 ? 0 : (t == 1.5 ? closeTo(128, 1) : 255));
      if (t >= 5) {
        final i = (55 * preview.width + 60) * 4;
        expect(a[i], 255);
        expect(a[i + 1], 0);
        expect(a[i + 3], 255);
      }
      if (t == 4.5) {
        expect(a[(55 * preview.width + 30) * 4 + 1], 0);
        expect(a[(55 * preview.width + 110) * 4 + 1], 255);
      }
      if (Platform.environment['IMAGE_ELEMENT_EVIDENCE'] == '1') {
        await Directory('artifacts/image-elements').create(recursive: true);
        await File('artifacts/image-elements/frame-$t.png').writeAsBytes(
          (await preview.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
      }
      preview.dispose();
      exported.dispose();
    }
  });
}
