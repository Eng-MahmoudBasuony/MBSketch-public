import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';

import 'helpers/initialize_shaping.dart';
import 'support/light_text_review_io.dart'
    if (dart.library.js_interop) 'support/light_text_review_web.dart';

const _nearWhite = 0xfff4f8f7;

Future<Uint8List> _pixels(
  ArtworkStore store,
  ProjectPlan plan,
  double time, {
  bool preview = true,
  String? capture,
}) async {
  final recorder = ui.PictureRecorder();
  DoodleRenderer(store).paintProject(
    ui.Canvas(recorder),
    const ui.Size(480, 270),
    plan,
    time,
    hideHand: true,
    usePreviewCache: preview,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(480, 270);
  try {
    if (capture != null) {
      await saveLightTextCapture(
        capture,
        (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
    }
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

int _ink(Uint8List rgba, int colour) {
  var count = 0;
  for (var i = 0; i < rgba.length; i += 4) {
    if (rgba[i + 3] > 220 &&
        (rgba[i] - ((colour >> 16) & 255)).abs() < 18 &&
        (rgba[i + 1] - ((colour >> 8) & 255)).abs() < 18 &&
        (rgba[i + 2] - (colour & 255)).abs() < 18) {
      count++;
    }
  }
  return count;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeShaping);
  for (final language in ['arabic', 'latin']) {
    test(
      'technical $language light output keeps visible progressive ink',
      () async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final fixture = await lightTextFixture(
          language == 'arabic' ? 'code_ar' : 'code',
        );
        final scene = await TechnicalBoardComposer(store).compose(
          TechnicalBoard.fromJson(fixture),
          const ui.Size(960, 540),
          active: () => true,
        );
        final output = scene.graphics.singleWhere(
          (g) => g.text == fixture['output'],
        );
        final graphic = output.copyWith(
          x: 100,
          y: 100,
          width: 700,
          height: 180,
          duration: 2,
        );
        final plain = await store.load(graphic.copyWith(formatRuns: []));
        final coloured = await store.load(graphic);
        expect(coloured.size, plain.size);
        expect(coloured.strokeLengths, plain.strokeLengths);
        expect(
          coloured.paths.map((p) => p.getBounds()),
          plain.paths.map((p) => p.getBounds()),
        );
        expect(coloured.metrics.length, plain.metrics.length);
        for (var i = 0; i < coloured.metrics.length; i++) {
          for (final fraction in [0.0, .25, .5, .75, 1.0]) {
            expect(
              coloured.metrics[i]
                  .getTangentForOffset(coloured.metrics[i].length * fraction)
                  ?.position,
              plain.metrics[i]
                  .getTangentForOffset(plain.metrics[i].length * fraction)
                  ?.position,
            );
          }
        }
        final project = DoodleProject(
          settings: const ProjectSettings(showBrand: false),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg width="960" height="540"><rect width="960" height="540" fill="#253238"/></svg>',
                  width: 960,
                  height: 540,
                  duration: 0,
                ),
                graphic,
              ],
            ),
          ],
        );
        final original = project.encode();
        final plan = await ProjectPlan.build(project, store);
        final finalPixels = await _pixels(
          store,
          plan,
          plan.duration,
          capture: '$language-final',
        );
        expect(
          finalPixels,
          await _pixels(store, plan, plan.duration, preview: false),
        );
        final counts = <int>[];
        for (final time in [.4, 1.0, 1.6]) {
          final frame = await _pixels(
            store,
            plan,
            time,
            capture: '$language-$time',
          );
          expect(frame, await _pixels(store, plan, time, preview: false));
          counts.add(_ink(frame, _nearWhite));
        }
        expect(
          counts.first,
          greaterThan(10),
          reason: 'The pen must be visible before the final fill.',
        );
        expect(counts[1], greaterThan(counts[0]));
        expect(counts[2], greaterThan(counts[1]));
        expect(counts.last, lessThan(_ink(finalPixels, _nearWhite)));
        expect(project.encode(), original);
        expect(DoodleProject.decode(original).encode(), original);
      },
    );
  }
  for (final setting in [
    (BoardBackground.solid, 0xffffffff, 0xffffffff, 0xff000000, 0xff000000),
    (
      BoardBackground.transparent,
      0xffffffff,
      0xffffffff,
      0xff000000,
      0xff000000,
    ),
    (BoardBackground.solid, 0xffffffff, 0xff087e83, 0xff1565c0, 0xff1565c0),
    (BoardBackground.solid, 0xff253238, _nearWhite, 0xffffe15c, 0xffffe15c),
  ]) {
    test('ordinary text retains selected pen ${setting.toString()}', () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final graphic = Graphic(
        text: 'سلام Code',
        color: setting.$3,
        x: 100,
        y: 100,
        width: 700,
        height: 180,
        fontSize: 45,
        duration: 2,
      );
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: ProjectSettings(
            showBrand: false,
            boardBackground: setting.$1,
            backgroundColor: setting.$2,
            strokeColor: setting.$4,
          ),
          scenes: [
            Scene(graphics: [graphic]),
          ],
        ),
        store,
      );
      final early = await _pixels(store, plan, 1.0);
      expect(early, await _pixels(store, plan, 1.0, preview: false));
      expect(_ink(early, setting.$5), greaterThan(10));
      expect((await store.load(graphic)).strokeColors, isEmpty);
    });
  }
}
