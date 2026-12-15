import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_attention_review.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class AttentionAi extends FakeStudioAi implements VisualStudioAi {
  int calls = 0;
  Completer<void>? gate;
  Map<String, dynamic> answer = {
    'decision': 'static',
    'reason': 'Keep code and both ends of the explanatory relation visible.',
    'ids': [],
    'region': [0, 0, 1, 1],
    'contextRegions': [
      [0, 0, 1, 1],
    ],
    'firstWord': 0,
    'lastWord': 0,
  };
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    calls++;
    await gate?.future;
    return answer;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late AttentionAi ai;
  late Scene scene;
  late DoodleProject source;
  final words = SpeechTranscript(
    words: [
      for (var i = 0; i < 12; i++)
        SpeechWord('word $i', i.toDouble(), i + .8, 1),
    ],
    engine: 'fixture',
    fingerprint: 'original',
  );
  setUp(() {
    art = ArtworkStore();
    ai = AttentionAi();
    scene = Scene(
      id: 'original',
      holdDuration: 11,
      graphics: [
        Graphic(
          id: 'board',
          width: 960,
          height: 540,
          duration: 1,
          svg: '<svg width="960" height="540"><path d="M50 50L850 450"/></svg>',
        ),
      ],
    );
    source = DoodleProject(scenes: [scene]);
  });
  tearDown(() async {
    await art.dispose();
  });
  test('automatic visual review chooses static without changing approved artwork or cameras', () async {
    final result = await DirectorAttentionReview(ai, art).review(
      source: source,
      scene: scene,
      transcript: words,
      model: 'model',
      intact: true,
      returning: false,
      active: () => true,
    );
    expect(ai.calls, 1);
    expect(result.scene.graphics.single, same(scene.graphics.single));
    expect(result.scene.cameras, isEmpty);
    expect(result.scene.holdDuration, scene.holdDuration);
    expect(result.scene.sourceJson[directorAttentionKey]['decision'], 'static');
    expect(result.scene.sourceJson[directorAttentionKey]['visualReview'], true);
  });
  test('unverified internal panel crop is vetoed even when model proposes a plausible focus', () async {
    ai.answer = {
      ...ai.answer,
      'decision': 'focus',
      'ids': ['board'],
      'region': [.1, .75, .65, .98],
      'contextRegions': [
        [.1, .75, .65, .98],
      ],
      'firstWord': 3,
      'lastWord': 7,
    };
    final result = await DirectorAttentionReview(ai, art).review(
      source: source,
      scene: scene,
      transcript: words,
      model: 'model',
      intact: true,
      returning: false,
      active: () => true,
    );
    expect(result.scene.cameras, isEmpty);
    expect(result.scene.sourceJson[directorAttentionKey]['decision'], 'static');
    expect(
      result.scene.sourceJson[directorAttentionKey]['reason'],
      contains('context boundaries'),
    );
    expect(result.scene.graphics.single, same(scene.graphics.single));
  });
  test('returns retain existing safe emphasis without another model request or camera quota', () async {
    final existing = scene.copyWith(
      graphics: [
        ...scene.graphics,
        Graphic(
          id: 'mark',
          sourceJson: {
            graphicSyncKey: {'generated': true},
          },
        ),
      ],
    );
    final result = await DirectorAttentionReview(ai, art).review(
      source: source,
      scene: existing,
      transcript: words,
      model: 'model',
      intact: true,
      returning: true,
      active: () => true,
    );
    expect(ai.calls, 0);
    expect(result.scene.graphics.last, same(existing.graphics.last));
    expect(
      result.scene.sourceJson[directorAttentionKey]['decision'],
      'existingEmphasis',
    );
    expect(result.scene.cameras, isEmpty);
  });
  test('stale or cancelled attention output must abort rather than authorize a commit', () async {
    ai.gate = Completer<void>();
    var active = true;
    final pending = DirectorAttentionReview(ai, art).review(
      source: source,
      scene: scene,
      transcript: words,
      model: 'model',
      intact: true,
      returning: false,
      active: () => active,
    );
    while (ai.calls == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    active = false;
    ai.gate!.complete();
    await expectLater(pending, throwsFormatException);
    expect(source.scenes.single, same(scene));
  });
}
