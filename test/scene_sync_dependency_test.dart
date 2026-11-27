import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_dependency_phrases.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_scheduler.dart';
import 'package:mbsketch/features/scene_sync/infrastructure/scene_linker.dart';
import 'package:mbsketch/features/script_studio/infrastructure/studio_ai.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class _VisualAi extends FakeStudioAi implements VisualStudioAi {
  void Function()? onResponse;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    final result = await generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
    );
    onResponse?.call();
    return result;
  }
}

void main() {
  late SpeechTranscript transcript;
  late Scene scene;
  late List<ElementSpeechLink> original;
  late _VisualAi ai;
  late CodexSceneSpeechLinker linker;
  setUp(() async {
    final fixture = jsonDecode(
      await File('test/fixtures/scene_sync/dependency_phrase_conflict.json')
          .readAsString(),
    ) as Map;
    transcript = SpeechTranscript.fromJson({
      'words': fixture['words'],
      'engine': 'recorded-relationship-fixture',
      'fingerprint': 'dependency-window',
    });
    original = [
      for (final row in (fixture['links'] as List).cast<Map>())
        ElementSpeechLink(
          graphicId: row['id'],
          firstWord: row['first'],
          lastWord: row['first'],
          confidence: .9,
          reason: 'Recorded phrase evidence',
          dependencies: (row['dependencies'] as List).cast<String>(),
        ),
    ];
    scene = Scene(
      graphics: [
        for (final link in original) Graphic(id: link.graphicId, duration: .45),
      ],
    );
    ai = _VisualAi();
    linker = CodexSceneSpeechLinker(ai);
  });
  tearDown(() => ai.close());
  Map<String, dynamic> response(List<ElementSpeechLink> links) => {
    'links': links.map((l) => l.toJson()).toList(),
  };
  List<ElementSpeechLink> repaired() => [
    for (final l in original)
      ElementSpeechLink(
        graphicId: l.graphicId,
        firstWord: l.graphicId == 'arrow' ? 1 : 0,
        lastWord: l.graphicId == 'arrow' ? 1 : 0,
        confidence: l.confidence,
        reason: 'Actual opening context clause',
        dependencies: l.dependencies,
      ),
  ];
  Future<List<ElementSpeechLink>> link({
    Scene? source,
    List<ElementSpeechLink> baseline = const [],
  }) => linker.link(
    scene: source ?? scene,
    transcript: transcript,
    script: '',
    image: Uint8List(0),
    baselineLinks: baseline,
  );

  test('recorded file chrome conflict repairs phrase evidence without changing group order, source or speech', () async {
    final fixture = jsonDecode(
      await File('test/fixtures/scene_sync/group_phrase_conflict.json')
          .readAsString(),
    ) as Map;
    transcript = SpeechTranscript.fromJson({
      'words': fixture['words'],
      'engine': 'recorded-ui',
      'fingerprint': 'group-order',
    });
    final elements = (fixture['elements'] as List).cast<Map>();
    scene = Scene(
      graphics: [
        for (final (index, e) in elements.indexed)
          Graphic(
            id: e['graphicId'],
            name: e['name'],
            text: e['text'],
            groupId: e['groupId'],
            duration: index == 0 ? 0 : .45,
          ),
      ],
    );
    original = parseSceneLinks(
      {'links': fixture['links']},
      scene.graphics.map((g) => g.id).toSet(),
      transcript.words.length,
    );
    final conflicts = dependencyPhraseConflicts(scene, transcript, original);
    expect(conflicts, isNotEmpty);
    expect(
      conflicts.any((c) => c['code'] == 'group_order_outside_reveal_phrase'),
      true,
    );
    final fixed = [
      for (final l in original)
        if (conflicts.any((c) => c['previousGroupMember'] == l.graphicId))
          ElementSpeechLink(
            graphicId: l.graphicId,
            firstWord: 8,
            lastWord: 14,
            confidence: l.confidence,
            reason: 'Existing tab underline belongs to the opening file presentation.',
            dependencies: l.dependencies,
            emphasis: l.emphasis,
            emphasisWord: l.emphasisWord,
            additionalEmphases: l.additionalEmphases,
            region: l.region,
          )
        else
          l,
    ];
    ai.answers.addAll([response(original), response(fixed)]);
    final before = scene.toJson(), words = transcript.toJson();
    final result = await link();
    expect(ai.prompts, hasLength(2));
    expect(dependencyPhraseConflicts(scene, transcript, result), isEmpty);
    expect(scene.toJson(), before);
    expect(transcript.toJson(), words);
    final schedule = const WhiteboardSyncPolicy().schedule(
      scene: scene,
      transcript: transcript,
      links: result,
      drawingCosts: {for (final g in scene.graphics) g.id: .45},
      semanticOrder: true,
    );
    expect(
      schedule.issues.where((i) => i.blocking).map((i) => i.message),
      isEmpty,
    );
    final group = elements[15]['groupId'];
    expect(
      schedule.cues
          .where(
            (c) =>
                !c.isEmphasis &&
                scene.graphics
                        .singleWhere((g) => g.id == c.graphicId)
                        .groupId ==
                    group,
          )
          .map((c) => c.graphicId),
      scene.graphics.where((g) => g.groupId == group).map((g) => g.id),
    );
  });

  test(
    'actual dependency timing contradiction fails at both pen-cost bounds',
    () {
      final conflicts = dependencyPhraseConflicts(scene, transcript, original);
      expect(conflicts, hasLength(1));
      expect(conflicts.single['graphicId'], 'arrow');
      expect(
        conflicts.single['earliestStartLowerBound'],
        closeTo(14.178, .001),
      );
      expect(conflicts.single['phraseEnd'], 11);
      for (final cost in [.45, 7.0]) {
        final schedule = const WhiteboardSyncPolicy().schedule(
          scene: scene,
          transcript: transcript,
          links: original,
          semanticOrder: true,
          drawingCosts: {for (final g in scene.graphics) g.id: cost},
        );
        expect(schedule.valid, false);
        expect(
          schedule.issues
              .where((i) => i.blocking)
              .every((i) => i.cueId == 'arrow'),
          true,
        );
      }
    },
  );

  test('one semantic repair keeps source/dependencies and still passes real scheduling', () async {
    ai.answers.addAll([response(original), response(repaired())]);
    final before = jsonEncode(scene.toJson());
    final result = await link();
    expect(ai.prompts, hasLength(2));
    expect(
      jsonDecode(ai.prompts.last)['dependencyWindowFeedback'],
      hasLength(1),
    );
    expect(jsonEncode(scene.toJson()), before);
    expect(result.last.dependencies, ['package']);
    expect(dependencyPhraseConflicts(scene, transcript, result), isEmpty);
    final schedule = const WhiteboardSyncPolicy().schedule(
      scene: scene,
      transcript: transcript,
      links: result,
      semanticOrder: true,
      drawingCosts: {for (final g in scene.graphics) g.id: 7},
    );
    expect(schedule.valid, true);
  });

  test(
    'dropping a dependency cannot conceal an impossible repair; only two calls',
    () async {
      final dropped = [
        for (final l in original)
          ElementSpeechLink(
            graphicId: l.graphicId,
            firstWord: l.firstWord,
            lastWord: l.lastWord,
            confidence: 1,
            reason: 'Remove the dependency',
          ),
      ];
      ai.answers.addAll([response(original), response(dropped)]);
      await expectLater(link(), throwsFormatException);
      expect(ai.prompts, hasLength(2));
    },
  );

  test(
    'reveals can change but accepted emphasis and dependencies remain exact',
    () {
      const baseline = ElementSpeechLink(
        graphicId: 'a',
        firstWord: 0,
        lastWord: 0,
        confidence: .8,
        reason: 'original',
        dependencies: ['b'],
        emphasis: SyncEmphasis.underline,
        emphasisWord: 3,
        region: [.1, .2, .3, .4],
        additionalEmphases: [
          SpeechEmphasis(
            kind: SyncEmphasis.pointer,
            word: 4,
            region: [.4, .5, .6, .7],
            reason: 'another beat',
          ),
        ],
      );
      const change = ElementSpeechLink(
        graphicId: 'a',
        firstWord: 1,
        lastWord: 2,
        confidence: .9,
        reason: 'new evidence',
        emphasis: SyncEmphasis.ring,
      );
      final result = reviewDependencyPhrases([baseline], [change]).single;
      expect(result.firstWord, 1);
      expect(result.dependencies, baseline.dependencies);
      expect(result.emphasis, baseline.emphasis);
      expect(result.emphasisWord, baseline.emphasisWord);
      expect(result.region, baseline.region);
      expect(result.additionalEmphases, baseline.additionalEmphases);
    },
  );

  test(
    'geometry review and pinned timing never trigger a reveal repair',
    () async {
      ai.answers.add(response(original));
      await link(baseline: original);
      expect(ai.prompts, hasLength(1));
      ai.prompts.clear();
      ai.answers.add(response(original));
      final pinned = scene.copyWith(
        graphics: [
          scene.graphics.first.copyWith(
            sourceJson: {
              graphicSyncKey: {
                'cue': {'pinStart': true},
              },
            },
          ),
          ...scene.graphics.skip(1),
        ],
      );
      await link(source: pinned);
      expect(ai.prompts, hasLength(1));
    },
  );

  test(
    'static context is already present; cycles and unknown IDs remain invalid',
    () {
      final staticScene = scene.copyWith(
        graphics: [
          scene.graphics.first.copyWith(duration: 0),
          ...scene.graphics.skip(1),
        ],
      );
      final contextOnly = [
        original.first,
        ElementSpeechLink(
          graphicId: 'package',
          firstWord: 0,
          lastWord: 0,
          confidence: 1,
          reason: 'opening',
          dependencies: ['context'],
        ),
        original.last,
      ];
      expect(
        dependencyPhraseConflicts(staticScene, transcript, contextOnly),
        isEmpty,
      );
      final cycle = [
        ElementSpeechLink(
          graphicId: 'context',
          firstWord: 0,
          lastWord: 0,
          confidence: 1,
          reason: 'cycle',
          dependencies: ['arrow'],
        ),
        ...original.skip(1),
      ];
      expect(
        () => dependencyPhraseConflicts(scene, transcript, cycle),
        throwsFormatException,
      );
    },
  );

  test('cancellation prevents the second semantic request', () async {
    ai.answers.add(response(original));
    ai.onResponse = () {
      linker.cancel();
    };
    await expectLater(link(), throwsStateError);
    expect(ai.prompts, hasLength(1));
  });
}
