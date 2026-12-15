import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_separation_review.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart'
    show directorArtworkReviewUnavailable;

import 'script_studio_test.dart' show FakeStudioAi;

class SeparationAi extends FakeStudioAi implements VisualStudioAi {
  Map<String, dynamic>? supplied;
  Uint8List? pixels;
  String? suppliedInstructions;
  final reviewPending = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    supplied = jsonDecode(prompt) as Map<String, dynamic>;
    pixels = image;
    suppliedInstructions = instructions;
    return reviewPending.future;
  }
}

void main() {
  test('manual source review receives original teaching purpose for internal glyph ownership', () async {
    final pixels = await File(
      'test/fixtures/independent_timing/without_pub_grouped_arrows.png',
    ).readAsBytes();
    final board = ReferenceBoard(
      title: 'Interface',
      prompt: 'Generated composition context',
      sourceScript: 'Explain the independent control as a teaching subject.',
      image: base64Encode(pixels),
      parts: [
        const ReferencePart(
          id: 'subject',
          name: 'Subject',
          crop: Rect.fromLTWH(0, 0, .5, 1),
        ),
        const ReferencePart(
          id: 'control',
          name: 'Control',
          crop: Rect.fromLTWH(.5, 0, .5, 1),
        ),
      ],
    );
    final ai = SeparationAi();
    final future = DirectorSeparationReview(ai)
        .verify(board: board, model: 'test', active: () => true);
    expect(ai.supplied!['narration'], board.sourceScript);
    expect(ai.suppliedInstructions, contains(explanatoryConnectorContract));
    ai.reviewPending.complete({
      'approved': true,
      'reviewedPartIds': ['subject', 'control'],
      'issues': <String>[],
    });
    await future;
    await ai.close();
  });
  test('contained incidental papers keep narration context, while a named damaged file still blocks approval', () async {
    final fixture = jsonDecode(
      await File('test/fixtures/reference_context/contained_folder_units.json')
          .readAsString(),
    ) as Map;
    final pixels = await File(
      'test/fixtures/reference_context/${fixture['png']}',
    ).readAsBytes();
    final board = ReferenceBoard(
      id: 'actual-source',
      title: fixture['board'],
      prompt: fixture['composition'],
      narration: fixture['narration'],
      image: base64Encode(pixels),
      parts: [
        for (final p in fixture['parts'] as List)
          ReferencePart(
            id: p['id'],
            name: p['name'],
            crop: Rect.fromLTWH(
              (p['crop'][0] as num).toDouble(),
              (p['crop'][1] as num).toDouble(),
              (p['crop'][2] as num).toDouble(),
              (p['crop'][3] as num).toDouble(),
            ),
          ),
      ],
    );
    for (final namedFileCut in [false, true]) {
      final ai = SeparationAi();
      final future = DirectorSeparationReview(ai)
          .verify(board: board, model: 'test', active: () => true);
      expect(ai.pixels, pixels);
      expect(ai.supplied!['narration'], fixture['narration']);
      expect(ai.supplied!['composition'], fixture['composition']);
      expect(ai.suppliedInstructions, contains(completeTeachingUnitContract));
      expect(ai.suppliedInstructions, contains(explanatoryConnectorContract));
      expect(
        directorIndependentArtworkDirection,
        contains(explanatoryConnectorContract),
      );
      expect(
        referenceRegionInstructions(
          ReferenceRegionPurpose.independentConnectors,
        ),
        contains(explanatoryConnectorContract),
      );

      ai.reviewPending.complete({
        'approved': !namedFileCut,
        'reviewedPartIds': board.parts.map((p) => p.id).toList(),
        'issues': namedFileCut
            ? [
                'The separately explained pubspec.yaml has a cut border or missing source.',
              ]
            : <String>[],
      });
      if (namedFileCut) {
        await expectLater(future, throwsFormatException);
      } else {
        await future;
      }
      await ai.close();
    }
  });
  test('real condition-card occlusion remains a rejection after region grouping', () async {
    final fixture = jsonDecode(
      await File(
        'test/fixtures/director_visual_claims/occluded_condition_board.json',
      ).readAsString(),
    ) as Map;
    final pixels = await File(
      'test/fixtures/director_visual_claims/${fixture['png']}',
    ).readAsBytes();
    final board = ReferenceBoard(
      title: fixture['board'],
      prompt: fixture['composition'],
      narration: fixture['narration'],
      image: base64Encode(pixels),
      parts: [
        for (final part in fixture['parts'])
          ReferencePart(
            id: part['id'],
            name: part['name'],
            crop: Rect.fromLTWH(
              (part['crop'][0] as num).toDouble(),
              (part['crop'][1] as num).toDouble(),
              (part['crop'][2] as num).toDouble(),
              (part['crop'][3] as num).toDouble(),
            ),
          ),
      ],
    );
    final ai = SeparationAi();
    final result = DirectorSeparationReview(ai)
        .verify(board: board, model: 'test', active: () => true);
    expect(ai.pixels, pixels);
    expect(ai.supplied!['narration'], fixture['narration']);
    expect(ai.suppliedInstructions, contains(completeTeachingUnitContract));
    // The actual live model found this defect. This protocol regression proves
    // its negative review remains blocking; it is not a vision accuracy claim.
    ai.reviewPending.complete({
      'approved': false,
      'reviewedPartIds': [for (final part in board.parts) part.id],
      'issues': [fixture['issue']],
    });
    await expectLater(result, throwsFormatException);
    await ai.close();
  });
  test('genuine split-panel rejection carries repair evidence only with complete identity coverage', () async {
    final fixture = jsonDecode(
      await File('test/fixtures/director_separation/split_panel_review.json')
          .readAsString(),
    ) as Map;
    final review = Map<String, dynamic>.from(fixture['review'] as Map);
    final ids = {for (final p in fixture['parts']) p['id'] as String};
    expect(
      () => validateDirectorSeparationReview(review, ids),
      throwsA(
        isA<DirectorSeparationRejected>().having(
          (e) => e.issues,
          'actual untrusted issues',
          review['issues'],
        ),
      ),
    );
    final malformed = {
      ...review,
      'reviewedPartIds': ids.take(ids.length - 1).toList(),
    };
    expect(
      () => validateDirectorSeparationReview(malformed, ids),
      throwsA(
        isA<FormatException>().having(
          (e) => e is DirectorSeparationRejected,
          'repair not permitted for missing identity',
          false,
        ),
      ),
    );
    final contradictory = {...review, 'approved': true};
    expect(
      () => validateDirectorSeparationReview(contradictory, ids),
      throwsA(
        isA<FormatException>().having(
          (e) => e is DirectorSeparationRejected,
          'repair not permitted for contradictory approval',
          false,
        ),
      ),
    );
  });

  test('actual overlapping relationship captions require source correction without weakening the complete-unit gate', () async {
    final fixture = jsonDecode(
      await File(
        'test/fixtures/director_separation/occluded_relationship_captions.json',
      ).readAsString(),
    ) as Map;
    final pixels = await File(
      'test/fixtures/director_separation/${fixture['png']}',
    ).readAsBytes();
    final board = ReferenceBoard(
      title: 'Dependency graph',
      prompt: 'Complete physical teaching units with native connectors',
      image: base64Encode(pixels),
      parts: [
        for (final p in fixture['parts'])
          ReferencePart.fromJson(Map<String, dynamic>.from(p)),
      ],
    );
    final ai = SeparationAi();
    final future = DirectorSeparationReview(ai)
        .verify(board: board, model: 'test', active: () => true);
    expect(ai.pixels, pixels);
    ai.reviewPending.complete(Map<String, dynamic>.from(fixture['review']));
    await expectLater(
      future,
      throwsA(
        isA<DirectorSeparationRejected>()
            .having(
              (e) => e.requiresSourceCorrection,
              'source, not region-only repair',
              true,
            )
            .having(
              (e) => e.issues,
              'actual observed defects',
              fixture['review']['issues'],
            ),
      ),
    );
    await ai.close();
  });

  final accepted = {
    'approved': true,
    'reviewedPartIds': ['folder', 'arrow'],
    'issues': <String>[],
  };
  test(
    'only a complete explicit source rejection authorizes source correction',
    () {
      final rejected = {
        ...accepted,
        'approved': false,
        'repairScope': 'source',
        'issues': ['Essential lettering is occluded in the source pixels.'],
      };
      expect(
        () => validateDirectorSeparationReview(rejected, {'folder', 'arrow'}),
        throwsA(
          isA<DirectorSeparationRejected>().having(
            (e) => e.requiresSourceCorrection,
            'source correction',
            true,
          ),
        ),
      );
      for (final malformed in [
        {...accepted, 'repairScope': 'source'},
        {...accepted, 'repairScope': null},
        {...rejected, 'repairScope': 'none'},
        {
          ...rejected,
          'reviewedPartIds': ['folder'],
        },
        {...rejected, 'issues': <String>[]},
      ]) {
        expect(
          () =>
              validateDirectorSeparationReview(malformed, {'folder', 'arrow'}),
          throwsA(
            isA<FormatException>().having(
              (e) => e is DirectorSeparationRejected,
              'no redraw authority',
              false,
            ),
          ),
        );
      }
    },
  );
  test(
    'approval requires complete unique identity coverage and no uncertainty',
    () {
      validateDirectorSeparationReview(accepted, {'folder', 'arrow'});
      for (final response in [
        {...accepted, 'approved': false},
        {...accepted, 'approved': 'true'},
        {
          ...accepted,
          'issues': ['Occluded border'],
        },
        {...accepted, 'issues': null},
        {
          ...accepted,
          'reviewedPartIds': ['folder'],
        },
        {
          ...accepted,
          'reviewedPartIds': ['folder', 'folder'],
        },
        {
          ...accepted,
          'reviewedPartIds': ['folder', 'unknown'],
        },
      ]) {
        expect(
          () => validateDirectorSeparationReview(response, {'folder', 'arrow'}),
          throwsFormatException,
        );
      }
    },
  );

  final board = ReferenceBoard(
    title: 'Physical units',
    prompt: 'Complete units and separated connector',
    image: base64Encode([1, 2, 3]),
    parts: [
      for (final id in ['folder', 'arrow'])
        ReferencePart(
          id: id,
          name: id,
          crop: const Rect.fromLTWH(0, 0, .5, 1),
          image: 'Do not transmit duplicated base64',
          svg: 'Do not transmit duplicated vector data',
        ),
    ],
  );
  test('reviews actual source bytes and region metadata without embedding raster or vector payloads in the prompt', () async {
    final ai = SeparationAi();
    final future = DirectorSeparationReview(ai)
        .verify(board: board, model: 'test', active: () => true);
    expect(ai.pixels, [1, 2, 3]);
    final parts = ai.supplied!['parts'] as List;
    expect(parts.map((p) => p['id']), ['folder', 'arrow']);
    expect(
      parts.every((p) => !p.containsKey('image') && !p.containsKey('svg')),
      true,
    );
    ai.reviewPending.complete(accepted);
    await future;
  });
  test(
    'expanded crop and local contour coordinates use the same current frame',
    () async {
      final ai = SeparationAi();
      final changed = board.copyWith(
        parts: [
          ReferencePart(
            id: 'folder',
            name: 'Complete folder',
            crop: const Rect.fromLTWH(.1, .1, .7, .8),
            originalCrop: const Rect.fromLTWH(.2, .2, .4, .5),
            automaticContours: true,
            contours: const [
              [Offset(.1, .2), Offset(.8, .2), Offset(.8, .9)],
            ],
          ),
          board.parts.last,
        ],
      );
      final future = DirectorSeparationReview(ai)
          .verify(board: changed, model: 'test', active: () => true);
      final sent = (ai.supplied!['parts'] as List).first as Map;
      expect(sent['crop'], [.1, .1, .7, .8]);
      for (final (index, expected) in [.2, .2, .4, .5].indexed) {
        expect(sent['originalProposalCrop'][index], closeTo(expected, 1e-9));
      }
      expect(sent['contoursAreOwnershipSeeds'], true);
      final point = sent['contours'][0][0] as List;
      expect(sent['crop'][0] + point[0] * sent['crop'][2], closeTo(.17, 1e-9));
      expect(sent['crop'][1] + point[1] * sent['crop'][3], closeTo(.26, 1e-9));
      ai.reviewPending.complete(accepted);
      await future;
      await ai.close();
    },
  );
  test('stale review results cannot authorize a changed document', () async {
    final ai = SeparationAi();
    var active = true;
    final future = DirectorSeparationReview(ai)
        .verify(board: board, model: 'test', active: () => active);
    active = false;
    ai.reviewPending.complete(accepted);
    await expectLater(future, throwsFormatException);
  });
  test('unavailable integrity review reports its stage without exposing provider details', () async {
    final ai = SeparationAi();
    final result = DirectorSeparationReview(ai)
        .verify(board: board, model: 'test', active: () => true);
    ai.reviewPending.completeError(StateError('Private provider diagnostic'));
    await expectLater(
      result,
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'safe stage message',
          directorArtworkReviewUnavailable,
        ),
      ),
    );
  });
  test(
    'native editable boards do not invoke image-separation review',
    () async {
      final ai = SeparationAi();
      await DirectorSeparationReview(ai).verify(
        board: board.copyWith(
          editableScene: Scene(graphics: [Graphic(text: 'Code')]),
        ),
        model: 'test',
        active: () => true,
      );
      expect(ai.supplied, isNull);
      await expectLater(
        DirectorSeparationReview(FakeStudioAi())
            .verify(board: board, model: 'test', active: () => true),
        throwsFormatException,
      );
    },
  );
}
