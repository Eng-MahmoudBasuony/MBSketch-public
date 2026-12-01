import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/video_director/domain/director_preparation.dart';
import 'package:mbsketch/features/video_director/domain/director_project_audio.dart';
import 'package:mbsketch/features/video_director/domain/director_storyboard.dart';

Map<String, dynamic> legacyScene() => {
  'FlutterId': 'scene-عربي / folder',
  'Name': 'شرح',
  'UnknownSceneMetadata': {'owner': 'preserve'},
  'FlutterVoiceover': const AudioClip(
    name: 'voice.m4a',
    data: 'c291cmNl',
    trimStart: 1,
    trimEnd: 5,
    volume: .7,
    drawingOnly: false,
    beforeLeveling: AudioClip(name: 'original', data: 'b3JpZ2luYWw='),
  ).toJson(),
};

DirectorNarrationTrack trackFor(Scene scene) => DirectorNarrationTrack([
  DirectorProjectNarration(
    DirectorProjectAudioScene(
      scene: scene,
      start: 0,
      duration: 4,
      clips: [
        for (final clip in scene.audioClips)
          SceneAudioClip.fromJson({...clip.toJson(), 'sourceDuration': 8}),
      ],
    ),
    [
      SpeechTranscript(
        engine: 'fixture',
        fingerprint: 'fixture',
        words: const [SpeechWord('شرح', 0, 1, 1), SpeechWord('Path', 2, 3, 1)],
      ),
    ],
  ),
]);

void main() {
  test('legacy voiceover identity survives decode, save/reopen and unrelated edits without changing audio or JSON format', () {
    final raw = legacyScene();
    final first = Scene.fromJson(raw), second = Scene.fromJson(raw);
    expect(first.audioClips.single.id, legacyVoiceoverClipId(first.id));
    expect(first.audioClips.single.id, second.audioClips.single.id);
    final saved = first.toJson();
    expect(saved['FlutterAudioClips'], isNull);
    expect(saved['FlutterVoiceover'], raw['FlutterVoiceover']);
    expect(saved['UnknownSceneMetadata'], raw['UnknownSceneMetadata']);
    final reopened = Scene.fromJson(jsonDecode(jsonEncode(saved)));
    expect(
      reopened.audioClips.single.toJson(),
      first.audioClips.single.toJson(),
    );
    expect(
      first.copyWith(name: 'changed').audioClips.single.id,
      first.audioClips.single.id,
    );
    expect(trackFor(first).sources, trackFor(reopened).sources);
    expect(
      trackFor(first).encodedAudioSources,
      trackFor(reopened).encodedAudioSources,
    );
    expect(
      legacyVoiceoverClipId('different'),
      isNot(first.audioClips.single.id),
    );
  });

  test('modern explicit clip identities and placements are retained; missing scene identity keeps existing allocation', () {
    final raw = legacyScene();
    final explicit = SceneAudioClip(
      id: 'manual-id',
      clip: AudioClip.fromJson(raw['FlutterVoiceover']),
      start: .5,
      sourceDuration: 8,
    );
    final scene = Scene.fromJson({
      ...raw,
      'FlutterAudioClips': [explicit.toJson()],
    });
    expect(scene.audioClips.single.toJson(), explicit.toJson());
    expect(Scene.fromJson(scene.toJson()).audioClips.single.id, 'manual-id');
    final withoutId = {...raw}..remove('FlutterId');
    expect(Scene.fromJson(withoutId).id, isNot(Scene.fromJson(withoutId).id));
    expect(
      Scene.fromJson(withoutId).audioClips.single.id,
      isNot(Scene.fromJson(withoutId).audioClips.single.id),
    );
  });

  test('one-time bound legacy migration keeps only complete pending source and rejects changed context, content, approvals or modern identities', () {
    final scene = Scene.fromJson(legacyScene());
    final source = DoodleProject(id: 'project', scenes: [scene]);
    final track = trackFor(scene);
    final story = <String, dynamic>{
      'boards': [
        {
          'key': 'board',
          'title': 'شرح',
          'prompt': 'Complete local folder',
          'role': 'overview',
        },
      ],
      'scenes': [
        {'board': 'board', 'focus': '', 'firstWord': 0, 'lastWord': 1},
      ],
      'corrections': [],
    };
    final board = ReferenceBoard(
      id: 'board',
      title: 'شرح',
      prompt: 'Complete local folder',
      sourceScript: track.text,
      narration: track.text,
      image: 'c291cmNl',
      approved: false,
    );
    DirectorPreparation pending({
      int revision = 1,
      Map<String, dynamic>? plan,
      List<ReferenceBoard>? boards,
      List<ReferenceBoard>? unreviewed,
      String? binding,
    }) => DirectorPreparation(
      projectId: source.id,
      input: 'a' * 64,
      reference: 'b' * 64,
      operationBinding: binding ?? 'c' * 64,
      sourceIdentityRevision: revision,
      story: plan ?? story,
      boards: boards ?? [],
      pendingBoards: unreviewed ?? [board],
    );
    bool accepts(
      DirectorPreparation stored, {
      DoodleProject? current,
      DirectorNarrationTrack? narration,
      String? binding,
      String? reference,
    }) => canRetainBoundLegacyPending(
      stored: stored,
      source: current ?? source,
      track: narration ?? track,
      operationBinding: binding ?? 'c' * 64,
      referenceDigest: reference ?? 'b' * 64,
    );
    final original = pending();
    expect(accepts(original), true);
    expect(original.boards, isEmpty);
    expect(original.pendingBoards.single.approved, false);
    expect(accepts(pending(revision: 2)), false);
    expect(accepts(original, binding: 'd' * 64), false);
    expect(accepts(original, reference: 'd' * 64), false);
    expect(
      accepts(
        original,
        current: DoodleProject(id: 'other', scenes: source.scenes),
      ),
      false,
    );
    expect(accepts(pending(boards: [board])), false);
    expect(accepts(pending(unreviewed: [])), false);
    for (final field in [
      'id',
      'title',
      'prompt',
      'sourceScript',
      'narration',
    ]) {
      final altered = ReferenceBoard.fromJson({
        ...board.toJson(),
        field: 'different',
      });
      expect(accepts(pending(unreviewed: [altered])), false, reason: field);
    }
    expect(
      accepts(
        pending(
          plan: {
            ...story,
            'scenes': [
              {'board': 'board', 'focus': '', 'firstWord': 1, 'lastWord': 1},
            ],
          },
        ),
      ),
      false,
    );
    final modern = Scene.fromJson({
      ...legacyScene(),
      'FlutterAudioClips': [
        {...scene.audioClips.single.toJson(), 'sourceDuration': 8},
      ],
    });
    expect(
      accepts(
        original,
        current: source.copyWith(scenes: [modern]),
        narration: trackFor(modern),
      ),
      false,
    );
    // This function cannot restore cached approval. Matching modern checkpoints
    // must use exact input fingerprints in the automatic owner instead.
    expect(original.pendingBoards.single.image, board.image);
  });
}
