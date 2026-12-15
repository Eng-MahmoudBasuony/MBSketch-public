import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board_geometry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<Map<String, dynamic>> fixture() async => jsonDecode(
    await File('test/fixtures/technical_boards/error_conditional_ar.json')
        .readAsString(),
  ) as Map<String, dynamic>;
  String normalized(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ');
  for (final english in [false, true]) {
    test(
      'conditional Arabic explanation stays complete and title ink has a real safe margin; English title=$english',
      () async {
        final value = await fixture();
        if (english) {
          value['title'] =
              'Keep the local package available for the team and CI';
        }
        final art = ArtworkStore();
        addTearDown(art.dispose);
        final scene = await TechnicalBoardComposer(art).compose(
          TechnicalBoard.fromJson(value),
          const Size(960, 540),
          active: () => true,
        );
        final explanation = scene.graphics.singleWhere(
          (g) =>
              g.text != null &&
              normalized(g.text!) == normalized(value['explanation']),
        );
        expect(
          normalized(explanation.text!),
          contains('بدون Pub، تابع الاعتماديات يدويًا.'),
        );
        final measured = await art.load(explanation);
        expect(
          explanation.fontSize * explanation.width / measured.size.width,
          greaterThanOrEqualTo(technicalMinimumLabelSourceSize),
        );
        expect(
          explanation.rect.bottom,
          lessThan(TechnicalDiagnosticLayout.before.top),
        );
        expect(
          scene.graphics.where((g) => g.text == value['before']),
          hasLength(2),
          reason: 'An environment change need not invent a YAML source change.',
        );
        final title = scene.graphics.singleWhere(
          (g) => g.text == value['title'],
        );
        expect((await art.load(title)).warnings, isEmpty);
        final project = DoodleProject(
          settings: const ProjectSettings(showBrand: false),
          scenes: [scene],
        );
        expect(
          DoodleProject.decode(project.encode()).encode(),
          project.encode(),
        );
        final plan = await ProjectPlan.build(project, art);
        final image = await DoodleRenderer(art)
            .frame(plan, plan.duration, scale: .5, hideHand: true);
        try {
          final raw = (await image.toByteData(format: ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
          var firstInkRow = image.height, ink = 0;
          final lastTitleRow = (TechnicalPageLayout.title.bottom / 2).floor();
          for (var y = 0; y < lastTitleRow; y++) {
            for (var x = 0; x < image.width; x++) {
              final p = (y * image.width + x) * 4;
              if (raw[p] < 160 && raw[p + 1] < 160 && raw[p + 2] < 160) {
                if (y < firstInkRow) firstInkRow = y;
                ink++;
              }
            }
          }
          expect(ink, greaterThan(20));
          expect(
            firstInkRow,
            greaterThanOrEqualTo(6),
            reason: 'The old 2-unit title inset left only one review pixel.',
          );
          if (const bool.fromEnvironment('TECHNICAL_LAYOUT_FIX_REVIEW')) {
            final output = Directory('artifacts/qa/native-layout-repair');
            await output.create(recursive: true);
            final png = await image.toByteData(format: ImageByteFormat.png);
            await File(
              '${output.path}/conditional-${english ? 'english-title' : 'arabic-title'}-480.png',
            ).writeAsBytes(png!.buffer.asUint8List());
          }
        } finally {
          image.dispose();
        }
      },
    );
  }
  test('an explanation that cannot fit still rejects with measured bounds and intact conditions', () async {
    final value = await fixture();
    // Stay within the domain's label-length limit while exercising a genuinely
    // wide mixed-script label that cannot fit two measured lines.
    value['explanation'] = 'بدون Pub: ${List.filled(22, 'WWW').join(' ')}';
    final art = ArtworkStore();
    addTearDown(art.dispose);
    try {
      await TechnicalBoardComposer(art).compose(
        TechnicalBoard.fromJson(value),
        const Size(960, 540),
        active: () => true,
      );
      fail('Oversized conditional text cannot be silently truncated.');
    } on TechnicalLayoutFailure catch (error) {
      expect(normalized(error.content), normalized(value['explanation']));
      expect(error.available, TechnicalDiagnosticLayout.explanation.size);
      expect(error.requiredSize.height, greaterThan(error.available.height));
    }
  });
}
