import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_project_audio.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';

import 'reference_production_test.dart' show ProductionImages;
import 'reference_studio_test.dart' show FakeVectorizer, png;
import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'script_studio_test.dart' show MemoryStudioRepository, planJson;
import 'video_director_cubit_test.dart' show Sessions;
import 'video_director_tools_test.dart' show LinkedAi, settleEditor;

SceneAudioClip voice(
  String id,
  double start,
  double end, {
  double trim = 0,
  double volume = .7,
}) => SceneAudioClip(
  id: id,
  start: start,
  sourceDuration: 12,
  clip: AudioClip(
    name: '$id.m4a',
    data: base64Encode(utf8.encode(id)),
    trimStart: trim,
    trimEnd: trim + end,
    volume: volume,
    beforeLeveling: AudioClip(name: 'original-$id', data: 'cHJlc2VydmU='),
  ),
);

Map<String, dynamic> oneBoard(int words) => {
  'scenes': [
    {
      'title': 'شرح محلي Path',
      'prompt': 'A detailed local package and editor',
      'firstWord': 0,
      'lastWord': words - 1,
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late LinkedAi ai;
  late FakeSpeech speech;
  late ProjectDirectorTools tools;
  late ProductionImages images;
  late DirectorCubit director;
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'audio-project',
        music: const AudioClip(name: 'music.wav', data: 'bXVzaWM='),
        settings: const ProjectSettings(
          showBrand: false,
          transition: Transition.crossfade,
          transitionDuration: .5,
        ),
        scenes: [
          Scene(
            id: 'first',
            name: 'الأول',
            graphics: [Graphic(id: 'old-first', text: 'Existing', duration: 1)],
            holdDuration: 2,
            cameras: [CameraMove(start: 0, end: 6)],
            audioClips: [
              voice('second-clip', 4, 2, trim: 3),
              voice('first-clip', 1, 2, trim: 2),
            ],
            sourceJson: {'Owner': 'preserve'},
          ),
          Scene(
            id: 'keep',
            name: 'Keep',
            graphics: [Graphic(id: 'old-keep', text: 'Keep', duration: 1)],
            holdDuration: 1,
            audioClips: [voice('not-selected', 0, 2)],
          ),
          Scene(
            id: 'last',
            name: 'Last',
            graphics: [Graphic(id: 'old-last', text: 'Old', duration: 1)],
            holdDuration: 3,
            audioClips: [voice('last-audio', 0, 4, volume: .9)],
          ),
        ],
      ),
    );
    ai = LinkedAi();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'project-audio-test',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    await studio.load();
    images = ProductionImages(await png(const Color(0xff2874a6)));
    speech = FakeSpeech();
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: speech,
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      visualProduction: ReferenceProduction(
        planner: ai,
        images: images,
        vectorizer: FakeVectorizer(),
      ),
    );
    tools.setReferences([
      DirectorReference(DirectorImageRole.style, 'style.png', images.output),
    ]);
    director = DirectorCubit(
      projectId: 'audio-project',
      ai: ai,
      tools: tools,
      repository: Sessions(),
      model: () => studio.state.model,
      effort: () => studio.state.effort,
    );
    await director.load();
    await editor.rebuild();
    await settleEditor(editor);
  });
  tearDown(() async {
    await director.close();
    await settleEditor(editor);
    await studio.close();
    await images.close();
    await editor.close();
    art.dispose();
  });
  Future<void> attach() async {
    await director.loadProjectAudio();
    director.selectProjectAudio('keep', false);
    await director.attachProjectAudio();
    expect(director.state.error, isEmpty);
  }

  Future<Map<String, dynamic>> create({bool Function()? active}) async =>
      (await tools.execute(
        DirectorCommand('', 'create_video', {
          'script': '',
          'brief': 'Rich reference style',
        }),
        tools.captureVersion(),
        active ?? () => true,
        (_) {},
      )).data;

  test('selects timeline order and trimmed speech, replaces only selected drawings with exact audio/timing and one Undo', () async {
    final before = editor.state.project;
    final oldPlan = editor.state.plan!;
    final oldAudio = resolveAudioRegions(oldPlan)
        .map((r) => (r.clip, r.start, r.duration))
        .toList();
    await attach();
    expect(identical(editor.state.project, before), true);
    expect(editor.canUndo, false);
    expect(director.state.projectAudio, true);
    expect(director.state.audioChoices.map((s) => s.scene.id), [
      'first',
      'keep',
      'last',
    ]);
    expect(director.state.audioChoices.first.clips.map((c) => c.id), [
      'first-clip',
      'second-clip',
    ]);
    expect(
      director.state.audioChoices.first.clips.map((c) => c.clip.trimStart),
      [2, 3],
    );
    expect(speech.analyses, 3);
    expect((tools.context()['recording'] as Map)['source'], 'projectTimeline');
    expect(jsonEncode(tools.context()), isNot(contains('cHJlc2VydmU=')));
    ai.answers.addAll([oneBoard(4), oneBoard(4)]);
    final result = await create();
    expect(result['ok'], true, reason: result.toString());
    await settleEditor(editor);
    final after = editor.state.project;
    expect(after.scenes.map((s) => s.id), before.scenes.map((s) => s.id));
    expect(after.scenes[1], same(before.scenes[1]));
    expect(after.music, same(before.music));
    expect(after.scenes[0].graphics.any((g) => g.id == 'old-first'), false);
    expect(after.scenes[2].graphics.any((g) => g.id == 'old-last'), false);
    for (final index in [0, 2]) {
      expect(after.scenes[index].audioClips, before.scenes[index].audioClips);
      expect(after.scenes[index].cameras, before.scenes[index].cameras);
      expect(
        after.scenes[index].transitionOverride,
        before.scenes[index].transitionOverride,
      );
      expect(
        after.scenes[index].sourceJson[sceneSyncKey]['transcript']['words'],
        hasLength(4),
      );
    }
    expect(after.scenes.first.sourceJson['Owner'], 'preserve');
    final plan = editor.state.plan!;
    expect(plan.duration, oldPlan.duration);
    expect(
      plan.segments.map((s) => (s.contentStart, s.end)),
      oldPlan.segments.map((s) => (s.contentStart, s.end)),
    );
    expect(
      resolveAudioRegions(plan).map((r) => (r.clip, r.start, r.duration)),
      oldAudio,
    );
    expect(
      speech.analyses,
      3,
      reason:
          'Prepared multi-clip words must not be inferred again or duplicated',
    );
    expect(result['undoSteps'], 1);
    expect(DoodleProject.decode(after.encode()).toJson(), after.toJson());
    editor.undo();
    await settleEditor(editor);
    expect(editor.state.project, same(before));
    expect(editor.canUndo, false);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.toJson(), after.toJson());
    final repeated = await create();
    expect(repeated['ok'], false);
    expect(repeated['reason'], directorProjectAudioChanged);
    expect(images.calls, 2);
  });

  test('scene clipping follows audible preview and preserves muted/outside source placements', () {
    final source = Scene(
      id: 'clip',
      graphics: [],
      holdDuration: 5,
      audioClips: [
        voice('crossing', 2, 10, trim: 1),
        voice('outside', 8, 2),
        voice('muted', 0, 1, volume: 0),
      ],
    );
    final project = DoodleProject(scenes: [source]);
    final plan = ProjectPlan(project, [
      SceneSegment(ScenePlan(source, [], 5), 0, 0, Transition.none),
    ], 5);
    final choices = directorProjectAudioScenes(plan);
    expect(choices.single.clips, hasLength(1));
    expect(choices.single.clips.single.start, 2);
    expect(choices.single.clips.single.clip.trimEnd, 4);
    expect(
      choices.single.clips.single.clip.data,
      source.audioClips.first.clip.data,
    );
    expect(source.audioClips, hasLength(3));
  });

  test('stale selection and late transcription never replace an existing attachment or document', () async {
    await attach();
    final before = editor.state.project;
    final oldTranscript = director.state.transcript;
    await director.loadProjectAudio();
    speech.gate = Completer<void>();
    final pending = director.attachProjectAudio();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    editor.change(before.copyWith(title: 'Changed during transcription'));
    speech.gate!.complete();
    await pending;
    expect(director.state.transcript, oldTranscript);
    expect(director.state.error, directorProjectAudioChanged);
    expect(editor.state.project.title, 'Changed during transcription');
    final result = await create();
    expect(result['reason'], directorProjectAudioChanged);
    expect(images.calls, 0);
  });

  test('cancelled transcription and failed later board commit no partial replacements', () async {
    await attach();
    final before = editor.state.project;
    ai.answers.addAll([
      oneBoard(4),
      {'scenes': []},
    ]);
    final result = await create();
    expect(result['ok'], false);
    expect(editor.state.project, same(before));
    expect(editor.canUndo, false);
    expect(images.calls, 1);
    await director.loadProjectAudio();
    speech.gate = Completer<void>();
    final pending = director.attachProjectAudio();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await director.stop();
    speech.gate!.complete();
    await pending;
    expect(director.state.busy, false);
    expect(editor.state.project, same(before));
  });

  test('locked artwork rejects entire batch before generation', () async {
    final before = editor.state.project;
    editor.change(
      before.copyWith(
        scenes: [
          before.scenes.first.copyWith(
            graphics: [
              before.scenes.first.graphics.single.copyWith(locked: true),
            ],
          ),
          ...before.scenes.skip(1),
        ],
      ),
    );
    await settleEditor(editor);
    await attach();
    final result = await create();
    expect(result['ok'], false);
    expect(result['reason'], contains('locked or hidden'));
    expect(images.calls, 0);
  });

  test('project input also reuses explicit vector planning and removing it restores the external-input path', () async {
    await attach();
    final text = (tools.context()['recording'] as Map)['scenes'] as List;
    tools.setReferences([]);
    for (final source in text) {
      final plan = planJson();
      final scene = (plan['scenes'] as List).single as Map;
      scene['narration'] = source['transcript'];
      for (final element in scene['elements'] as List) {
        element['kind'] = 'text';
        element['text'] = 'Path محلي';
      }
      ai.answers.add(plan);
    }
    final before = editor.state.project;
    final result = await create();
    expect(result['ok'], true, reason: result.toString());
    await settleEditor(editor);
    expect(result['productionPipeline'], 'scriptStudio');
    expect(images.calls, 0);
    expect(editor.state.project.scenes[1], same(before.scenes[1]));
    director.removeRecording();
    expect(director.state.projectAudio, false);
    expect(tools.context()['recording'], null);
  });

  test('fixed-count Script Studio planning rejects a mismatched cached/new plan without changing default planning', () async {
    ai.answers.add(planJson(scenes: 2));
    await studio.plan('Back up files safely.', 'Direction');
    expect(studio.state.document.scenes, hasLength(2));
    final original = studio.state.document;
    ai.answers.add(planJson(scenes: 2));
    await studio.plan('Back up files safely.', 'Direction', sceneCount: 1);
    expect(
      studio.state.document.scenes.map((s) => s.id),
      original.scenes.map((s) => s.id),
    );
    expect(studio.state.message, isNotEmpty);
    ai.answers.add(planJson());
    await studio.plan('Back up files safely.', 'Direction', sceneCount: 1);
    expect(studio.state.document.scenes, hasLength(1));
    expect(ai.instructionHistory.last, contains('exactly 1'));
  });
}
