import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final canvas in [const Size(960, 540), const Size(1920, 1080)]) {
    test(
      'conditional callout ink and leaders stay separate after native conversion to $canvas',
      () async {
        final input = jsonDecode(
          await File(
            'test/fixtures/technical_boards/file_conditional_callouts_ar.json',
          ).readAsString(),
        ) as Map<String, dynamic>;
        final art = ArtworkStore();
        addTearDown(art.dispose);
        final original = await TechnicalBoardComposer(
          art,
        ).compose(TechnicalBoard.fromJson(input), canvas, active: () => true);
        final scene = ReferenceBoard(
          title: input['title'],
          prompt: '',
          approved: true,
          // Native conversion uses editable graphics; this token is never decoded.
          image: 'derived preview not a source asset',
          editableScene: original,
        ).toScene(const Size(960, 540), '');
        final project = DoodleProject(
          settings: ProjectSettings(
            showBrand: false,
            videoWidth: 960,
            videoHeight: 540,
          ),
          scenes: [scene],
        );
        expect(
          DoodleProject.decode(project.encode()).encode(),
          project.encode(),
        );
        final notes = scene.graphics
            .where(
              (g) =>
                  g.text != null &&
                  [technicalGold, technicalTeal].contains(g.color),
            )
            .toList();
        expect(notes, hasLength(2));
        for (final note in notes) {
          final expected = (input['annotations'] as List)
              .cast<Map>()
              .singleWhere(
                (entry) => entry['label'] == note.text!.replaceAll('\n', ' '),
              );
          expect(note.text!.replaceAll('\n', ' '), expected['label']);
          final artwork = await art.load(note);
          expect(artwork.warnings, isEmpty);
          expect(
            note.fontSize *
                note.width /
                artwork.size.width *
                480 /
                project.settings.size.width,
            greaterThanOrEqualTo(technicalMinimumLabelSourceSize / 2),
          );
        }
        expect(
          notes.map((g) => g.text).join(' '),
          contains('إذا لم يتوفر Pub'),
        );
        final leaders = scene.graphics
            .where(
              (g) =>
                  g.svg != null &&
                  notes.any((note) => note.groupId == g.groupId) &&
                  g.name == 'سهم توضيحي',
            )
            .toList();
        expect(leaders, hasLength(2));
        final masks = <Graphic, Set<int>>{};
        for (final graphic in [...notes, ...leaders]) {
          final artwork = await art.load(graphic);
          expect(artwork.warnings, isEmpty);
          masks[graphic] = await _ink(
            art,
            project.settings,
            GraphicPlan(graphic, artwork, 0, 1),
          );
        }
        // Test actual painted alpha, including arrow wings and stroke caps, at the
        // same 480px size seen by review. The old leader touched its own glyphs
        // and shared 195 source pixels with the other leader despite separate boxes.
        for (final note in notes) {
          for (final other in [...notes, ...leaders]) {
            if (identical(note, other)) continue;
            _expectGap(masks[note]!, masks[other]!, 3);
          }
        }
        _expectGap(masks[leaders.first]!, masks[leaders.last]!, 3);
        final plan = await ProjectPlan.build(project, art);
        for (final fraction in [.35, .7, 1.0]) {
          final preview = await _frame(art, plan, fraction, canvas, true);
          final exported = await _frame(art, plan, fraction, canvas, false);
          expect(
            preview,
            exported,
            reason: 'Intermediate pen frames share export geometry.',
          );
        }
        final finalImage = await DoodleRenderer(art).frame(
          plan,
          plan.duration,
          scale: 480 / project.settings.size.width,
          hideHand: true,
        );
        try {
          final raw = (await finalImage.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final title = scene.graphics.singleWhere(
            (g) => g.text == input['title'],
          );
          var firstInkRow = 270;
          for (
            var y = 0;
            y < (title.rect.bottom * 480 / project.settings.size.width).floor();
            y++
          ) {
            for (var x = 0; x < 480; x++) {
              final p = (y * 480 + x) * 4;
              if (raw[p] < 160 &&
                  raw[p + 1] < 160 &&
                  raw[p + 2] < 160 &&
                  y < firstInkRow) {
                firstInkRow = y;
              }
            }
          }
          expect(firstInkRow, greaterThanOrEqualTo(6));
          if (const bool.fromEnvironment('TECHNICAL_LAYOUT_FIX_REVIEW')) {
            final png = await finalImage.toByteData(
              format: ImageByteFormat.png,
            );
            await File(
              'artifacts/qa/native-layout-repair/callouts-after-native-${canvas.width.toInt()}-480.png',
            ).writeAsBytes(png!.buffer.asUint8List());
          }
        } finally {
          finalImage.dispose();
        }
      },
    );
  }
}

Future<Set<int>> _ink(
  ArtworkStore art,
  ProjectSettings settings,
  GraphicPlan graphic,
) async {
  final recorder = PictureRecorder(), renderer = DoodleRenderer(art);
  final canvas = Canvas(recorder)..scale(480 / settings.size.width);
  renderer.paintInk(
    canvas,
    settings,
    [graphic],
    1,
    completedArtwork: true,
    showHand: false,
    usePreviewCache: false,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(480, 270);
  try {
    final data = (await image.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    return {
      for (var p = 0; p < 480 * 270; p++)
        if (data[p * 4 + 3] > 24) p,
    };
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void _expectGap(Set<int> first, Set<int> second, int gap) {
  expect(first, isNotEmpty);
  expect(second, isNotEmpty);
  for (final p in first) {
    final x = p % 480, y = p ~/ 480;
    for (var dy = -gap; dy <= gap; dy++) {
      for (var dx = -gap; dx <= gap; dx++) {
        if (x + dx < 0 || x + dx >= 480 || y + dy < 0 || y + dy >= 270) {
          continue;
        }
        expect(
          second.contains((y + dy) * 480 + x + dx),
          false,
          reason: 'Painted annotation ink must leave a visible gap, including its own leader.',
        );
      }
    }
  }
}

Future<Uint8List> _frame(
  ArtworkStore art,
  ProjectPlan plan,
  double fraction,
  Size size,
  bool preview,
) async {
  final recorder = PictureRecorder(), canvas = Canvas(recorder);
  DoodleRenderer(art).paintProject(
    canvas,
    const Size(480, 270),
    plan,
    plan.duration * fraction,
    hideHand: true,
    usePreviewCache: preview,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(480, 270);
  try {
    return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}
