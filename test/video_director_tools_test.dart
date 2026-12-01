import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/video_director/domain/director_recording.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';

import 'script_studio_test.dart'
    show FakeStudioAi, MemoryStudioRepository, planJson, drawingJson;
import 'scene_sync_cubit_test.dart' show FakeSpeech;

Future<void> settleEditor(EditorCubit editor) async {
  if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
}

class LinkedAi extends FakeStudioAi implements VisualStudioAi {
  bool approveIndependentArtwork = true;
  String? unsupportedContentClaim;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    final input = jsonDecode(prompt) as Map;
    if ((schema['properties'] as Map).containsKey('reviewedGraphicIds')) {
      final ids = [for (final g in input['elements']) g['id']];
      return {
        'approved': true,
        'reviewedGraphicIds': ids,
        'issues': <String>[],
        if ((schema['properties'] as Map).containsKey('referenceStyle'))
          'referenceStyle': referenceStyleApproval,
        'content': {
          'claims': [
            if (unsupportedContentClaim != null)
              {
                'graphicId': ids.first,
                'text': unsupportedContentClaim,
                'basis': 'unsupported',
                'evidence': 'No source evidence.',
              },
          ],
          'noClaimGraphicIds': unsupportedContentClaim == null
              ? ids
              : ids.skip(1).toList(),
        },
      };
    }
    if (input['units'] is List) {
      return {'links': <Map<String, dynamic>>[]};
    }
    if ((schema['properties'] as Map).containsKey('reviewedPartIds')) {
      return {
        'approved': approveIndependentArtwork,
        'reviewedPartIds': [for (final part in input['parts']) part['id']],
        'issues': <String>[
          if (!approveIndependentArtwork) 'Connector occludes a folder border.',
        ],
      };
    }
    if ((schema['properties'] as Map).containsKey('decision')) {
      return {
        'decision': 'static',
        'reason': 'Preserve the full explanatory context.',
        'ids': [],
        'region': [0, 0, 1, 1],
        'contextRegions': [
          [0, 0, 1, 1],
        ],
        'firstWord': 0,
        'lastWord': 0,
      };
    }
    return {
      'links': [
        for (final element in input['elements'] as List)
          {
            'graphicId': (element as Map)['graphicId'],
            'firstWord': 0,
            'lastWord': (input['words'] as List).length - 1,
            'confidence': 1.0,
            'reason': 'spoken subject',
            'dependencies': [],
            'emphasis': 'none',
            'emphasisWord': 0,
            'region': [0, 0, 1, 1],
            'additionalEmphases': [],
          },
      ],
    };
  }
}

// Synthetic protocol fixture only; not evidence of generated-art quality.
const referenceStyleApproval = {
  'approved': true,
  'referenceTraits': ['Fixture line texture', 'Fixture restrained palette'],
  'candidateEvidence': ['Fixture complete units', 'Fixture readable labels'],
  'issues': <String>[],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late FakeStudioAi ai;
  late ProjectDirectorTools tools;
  var saved = 0, exported = 0;
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'project',
        settings: const ProjectSettings(showBrand: false),
        scenes: [
          Scene(
            id: 'existing',
            graphics: [
              Graphic(
                id: 'original',
                svg: '<svg width="100" height="100"><path d="M10 10 L80 80"/></svg>',
              ),
            ],
            sourceJson: {'OwnerMetadata': true},
          ),
        ],
      ),
    );
    ai = FakeStudioAi();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'project:director',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    await studio.load();
    saved = exported = 0;
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async {
        saved++;
        return true;
      },
      export: () async {
        exported++;
      },
    );
  });
  tearDown(() async {
    await settleEditor(editor);
    await studio.close();
    await editor.close();
    art.dispose();
  });
  test('creation appends once in one Undo step, preserves original, and rejects duplicate draft insertion', () async {
    final source = editor.state.project;
    final plan = planJson(scenes: 2);
    // Native text uses the existing font/render path and does not need drawing requests.
    for (final s in plan['scenes'] as List) {
      for (final e in (s as Map)['elements'] as List) {
        e['kind'] = 'text';
        e['text'] = 'Hello مرحبا';
      }
    }
    ai.answers.add(plan);
    final command = DirectorCommand('', 'create_video', {
      'script': 'Back up files safely.',
      'brief': 'Clear educational story',
    });
    final result = await tools.execute(
      command,
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isTrue, reason: result.data.toString());
    expect(editor.state.project.scenes.length, 3);
    expect(
      identical(editor.state.project.scenes.first, source.scenes.first),
      isTrue,
    );
    expect((result.data['sceneIds'] as List).toSet().length, 2);
    await settleEditor(editor);
    final duplicate = await tools.execute(
      command,
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(duplicate.data['ok'], isFalse);
    expect(editor.state.project.scenes.length, 3);
    final reopened = DoodleProject.decode(editor.state.project.encode());
    expect(reopened.scenes[1].graphics.single.text, 'Hello مرحبا');
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, source), isTrue);
    expect(editor.canUndo, isFalse);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.scenes.length, 3);
  });
  test(
    'oversized generated plan is rejected before drawings or document mutation',
    () async {
      await editor.close();
      editor = EditorCubit(
        art,
        project: DoodleProject(
          settings: const ProjectSettings(showBrand: false),
          scenes: [
            Scene(
              graphics: [
                for (var i = 0; i < directorMaxElements - 1; i++)
                  Graphic(id: 'original-$i'),
              ],
            ),
          ],
        ),
      );
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: FakeSpeech(),
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
      );
      final source = editor.state.project;
      ai.answers.add(planJson(scenes: 2));
      final result = await tools.execute(
        DirectorCommand('', 'create_video', {'script': 'A story', 'brief': ''}),
        tools.captureVersion(),
        () => true,
        (_) {},
      );
      expect(
        result.data['reason'],
        'scene_plan_exceeds_director_context_limit',
      );
      expect(ai.prompts.length, 1);
      expect(identical(editor.state.project, source), isTrue);
      expect(editor.canUndo, isFalse);
    },
  );

  test('redraw rejects manually changed geometry without another inference or document edit', () async {
    final plan = planJson();
    (plan['scenes'] as List).first['elements'][0]['concept'] = 'test-outline';
    ai.answers.addAll([plan, drawingJson()]);
    final result = await tools.execute(
      DirectorCommand('', 'create_video', {'script': 'A story', 'brief': ''}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isTrue);
    await settleEditor(editor);
    final scene = editor.state.project.scenes.last;
    final graphic = scene.graphics.single;
    editor.updateGraphic(
      graphic.copyWith(
        svg: '<svg width="100" height="100"><path d="M10 10 L90 90"/></svg>',
      ),
    );
    await settleEditor(editor);
    final source = editor.state.project, requests = ai.prompts.length;
    final revision = await tools.execute(
      DirectorCommand('', 'redraw_element', {
        'sceneId': scene.id,
        'graphicId': graphic.id,
        'instruction': 'Add one detail',
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(
      revision.data['reason'],
      'drawing_has_manual_changes_outside_the_director_draft',
    );
    expect(ai.prompts.length, requests);
    expect(identical(editor.state.project, source), isTrue);
  });

  test('generation failure retains prior project and does not create document history', () async {
    final source = editor.state.project;
    ai.failure = true;
    final result = await tools.execute(
      DirectorCommand('', 'create_video', {'script': 'A story', 'brief': ''}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isFalse);
    expect(identical(editor.state.project, source), isTrue);
    expect(editor.canUndo, isFalse);
  });
  test(
    'late planning after an intervening manual edit cannot commit',
    () async {
      ai.pending = Completer();
      final work = tools.execute(
        DirectorCommand('', 'create_video', {'script': 'A story', 'brief': ''}),
        tools.captureVersion(),
        () => true,
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);
      editor.updateGraphic(editor.state.scene.graphics.first.copyWith(x: 55));
      final edited = editor.state.project;
      ai.pending!.complete(planJson());
      final result = await work;
      expect(result.data['ok'], isFalse);
      expect(identical(editor.state.project, edited), isTrue);
    },
  );
  test('edits use one Undo; no-op, rejected and stale operations make no extra history', () async {
    final source = editor.state.project;
    final oldVersion = tools.captureVersion();
    final command = DirectorCommand('', 'edit_scene', {
      'sceneId': 'existing',
      'edits': [
        {'graphicId': 'original', 'property': 'x', 'value': 30},
        {'graphicId': 'original', 'property': 'duration', 'value': 3},
      ],
    });
    final result = await tools.execute(command, oldVersion, () => true, (_) {});
    expect(result.data['ok'], isTrue);
    await settleEditor(editor);
    final noOp = await tools.execute(
      command,
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(noOp.data['changed'], isFalse);
    final stale = await tools.execute(command, oldVersion, () => true, (_) {});
    expect(stale.data['ok'], isFalse);
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, source), isTrue);
    expect(editor.canUndo, isFalse);
  });
  test('layer moves use the shared order commit, preserve locked/hidden metadata and group order', () async {
    final scene = Scene(
      id: 'order',
      graphics: [
        Graphic(
          id: 'a',
          svg: '<svg width="100" height="100"><path d="M10 10 L80 80"/></svg>',
          locked: true,
          groupId: 'g',
        ),
        Graphic(
          id: 'b',
          svg: '<svg width="100" height="100"><path d="M10 10 L80 80"/></svg>',
          visible: false,
          groupId: 'g',
        ),
        Graphic(
          id: 'c',
          svg: '<svg width="100" height="100"><path d="M10 10 L80 80"/></svg>',
        ),
      ],
    );
    editor.load(editor.state.project.copyWith(scenes: [scene]));
    await settleEditor(editor);
    final source = editor.state.project;
    final command = DirectorCommand('', 'move_layers', {
      'sceneId': 'order',
      'ids': ['b'],
      'placement': 'last',
    });
    final result = await tools.execute(
      command,
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isTrue);
    expect(editor.state.scene.graphics.map((g) => g.id), ['c', 'a', 'b']);
    expect(editor.state.scene.graphics[1].locked, isTrue);
    expect(editor.state.scene.graphics[2].visible, isFalse);
    await settleEditor(editor);
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, source), isTrue);
    expect(editor.canUndo, isFalse);
  });

  test('a director session cannot operate on a different project or changed canvas', () async {
    final source = editor.state.project;
    final oldVersion = tools.captureVersion();
    editor.load(
      DoodleProject(
        id: 'other-project',
        settings: source.settings,
        scenes: source.scenes,
      ),
    );
    await settleEditor(editor);
    expect(tools.isCurrent(oldVersion), isFalse);
    expect(() => tools.context(), throwsFormatException);
    final currentOther = editor.state.project;
    final result = await tools.execute(
      DirectorCommand('', 'save_project', {}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isFalse);
    expect(saved, 0);
    expect(identical(editor.state.project, currentOther), isTrue);
    editor.load(
      source.copyWith(
        settings: source.settings.copyWith(videoWidth: 1080, videoHeight: 1920),
      ),
    );
    await settleEditor(editor);
    expect(() => tools.context(), throwsFormatException);
  });

  test('whole-scene reorder retains the active scene and clears stale layer selection', () async {
    final first = editor.state.scene;
    final other = Scene(
      id: 'other-scene',
      graphics: [
        Graphic(
          id: 'other',
          svg: '<svg width="100" height="100"><path d="M10 10 L80 80"/></svg>',
        ),
      ],
    );
    editor.load(editor.state.project.copyWith(scenes: [first, other]));
    await settleEditor(editor);
    editor.select('original');
    final source = editor.state.project;
    final result = await tools.execute(
      DirectorCommand('', 'reorder_scenes', {
        'ids': [other.id, first.id],
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isTrue);
    expect(editor.state.scene.id, first.id);
    expect(editor.state.selection, isEmpty);
    await settleEditor(editor);
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, source), isTrue);
    expect(editor.state.scene.id, first.id);
  });

  test('actual rendered intermediate frame and compact context omit private payloads', () async {
    final result = await tools.execute(
      DirectorCommand('', 'inspect_frame', {'time': .5}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isTrue);
    expect(result.image, isNotEmpty);
    expect(result.image!.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final context = jsonEncode(tools.context());
    expect(context, isNot(contains('<svg')));
    expect(context, isNot(contains('fontData')));
    expect(context, contains('original'));
    final invalid = await tools.execute(
      DirectorCommand('', 'inspect_frame', {'time': -1}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(invalid.data['ok'], isFalse);
  });
  test(
    'recording creates synchronized scenes with continuous audio and one Undo',
    () async {
      await studio.close();
      ai = LinkedAi();
      studio = StudioCubit(
        repository: MemoryStudioRepository(),
        ai: ai,
        projectId: 'project:audio-director',
        size: editor.state.project.settings.size,
        artworks: art,
      );
      await studio.load();
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: FakeSpeech(),
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
      );
      final source = editor.state.project;
      final plan = planJson(scenes: 2);
      final scenes = plan['scenes'] as List;
      scenes[0]['narration'] = 'Hello world';
      scenes[1]['narration'] = 'Solar energy';
      for (final s in scenes) {
        for (final e in (s as Map)['elements'] as List) {
          e['kind'] = 'text';
          e['text'] = 'Hello';
        }
      }
      ai.answers.add(plan);
      tools.recording = DirectorRecording(
        const SceneAudioClip(
          id: 'recording',
          clip: AudioClip(name: 'voice.wav', data: 'YWJj'),
          start: 0,
          sourceDuration: 8,
        ),
        SpeechTranscript(
          engine: 'native-word-evidence',
          fingerprint: 'source',
          words: const [
            SpeechWord('Hello', 1, 1.4, 1),
            SpeechWord('world', 2, 2.5, 1),
            SpeechWord('Solar', 4, 4.4, 1),
            SpeechWord('energy', 5, 6, 1),
          ],
        ),
      );
      final result = await tools.execute(
        DirectorCommand('', 'create_video', {'script': '', 'brief': ''}),
        tools.captureVersion(),
        () => true,
        (_) {},
      );
      expect(result.data['ok'], isTrue, reason: result.data.toString());
      await settleEditor(editor);
      expect(result.data['synchronizedWithRecording'], isTrue);
      final added = editor.state.project.scenes.skip(1).toList();
      expect(added.length, 2);
      expect(added.every((s) => s.sourceJson[sceneSyncKey] is Map), isTrue);
      for (final scene in added) {
        final cues = (scene.sourceJson[sceneSyncKey]['cues'] as List)
            .map((value) => SyncCue.fromJson(Map<String, dynamic>.from(value)))
            .where((cue) => cue.id == cue.graphicId);
        expect(cues.every((cue) => cue.duration > 0), isTrue);
        expect(cues.every((cue) => !cue.pinStart && !cue.pinDuration), isTrue);
      }
      expect(added.first.graphics.first.delay, greaterThan(0));
      expect(added.map((s) => s.audioClips.single.duration), [4, 4]);
      expect(
        added.every((s) => s.audioClips.single.clip.data == 'YWJj'),
        isTrue,
      );
      final segments = editor.state.plan!.segments.skip(1).toList();
      expect(segments.map((s) => s.plan.duration), [4, 4]);
      expect(segments[1].contentStart - segments[0].contentStart, 4);
      final reopened = DoodleProject.decode(editor.state.project.encode());
      expect(reopened.scenes[2].audioClips.single.clip.trimStart, 4);
      editor.undo();
      await settleEditor(editor);
      expect(identical(editor.state.project, source), isTrue);
      expect(editor.canUndo, isFalse);
    },
  );

  test('tight recorded speech reports direct appearances without inventing manual pins', () async {
    await studio.close();
    ai = LinkedAi();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'project:tight-recording',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    await studio.load();
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
    );
    final plan = planJson();
    final scene = (plan['scenes'] as List).single as Map;
    scene['narration'] = 'Hello world';
    for (final e in scene['elements'] as List) {
      e['kind'] = 'text';
      e['text'] = 'Hello';
    }
    ai.answers.add(plan);
    tools.recording = DirectorRecording(
      const SceneAudioClip(
        id: 'recording',
        clip: AudioClip(name: 'voice.wav', data: 'YWJj'),
        start: 0,
        sourceDuration: 1,
      ),
      SpeechTranscript(
        engine: 'verified-word-timing',
        fingerprint: 'short-source',
        words: const [
          SpeechWord('Hello', 0, .1, 1),
          SpeechWord('world', .1, .2, 1),
        ],
      ),
    );
    final result = await tools.execute(
      DirectorCommand('', 'create_video', {'script': '', 'brief': ''}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], isTrue, reason: result.data.toString());
    final notes = result.data['synchronizationNotes'] as List;
    expect(notes.single['message'], contains('Direct appearance'));
    expect(notes.single['sceneId'], editor.state.project.scenes.last.id);
    expect(
      notes.single['graphicId'],
      editor.state.project.scenes.last.graphics.single.id,
    );
    final cues =
        editor.state.project.scenes.last.sourceJson[sceneSyncKey]['cues']
            as List;
    expect(cues.single['pinStart'], isFalse);
    expect(cues.single['pinDuration'], isFalse);
  });

  test('save and export invoke host without fabrication of successful file delivery', () async {
    await tools.execute(
      DirectorCommand('', 'save_project', {}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    final result = await tools.execute(
      DirectorCommand('', 'export_video', {}),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(saved, 1);
    expect(exported, 1);
    expect(result.data['fileDeliveryVerified'], isFalse);
    expect(editor.canUndo, isFalse);
  });
}
