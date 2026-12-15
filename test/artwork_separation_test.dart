import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_separation/artwork_separation_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/animation/artwork_separation_policy.dart';
import 'package:mbsketch/features/reference_studio/domain/animation/reference_animation_checkpoint.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';

const svg =
    '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><path d="M1 1L9 9" stroke="black"/></svg>';
Graphic source({double rotation = 0}) => Graphic(
  id: 'original',
  name: 'جهاز وكود code',
  x: 20,
  y: 30,
  width: 200,
  height: 100,
  rotation: rotation,
  duration: 6,
  delay: .8,
  svg: svg,
  groupId: 'manual-group',
  sourceJson: const {
    'unknown': 'preserve',
    'FlutterReferenceSource': {
      'png': 'original',
      'crop': [0, 0, 1, 1],
    },
  },
);
List<ArtworkSeparationPart> parts() => [
  for (final (id, crop) in [
    ('subject', const Rect.fromLTWH(.2, .1, .6, .8)),
    ('left-arrow', const Rect.fromLTWH(0, .1, .2, .2)),
    ('right-arrow', const Rect.fromLTWH(.8, .7, .2, .2)),
  ])
    ArtworkSeparationPart(
      Graphic(
        id: id,
        svg: svg,
        name: id,
        sourceJson: {
          'FlutterReferenceSource': {
            'png': id,
            'crop': [0, 0, 1, 1],
          },
        },
      ),
      crop,
    ),
];
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final rotation in [0.0, math.pi / 2, -.8]) {
    test(
      'split geometry preserves rotated source placement, metadata and total time $rotation',
      () {
        final original = source(rotation: rotation), input = parts();
        final result = separateArtwork(original, input);
        expect(result.map((g) => g.id), [
          'original',
          'left-arrow',
          'right-arrow',
        ]);
        expect(
          result.fold<double>(0, (n, g) => n + g.delay + g.duration),
          closeTo(6.8, 1e-12),
        );
        for (var i = 0; i < result.length; i++) {
          final g = result[i], p = input[i];
          final local = Offset(
            (p.crop.center.dx - .5) * original.width,
            (p.crop.center.dy - .5) * original.height,
          );
          final expected =
              original.rect.center +
              Offset(
                local.dx * math.cos(rotation) - local.dy * math.sin(rotation),
                local.dx * math.sin(rotation) + local.dy * math.cos(rotation),
              );
          expect((g.rect.center - expected).distance, lessThan(1e-9));
          expect(g.rotation, original.rotation);
          expect(g.groupId, original.groupId);
          expect(g.sourceJson['unknown'], 'preserve');
          expect(
            g.sourceJson['FlutterReferenceSource'],
            p.graphic.sourceJson['FlutterReferenceSource'],
          );
        }
      },
    );
  }
  test(
    'invalid geometry, duplicate IDs, hidden and locked artwork never split',
    () {
      for (final invalid in [
        source().copyWith(locked: true),
        source().copyWith(visible: false),
        source().copyWith(text: 'Arabic عربي'),
        source().copyWith(duration: double.nan),
      ]) {
        expect(() => separateArtwork(invalid, parts()), throwsFormatException);
      }
      for (final invalid in [
        <ArtworkSeparationPart>[],
        [parts()[0]],
        [parts()[0], parts()[0]],
        [
          parts()[0],
          ArtworkSeparationPart(
            parts()[1].graphic,
            const Rect.fromLTWH(-.1, 0, .2, .2),
          ),
        ],
      ]) {
        expect(() => separateArtwork(source(), invalid), throwsFormatException);
      }
    },
  );
  test('structural review rejects grouping, incomplete coverage and contradictory approval', () {
    const ids = {'body', 'a', 'b'};
    final accepted = {
      'approved': true,
      'reviewedPartIds': ['body', 'a', 'b'],
      'primaryPartId': 'body',
      'connectors': ['a', 'b'],
      'issues': [],
    };
    expect(validateArtworkSeparationReview(accepted, ids), 'body');
    for (final bad in [
      {...accepted, 'approved': false},
      {
        ...accepted,
        'issues': ['arrow cuts border'],
      },
      {...accepted, 'connectors': []},
      {
        ...accepted,
        'connectors': ['body'],
      },
      {
        ...accepted,
        'connectors': ['a', 'a'],
      },
      {
        ...accepted,
        'connectors': ['unknown'],
      },
      {
        ...accepted,
        'reviewedPartIds': ['body', 'a', 'a'],
      },
      {...accepted, 'primaryPartId': 'missing'},
    ]) {
      expect(
        () => validateArtworkSeparationReview(bad, ids),
        throwsFormatException,
      );
    }
  });
  test('one document commit supports Undo Redo and roundtrip without moving other elements or audio', () async {
    final original = source(),
        untouched = Graphic(
          id: 'untouched',
          text: 'عربي code',
          delay: 2,
          duration: 3,
        );
    final scene = Scene(
      id: 'scene',
      graphics: [untouched, original],
      holdDuration: 4,
      audioClips: const [
        SceneAudioClip(
          id: 'voice',
          clip: AudioClip(name: 'voice', data: 'original-data', volume: .7),
          start: .3,
          sourceDuration: 4,
        ),
      ],
      sourceJson: const {
        'unknownScene': {'keep': true},
      },
    );
    final project = DoodleProject(
      id: 'project',
      scenes: [scene],
      sourceJson: const {'owner': 'preserve'},
    );
    final art = ArtworkStore(),
        editor = EditorCubit(ArtworkStore(), project: project);
    try {
      expect(
        editor.applyArtworkSeparation(
          source: project,
          documentEpoch: editor.documentEpoch,
          revision: 0,
          sceneId: scene.id,
          graphicId: original.id,
          parts: parts(),
        ),
        true,
      );
      expect(editor.canUndo, true);
      expect(editor.state.scene.graphics.length, 4);
      expect(identical(editor.state.scene.graphics.first, untouched), true);
      final committed = jsonEncode(editor.state.project.toJson());
      expect(
        jsonEncode(DoodleProject.fromJson(jsonDecode(committed)).toJson()),
        committed,
      );
      editor.undo();
      expect(
        jsonEncode(editor.state.project.toJson()),
        jsonEncode(project.toJson()),
      );
      editor.redo();
      expect(jsonEncode(editor.state.project.toJson()), committed);
      expect(editor.state.scene.holdDuration, 4);
      expect(editor.state.scene.sourceJson['unknownScene'], {'keep': true});
    } finally {
      await editor.close();
      await editor.artworks.dispose();
      await art.dispose();
    }
  });
  test('stale source/revision/scene and colliding IDs reject without document changes', () async {
    final original = source(),
        project = DoodleProject(
          scenes: [
            Scene(
              id: 'scene',
              graphics: [
                original,
                Graphic(id: 'right-arrow'),
              ],
            ),
          ],
        );
    final editor = EditorCubit(ArtworkStore(), project: project);
    try {
      for (final values in [
        (project, 0, 'scene'),
        (project, 1, 'scene'),
        (project, 0, 'other'),
        (DoodleProject(), 0, 'scene'),
      ]) {
        expect(
          editor.applyArtworkSeparation(
            source: values.$1,
            documentEpoch: editor.documentEpoch,
            revision: values.$2,
            sceneId: values.$3,
            graphicId: original.id,
            parts: parts(),
          ),
          false,
        );
      }
      expect(editor.canUndo, false);
      expect(identical(editor.state.project, project), true);
    } finally {
      await editor.close();
      await editor.artworks.dispose();
    }
  });
  test('legacy drafts retain representation; independent policy and checkpoints roundtrip', () {
    final legacy = ReferenceDocument(
      boards: [ReferenceBoard(id: 'b', title: 'title', prompt: 'prompt')],
    );
    final json = legacy.toJson();
    expect(json.containsKey('animationPreparation'), false);
    expect(
      (json['boards'] as List).single.containsKey('independentAnimation'),
      false,
    );
    expect(ReferenceDocument.fromJson(json).toJson(), json);
    final checkpoint = ReferenceAnimationCheckpoint(
      sourceRepairs: 2,
      regionRepairs: 1,
      reviewed: true,
      pendingSourceRepair: 'fix source',
    );
    final modern = legacy.copyWith(animationPreparation: checkpoint);
    expect(
      ReferenceDocument.fromJson(modern.toJson()).toJson(),
      modern.toJson(),
    );
    expect(
      () => ReferenceAnimationCheckpoint.fromJson({
        ...checkpoint.toJson(),
        'sourceRepairs': 3,
      }),
      throwsFormatException,
    );
    expect(
      referenceRegionInstructions(ReferenceRegionPurpose.independentConnectors),
      contains('EACH complete arrow'),
    );
    expect(
      referenceRegionInstructions(ReferenceRegionPurpose.editableLayers),
      contains('transitively'),
    );
  });
}
