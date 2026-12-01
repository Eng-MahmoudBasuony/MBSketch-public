import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_composition.dart';
import 'package:mbsketch/features/video_director/domain/director_edits.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_recording.dart';
import 'package:mbsketch/features/video_director/domain/director_session.dart';

void main() {
  test('recording boundary omits only new overflowing accents and retains all original artwork', () {
    final original = Graphic(id: 'original', text: 'Hello', duration: .45);
    final source = Scene(
      id: 'scene',
      sourceJson: const {'Preserved': 'metadata'},
      graphics: [original],
      audioClips: const [
        SceneAudioClip(
          id: 'audio',
          start: 0,
          sourceDuration: 1.1,
          clip: AudioClip(name: 'voice.wav', data: 'retained'),
        ),
      ],
    );
    final transcript = SpeechTranscript(
      engine: 'verified',
      fingerprint: 'source',
      words: const [SpeechWord('Hello', 0, 1.1, 1)],
    );
    const reveal = SyncCue(
      id: 'original',
      graphicId: 'original',
      start: 0,
      duration: .65,
      firstWord: 0,
      lastWord: 0,
      reason: 'spoken subject',
      confidence: 1,
    );
    const accent = SyncCue(
      id: 'sync-emphasis:original',
      graphicId: 'original',
      start: 1,
      duration: .65,
      firstWord: 0,
      lastWord: 0,
      reason: 'teaching beat',
      confidence: 1,
      emphasis: SyncEmphasis.underline,
    );
    final scene = composeSyncedScene(
      source: source,
      schedule: SyncSchedule([reveal, accent], const []),
      transcript: transcript,
      script: 'Hello',
      links: const [
        ElementSpeechLink(
          graphicId: 'original',
          firstWord: 0,
          lastWord: 0,
          confidence: 1,
          reason: 'spoken subject',
        ),
      ],
      emphasisGraphics: {accent.id: Graphic(id: accent.id, svg: '<svg/>')},
    );
    final fitted = fitDirectorRecordingScene(scene, 1.1);
    expect(fitted.scene.graphics.map((g) => g.id), ['original']);
    expect(fitted.scene.graphics.single.text, original.text);
    expect(fitted.scene.graphics.single.duration, reveal.duration);
    expect(fitted.scene.holdDuration, closeTo(.45, 1e-9));
    expect(fitted.scene.audioClips.single, same(source.audioClips.single));
    expect(fitted.scene.sourceJson['Preserved'], 'metadata');
    expect(
      fitted.scene.sourceJson[sceneSyncKey]['links'],
      scene.sourceJson[sceneSyncKey]['links'],
    );
    expect(fitted.notes.single['graphicId'], original.id);
    expect(scene.graphics.length, 2);
    expect(() => fitDirectorRecordingScene(scene, .5), throwsFormatException);
    final pinned = composeSyncedScene(
      source: source,
      schedule: SyncSchedule([
        reveal,
        accent.copyWith(pinDuration: true),
      ], const []),
      transcript: transcript,
      script: 'Hello',
      emphasisGraphics: {accent.id: Graphic(id: accent.id, svg: '<svg/>')},
    );
    expect(() => fitDirectorRecordingScene(pinned, 1.1), throwsFormatException);
  });
  test('bounded command protocol rejects code, unknown actions and malformed arguments', () {
    expect(
      () => DirectorCommand.parse({
        'reply': '',
        'action': 'shell',
        'arguments': '{}',
      }),
      throwsFormatException,
    );
    expect(
      () => DirectorCommand.parse({
        'reply': '',
        'action': 'edit_scene',
        'arguments': 'rm -rf',
      }),
      throwsFormatException,
    );
    expect(
      () => DirectorCommand.parse({
        'reply': '',
        'action': 'finish',
        'arguments': '[]',
      }),
      throwsFormatException,
    );
    final command = DirectorCommand.parse({
      'reply': 'أهلًا',
      'action': 'finish',
      'arguments': '{}',
    });
    expect(command.reply, 'أهلًا');
  });
  test('patch preserves document identity, all assets, manual metadata, audio, fonts and other scenes', () {
    final audio = SceneAudioClip(
      id: 'voice',
      clip: const AudioClip(name: 'original', data: 'YWJj', volume: .4),
      start: 2,
      sourceDuration: 12,
    );
    final a = Graphic(
      id: 'a',
      text: 'مرحبا Hello',
      x: 8,
      font: 'Owner font',
      fontData: 'private',
      sourceJson: {
        'unknown': {'owner': true},
      },
    );
    final other = Scene(
      id: 'other',
      graphics: [Graphic(id: 'other-art')],
    );
    final scene = Scene(
      id: 's',
      graphics: [
        a,
        Graphic(id: 'b', svg: '<svg/>'),
      ],
      audioClips: [audio],
      cameras: [CameraMove(id: 'camera')],
      sourceJson: {'owner': 'preserved'},
    );
    final project = DoodleProject(
      id: 'p',
      sourceJson: {'custom': true},
      scenes: [scene, other],
    );
    final next = editDirectorScene(project, {
      'sceneId': 's',
      'edits': [
        {'graphicId': 'a', 'property': 'x', 'value': 40},
        {'graphicId': 'a', 'property': 'text', 'value': 'نص جديد'},
      ],
    });
    expect(next.id, project.id);
    expect(identical(next.scenes[1], other), isTrue);
    final result = next.scenes[0];
    expect(result.graphics.map((g) => g.id), ['a', 'b']);
    expect(result.graphics.first.fontData, 'private');
    expect(result.graphics.first.font, 'Owner font');
    expect(result.graphics.first.sourceJson, a.sourceJson);
    expect(result.cameras.single.id, 'camera');
    expect(result.audioClips.single.clip.volume, .4);
    expect(result.audioClips.single.start, 2);
    expect(result.sourceJson, scene.sourceJson);
    expect(next.sourceJson, project.sourceJson);
    expect(a.text, 'مرحبا Hello');
    final reopened = DoodleProject.decode(jsonEncode(next.toJson()));
    expect(reopened.scenes[0].graphics.first.text, 'نص جديد');
    expect(reopened.scenes[0].audioClips.single.toJson(), audio.toJson());
  });
  test('invalid batch changes nothing; locked/hidden/rich text/manual sync timing are protected', () {
    final scene = Scene(
      id: 's',
      graphics: [
        Graphic(id: 'a', x: 1),
        Graphic(id: 'locked', locked: true),
        Graphic(id: 'hidden', visible: false),
        Graphic(
          id: 'pinned',
          sourceJson: {
            graphicSyncKey: {'pinStart': true},
          },
        ),
      ],
    );
    final project = DoodleProject(scenes: [scene]);
    for (final id in ['locked', 'hidden', 'unknown']) {
      expect(
        () => editDirectorScene(project, {
          'sceneId': 's',
          'edits': [
            {'graphicId': 'a', 'property': 'x', 'value': 200},
            {'graphicId': id, 'property': 'x', 'value': 300},
          ],
        }),
        throwsFormatException,
      );
      expect(project.scenes.single.graphics.first.x, 1);
    }
    expect(
      () => editDirectorScene(project, {
        'sceneId': 's',
        'edits': [
          {'graphicId': 'pinned', 'property': 'duration', 'value': 4},
        ],
      }),
      throwsFormatException,
    );
    for (final value in [double.nan, double.infinity, -1]) {
      expect(
        () => editDirectorScene(project, {
          'sceneId': 's',
          'edits': [
            {'graphicId': 'a', 'property': 'duration', 'value': value},
          ],
        }),
        throwsFormatException,
      );
    }
    expect(
      identical(
        editDirectorScene(project, {
          'sceneId': 's',
          'edits': [
            {'graphicId': 'a', 'property': 'x', 'value': 1},
          ],
        }),
        project,
      ),
      isTrue,
    );
  });
  test('group order retains every element once, unknown/repeated scenes are rejected', () {
    final scene = Scene(
      id: 's',
      graphics: [
        Graphic(id: 'a', groupId: 'group'),
        Graphic(id: 'b', groupId: 'group'),
        Graphic(id: 'c'),
      ],
    );
    final project = DoodleProject(
      scenes: [
        scene,
        Scene(id: 'other'),
      ],
    );
    final next = editDirectorScene(project, {
      'sceneId': 's',
      'move': {
        'ids': ['b'],
        'placement': 'last',
      },
    });
    expect(next.scenes.first.graphics.map((g) => g.id), ['c', 'a', 'b']);
    expect(
      () => editDirectorScene(project, {
        'sceneId': 's',
        'edits': [
          {'graphicId': 'a', 'property': 'x', 'value': 8},
        ],
      }),
      throwsFormatException,
    );
    for (final ids in [
      ['s', 's'],
      ['other'],
      ['s', 'unknown'],
    ]) {
      expect(
        () => reorderDirectorScenes(project, {'ids': ids}),
        throwsFormatException,
      );
    }
    final reordered = reorderDirectorScenes(project, {
      'ids': ['other', 's'],
    });
    expect(identical(reordered.scenes.last, scene), isTrue);
  });
  test('audio splits derive from words, retain pauses and payload and reject rewritten/omitted speech', () {
    final recording = DirectorRecording(
      const SceneAudioClip(
        id: 'recording',
        clip: AudioClip(name: 'voice', data: 'original', volume: .8),
        start: 0,
        sourceDuration: 8,
      ),
      SpeechTranscript(
        engine: 'real-timing',
        fingerprint: 'source',
        words: const [
          SpeechWord('أهلاً', 1, 1.4, 1),
          SpeechWord('بكم.', 2, 2.5, 1),
          SpeechWord('Solar', 4, 4.4, .9),
          SpeechWord('energy', 5, 6, .9),
        ],
      ),
    );
    final parts = partitionDirectorRecording(recording, [
      'اهلا بكم',
      'Solar energy',
    ]);
    expect(parts.map((p) => p.clip.duration), [4, 4]);
    expect(parts.first.clip.clip.trimStart, 0);
    expect(parts.last.clip.clip.trimEnd, 8);
    expect(parts.last.transcript.words.first.start, 0);
    expect(parts.last.transcript.words.last.end, 2);
    expect(parts.every((p) => p.clip.clip.data == 'original'), isTrue);
    expect(parts.every((p) => p.clip.clip.volume == .8), isTrue);
    expect(parts.expand((p) => p.transcript.words).length, 4);
    for (final narration in [
      ['أهلاً بكم'],
      ['Solar energy', 'أهلاً بكم'],
      ['أهلاً بكم', 'new claim'],
    ]) {
      expect(
        () => partitionDirectorRecording(recording, narration),
        throwsFormatException,
      );
    }
  });
  test('session recovery is bounded and project-specific and does not persist credentials', () {
    var session = DirectorSession(projectId: 'p');
    for (var i = 0; i < directorMaxMessages + 10; i++) {
      session = session.append(DirectorMessage('user', 'طلب $i'));
    }
    final restored = DirectorSession.fromJson(
      jsonDecode(jsonEncode(session.toJson())),
    );
    expect(restored.messages.length, directorMaxMessages);
    expect(restored.messages.first.text, 'طلب 10');
    expect(restored.projectId, 'p');
    expect(restored.toJson().keys, ['version', 'projectId', 'messages']);
  });
}
