import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_recording.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';

import 'reference_production_test.dart' show ProductionImages, productionPlan;
import 'reference_studio_test.dart' show png, FakeVectorizer;
import 'script_studio_test.dart' show MemoryStudioRepository;
import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'video_director_tools_test.dart' show LinkedAi, settleEditor;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late LinkedAi ai;
  late ProjectDirectorTools tools;
  late ProductionImages images;
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        settings: const ProjectSettings(showBrand: false),
        scenes: [
          Scene(
            name: 'Keep original',
            graphics: [Graphic(text: 'Original text')],
          ),
        ],
      ),
    );
    ai = LinkedAi();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'visual-director-test',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    await studio.load();
    final bytes = await png(const Color(0xff2874a6));
    images = ProductionImages(bytes);
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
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
      DirectorReference(DirectorImageRole.style, 'Style', bytes),
    ]);
    tools.recording = DirectorRecording(
      const SceneAudioClip(
        id: 'source-recording',
        start: 0,
        sourceDuration: 8,
        clip: AudioClip(name: 'source.wav', data: 'YWJj', volume: .75),
      ),
      SpeechTranscript(
        engine: 'actual-word-contract',
        fingerprint: 'source',
        words: const [
          SpeechWord('ملف', 1, 1.4, 1),
          SpeechWord('المشروع', 2, 2.5, 1),
          SpeechWord('Git', 4, 4.4, 1),
          SpeechWord('repository', 5, 6, 1),
        ],
      ),
    );
  });
  tearDown(() async {
    await settleEditor(editor);
    await studio.close();
    await images.close();
    await editor.close();
    art.dispose();
  });
  Future<Map<String, dynamic>> create({bool Function()? active}) async =>
      (await tools.execute(
        DirectorCommand('', 'create_video', {
          'script': '',
          'brief': 'Full scene reference composition',
        }),
        tools.captureVersion(),
        active ?? () => true,
        (_) {},
      )).data;

  test('visual studio creation uses recorded word partitions and shared sync in one Undo', () async {
    ai.answers.add(productionPlan());
    final before = editor.state.project;
    final result = await create();
    expect(result['ok'], true, reason: result.toString());
    await settleEditor(editor);
    expect(result['productionPipeline'], 'referenceStudio');
    expect(result['synchronizedWithRecording'], true);
    expect(
      ai.prompts,
      hasLength(1),
      reason: 'No Script Studio plan/drawing pass',
    );
    expect(images.calls, 2);
    final after = editor.state.project;
    expect(after.scenes.first, before.scenes.first);
    final added = after.scenes.skip(1).toList();
    expect(added.map((s) => s.graphics.length), [2, 2]);
    expect(added.map((s) => s.audioClips.single.duration), [4, 4]);
    expect(added.map((s) => s.audioClips.single.clip.trimStart), [0, 4]);
    expect(added.map((s) => s.audioClips.single.clip.trimEnd), [4, 8]);
    for (final scene in added) {
      expect(scene.audioClips.single.clip.data, 'YWJj');
      expect(scene.audioClips.single.clip.volume, .75);
      expect(scene.sourceJson[sceneSyncKey]['transcript']['words'], isNotEmpty);
      final cues = (scene.sourceJson[sceneSyncKey]['cues'] as List).map(
        (v) => SyncCue.fromJson(Map<String, dynamic>.from(v)),
      );
      expect(cues.every((c) => c.end <= 4.001), true);
      expect(cues.every((c) => !c.pinStart && !c.pinDuration), true);
    }
    final segments = editor.state.plan!.segments.skip(1).toList();
    expect(segments.map((s) => s.plan.duration), [4, 4]);
    expect(segments[1].contentStart - segments[0].contentStart, 4);
    expect(DoodleProject.decode(after.encode()).toJson(), after.toJson());
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, before), true);
    expect(editor.canUndo, false);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.toJson(), after.toJson());
    final replay = await create();
    expect(replay['ok'], false);
    expect(replay['reason'], 'these_scenes_are_already_in_the_project');
    expect(images.calls, 2, reason: 'Replay must not spend image requests');
    expect(editor.state.project.toJson(), after.toJson());
  });

  test(
    'uncovered narration rejects before images or document mutation',
    () async {
      final plan = productionPlan();
      plan['scenes'][1]['lastWord'] = 2;
      ai.answers.add(plan);
      final before = editor.state.project;
      expect((await create())['ok'], false);
      expect(images.calls, 0);
      expect(identical(editor.state.project, before), true);
      expect(editor.canUndo, false);
    },
  );

  test(
    'intervening edits reject late full-scene output and retain the edit',
    () async {
      ai.answers.add(productionPlan());
      images.pending = Completer();
      final work = create();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      editor.change(editor.state.project.copyWith(title: 'Manual change'));
      final changed = editor.state.project;
      images.pending!.complete(await png(const Color(0xff2874a6)));
      expect((await work)['ok'], false);
      await settleEditor(editor);
      expect(identical(editor.state.project, changed), true);
      expect(editor.state.project.scenes, hasLength(1));
    },
  );
}
