import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/reference_studio/application/reviews/illustration_review.dart';
import 'package:mbsketch/features/reference_studio/domain/illustration_visual_direction.dart';
import 'package:mbsketch/features/reference_studio/domain/visual_content_contract.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class ComposedReviewAi extends FakeStudioAi implements VisualStudioAi {
  final started = Completer<void>();
  final reviewReply = Completer<Map<String, dynamic>>();
  Uint8List? pixels;
  Map<String, dynamic>? supplied;
  String? reviewInstructions;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    pixels = image;
    reviewInstructions = instructions;
    supplied = jsonDecode(prompt) as Map<String, dynamic>;
    started.complete();
    return reviewReply.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final approval = {
    'approved': true,
    'reviewedGraphicIds': ['a', 'b'],
    'issues': <String>[],
    'content': {
      'claims': <Map<String, dynamic>>[],
      'noClaimGraphicIds': ['a', 'b'],
    },
  };
  test('final composition review requires complete unique identity coverage and no issues', () {
    validateDirectorIllustrationReview(approval, {'a', 'b'});
    for (final invalid in [
      {...approval, 'approved': false},
      {
        ...approval,
        'reviewedGraphicIds': ['a'],
      },
      {
        ...approval,
        'reviewedGraphicIds': ['a', 'a'],
      },
      {
        ...approval,
        'reviewedGraphicIds': ['a', 'unknown'],
      },
      {...approval, 'issues': null},
      {
        ...approval,
        'issues': ['Unreadable label'],
      },
    ]) {
      expect(
        () => validateDirectorIllustrationReview(invalid, {'a', 'b'}),
        throwsFormatException,
      );
    }
    expect(
      () => validateDirectorIllustrationReview(approval, {}),
      throwsFormatException,
    );
  });
  for (final width in [320.0, 1024.0]) {
    test(
      'actual shared-renderer review respects explicit whole-board width $width',
      () async {
        final art = ArtworkStore(), ai = ComposedReviewAi();
        addTearDown(art.dispose);
        addTearDown(ai.close);
        final scene = Scene(
          graphics: [
            for (final id in ['a', 'b'])
              Graphic(
                id: id,
                width: 200,
                height: 180,
                svg: '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="180"><rect width="200" height="180" fill="black"/></svg>',
              ),
          ],
        );
        final source = DoodleProject(
          settings: const ProjectSettings(showBrand: false),
          scenes: [scene],
        );
        final before = source.encode();
        final pending = DirectorIllustrationReview(ai, art).verify(
          source: source,
          scene: scene,
          narration: 'Two complete units',
          model: 'test',
          active: () => true,
          reviewWidth: width,
        );
        await ai.started.future.timeout(const Duration(seconds: 10));
        expect(ByteData.sublistView(ai.pixels!).getUint32(16), width.toInt());
        expect(ai.reviewInstructions, contains('${width.toInt()}px'));
        ai.reviewReply.complete(approval);
        await pending;
        expect(source.encode(), before);
      },
    );
  }
  for (final stale in [false, true]) {
    test(
      'actual 480px shared-renderer pixels reach review and stale=$stale cannot bypass document identity',
      () async {
        final art = ArtworkStore(), ai = ComposedReviewAi();
        addTearDown(art.dispose);
        addTearDown(ai.close);
        final scene = Scene(
          graphics: [
            for (final id in ['a', 'b'])
              Graphic(
                id: id,
                name: id,
                x: id == 'a' ? 40 : 400,
                y: 100,
                width: 200,
                height: 180,
                svg: '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="180"><rect x="5" y="5" width="190" height="170" fill="#50c7be" stroke="black" stroke-width="4"/></svg>',
              ),
          ],
        );
        final source = DoodleProject(
          settings: const ProjectSettings(showBrand: false),
          scenes: [scene],
        );
        final before = source.encode();
        var active = true;
        final result = DirectorIllustrationReview(ai, art).verify(
          source: source,
          scene: scene,
          narration: 'Two complete units',
          sourceNarration: 'Two complete units with actual spoken evidence',
          providedSourceMaterial: 'Human supplied source',
          model: 'test',
          active: () => active,
          lessonBoards: const [
            {
              'key': 'code',
              'nativeContent': {'source': 'path: ../company_ui'},
            },
          ],
          visits: const [
            {'board': 'map'},
            {'board': 'code'},
            {'board': 'map'},
          ],
        );
        await ai.started.future.timeout(const Duration(seconds: 10));
        expect(ByteData.sublistView(ai.pixels!).getUint32(16), 480);
        expect(ai.reviewInstructions, contains(directorVisualDirection));
        expect(
          ai.reviewInstructions,
          contains(directorGroundedVisualContentDirection),
        );
        expect(
          ai.supplied!['authoritativeSource'],
          'Two complete units with actual spoken evidence\nHuman supplied source',
        );
        expect(
          ai.supplied!['authoritativeSource'],
          isNot(contains('path: ../company_ui')),
        );
        expect((ai.supplied!['elements'] as List).map((e) => e['id']), [
          'a',
          'b',
        ]);
        expect(ai.supplied!.containsKey('image'), false);
        expect(
          (ai.supplied!['lessonBoards'] as List)
              .single['nativeContent']['source'],
          'path: ../company_ui',
        );
        expect((ai.supplied!['visits'] as List).map((v) => v['board']), [
          'map',
          'code',
          'map',
        ]);
        if (stale) active = false;
        ai.reviewReply.complete(approval);
        if (stale) {
          await expectLater(result, throwsFormatException);
        } else {
          await result;
        }
        expect(source.encode(), before);
      },
    );
  }
}
