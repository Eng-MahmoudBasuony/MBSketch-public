import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/element_exit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_example_qualification.dart';
import 'package:mbsketch/features/video_director/domain/director_example_qualification.dart';
import 'package:mbsketch/features/reference_studio/domain/visual_content_contract.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String, dynamic> ledger() => {
    'claims': [
      {
        'graphicId': 'node',
        'text': 'Illustrative lib folder',
        'basis': 'unsupported',
        'kind': 'illustrative_file_structure',
        'evidence': 'Plausible schematic detail without a visible qualifier.',
      },
      {
        'graphicId': 'label',
        'text': 'Local code',
        'basis': 'source',
        'kind': 'factual',
        'evidence': 'local code',
      },
    ],
    'noClaimGraphicIds': <String>[],
  };
  const ids = {'node', 'label'};
  test('only a complete coherent structural-example rejection is eligible', () {
    expect(directorIllustrativeStructureTargets(ledger(), ids, 'local code'), {
      'node',
    });
    expect(hasGroundedDirectorVisualClaims(ledger(), ids, 'local code'), false);
    final malformed = <Map<String, dynamic>>[
      {
        ...ledger(),
        'noClaimGraphicIds': ['node'],
      },
      {
        ...ledger(),
        'claims': [(ledger()['claims'] as List).first],
      },
      {
        ...ledger(),
        'claims': [...ledger()['claims'], (ledger()['claims'] as List).first],
      },
      {
        ...ledger(),
        'noClaimGraphicIds': ['unknown'],
      },
    ];
    for (final change in [
      {'kind': 'factual'},
      {'kind': 'conditional'},
      {'kind': 'unknown'},
      {'graphicId': 'unknown'},
      {'basis': 'unknown'},
      {'text': ''},
    ]) {
      final value = ledger();
      value['claims'][0].addAll(change);
      malformed.add(value);
    }
    final missingKind = ledger();
    missingKind['claims'][0].remove('kind');
    malformed.add(missingKind);
    final falseQuote = ledger();
    falseQuote['claims'][1]['evidence'] = 'invented quotation';
    malformed.add(falseQuote);
    for (final value in malformed) {
      expect(
        directorIllustrativeStructureTargets(value, ids, 'local code'),
        isEmpty,
        reason: '$value',
      );
    }
    final mixed = ledger();
    mixed['claims'][1].addAll({
      'basis': 'unsupported',
      'kind': 'factual',
      'text': 'Published package with a claimed capability',
    });
    expect(
      directorIllustrativeStructureTargets(mixed, ids, 'local code'),
      isEmpty,
    );
  });

  const settings = ProjectSettings(showBrand: false);
  Scene source() => Scene(
    holdDuration: 1,
    graphics: [
      Graphic(
        id: 'node',
        x: 350,
        y: 190,
        width: 170,
        height: 130,
        duration: 2,
        svg: '<svg xmlns="http://www.w3.org/2000/svg" width="170" height="130"><rect x="3" y="3" width="164" height="124" fill="white" stroke="#087f83" stroke-width="6"/></svg>',
      ),
      Graphic(
        id: 'label',
        text: 'lib/',
        x: 395,
        y: 230,
        width: 60,
        height: 40,
        fontSize: 28,
        duration: 1,
      ),
    ],
  );
  for (final narration in ['Local file structure', 'هيكل الملفات المحلي']) {
    test(
      'measured editable qualification is opening context and persists: $narration',
      () async {
        final art = ArtworkStore();
        addTearDown(art.dispose);
        final original = source();
        // Preserve exact original identities and contents, not a new source fixture.
        final snapshot = original.toJson();
        final scene = await DirectorExampleQualification(art).compose(
          scene: original,
          settings: settings,
          targets: {'node'},
          narration: narration,
          active: () => true,
        );
        expect(original.toJson(), snapshot);
        expect(
          scene.graphics.skip(1).map((g) => g.toJson()).toList(),
          original.graphics.map((g) => g.toJson()).toList(),
        );
        final caption = scene.graphics.first;
        expect(isDirectorExampleQualification(caption), true);
        expect(
          caption.text,
          narration.startsWith('Local')
              ? directorFileStructureExampleEnglish
              : directorFileStructureExampleArabic,
        );
        expect(
          caption.fontSize * 480 / settings.size.width,
          directorExampleQualificationTextPixels,
        );
        expect(
          original.graphics.any((g) => g.rect.overlaps(caption.rect)),
          false,
        );
        await verifyDirectorExampleQualificationTiming(
          scene: scene,
          settings: settings,
          art: art,
          active: () => true,
        );
        final project = DoodleProject(settings: settings, scenes: [scene]);
        final reopened = DoodleProject.decode(project.encode());
        expect(reopened.encode(), project.encode());
        await verifyDirectorExampleQualificationTiming(
          scene: reopened.scenes.single,
          settings: settings,
          art: art,
          active: () => true,
        );
        final plan = await ProjectPlan.build(project, art);
        final frame = await DoodleRenderer(art)
            .frame(plan, 0, scale: 480 / settings.size.width);
        final pixels = (await frame.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        frame.dispose();
        var ink = 0;
        final rect = caption.rect;
        final scale = 480 / settings.size.width;
        for (
          var y = (rect.top * scale).ceil();
          y < (rect.bottom * scale).floor();
          y++
        ) {
          for (
            var x = (rect.left * scale).ceil();
            x < (rect.right * scale).floor();
            x++
          ) {
            final p = (y * 480 + x) * 4;
            if (pixels[p] + pixels[p + 1] + pixels[p + 2] < 450) ink++;
          }
        }
        expect(
          ink,
          greaterThan(10),
          reason: 'Qualifier must be visible at time zero.',
        );
        final delayed = scene.copyWith(
          graphics: [...original.graphics, caption],
        );
        validateDirectorExampleQualifications(
          delayed,
        ); // Zero fields alone pass.
        await expectLater(
          verifyDirectorExampleQualificationTiming(
            scene: delayed,
            settings: settings,
            art: art,
            active: () => true,
          ),
          throwsFormatException,
        );
        final returned = scene.copyWith(
          graphics: [
            for (final g in scene.graphics) g.copyWith(duration: 0, delay: 0),
          ],
        );
        await verifyDirectorExampleQualificationTiming(
          scene: returned,
          settings: settings,
          art: art,
          active: () => true,
        );
        final exiting = scene.copyWith(
          graphics: [
            caption.copyWith(
              sourceJson: {
                ...caption.sourceJson,
                elementExitKey: const ElementExitSettings().toJson(),
              },
            ),
            ...original.graphics,
          ],
        );
        await expectLater(
          verifyDirectorExampleQualificationTiming(
            scene: exiting,
            settings: settings,
            art: art,
            active: () => true,
          ),
          throwsFormatException,
        );
        final mapped = remapDirectorExampleQualification(caption, {
          'node': 'new-node',
        }, caption.sourceJson);
        expect(mapped[directorExampleQualificationKey]['targets'], [
          'new-node',
        ]);
      },
    );
  }
  test('stale, unknown, protected or fully occupied targets cannot create a caption', () async {
    final art = ArtworkStore();
    addTearDown(art.dispose);
    for (final entry in [
      (scene: source(), targets: {'unknown'}, active: true),
      (scene: source(), targets: {'node'}, active: false),
      (
        scene: Scene(
          graphics: [source().graphics.first.copyWith(locked: true)],
        ),
        targets: {'node'},
        active: true,
      ),
      (
        scene: Scene(
          graphics: [
            source().graphics.first.copyWith(
              x: 0,
              y: 0,
              width: settings.size.width,
              height: settings.size.height,
            ),
          ],
        ),
        targets: {'node'},
        active: true,
      ),
    ]) {
      final before = entry.scene.toJson();
      await expectLater(
        DirectorExampleQualification(art).compose(
          scene: entry.scene,
          settings: settings,
          targets: entry.targets,
          narration: 'Local structure',
          active: () => entry.active,
        ),
        throwsFormatException,
      );
      expect(entry.scene.toJson(), before);
    }
  });
}
