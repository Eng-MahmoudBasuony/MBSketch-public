import 'dart:async';
import 'dart:convert';

import 'profile_visual_review_fixture.dart';

import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/domain/project_design_profiles.dart';
import 'package:mbsketch/features/design_profiles/data/default_design_profile.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/core/generation/domain/studio_design.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/video_director/domain/production/director_board_correction.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_production.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/domain/production/director_artwork_revision.dart';
import 'package:mbsketch/features/video_director/domain/contracts/director_tools.dart';
import 'package:mbsketch/features/video_director/data/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_session.dart';
import 'package:mbsketch/features/video_director/domain/director_visual_production.dart';

import 'design_profiles_test.dart' show profile, profilePng;
import 'reference_production_test.dart' show ProductionImages, productionPlan;
import 'reference_studio_test.dart' show png, FakeVectorizer;
import 'script_studio_test.dart'
    show MemoryStudioRepository, FakeStudioAi, planJson;
import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'video_director_tools_test.dart' show LinkedAi, settleEditor;
import 'video_director_cubit_test.dart' show Sessions, Tools, answer;
import 'video_director_automatic_test.dart'
    show story, Backup, PreparationMemory;
import 'video_director_project_audio_test.dart' show voice;

/// Protocol fixtures only: these tests establish transport and preservation,
/// never the subjective visual quality of a generated board.
class ProfileDirectorAi extends LinkedAi implements ReferenceStudioAi {
  final finalProfileSets = <List<Uint8List>>[];
  final sets = <List<Uint8List>>[];
  final efforts = <String>[];
  final payloads = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) async {
    if (schema['properties'] is Map &&
        (schema['properties'] as Map).containsKey('referenceRoles')) {
      final payload = jsonDecode(prompt) as Map;
      return Future.value(
        passingProfileReview(
          (payload['styleReferencesInOrder'] as List).length,
        ),
      );
    }
    sets.add(images);
    efforts.add(effort);
    payloads.add(jsonDecode(prompt));
    final request = (jsonDecode(prompt) as Map)['request'];
    if (request is Map &&
        (request.containsKey('units') || request.containsKey('elements'))) {
      final result = await generateVisual(
        instructions: instructions,
        prompt: jsonEncode(request),
        schema: schema,
        model: model,
        image: images.last,
      );
      if ((schema['properties'] as Map).containsKey('profileReview')) {
        finalProfileSets.add(images);
        result['profileReview'] = passingProfileReview(
          ((jsonDecode(prompt) as Map)['styleReferencesInOrder'] as List)
              .length,
        );
      }
      return result;
    }
    return generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      effort: effort,
    );
  }
}

class ProfileDirectorImages extends ProductionImages
    implements MultiReferenceImageAi {
  ProfileDirectorImages(super.output);
  final sets = <List<Uint8List>>[];
  final targets = <Uint8List?>[];
  @override
  Future<Uint8List> generateReferences({
    required String model,
    required String prompt,
    required List<Uint8List> references,
    Uint8List? target,
  }) {
    sets.add(references);
    targets.add(target);
    return generate(
      model: model,
      prompt: prompt,
      reference: references.first,
      target: target,
    );
  }
}

class ProfileHost extends Tools
    implements DirectorDesignProfileTools, DirectorReferenceTools {
  DesignProfile? profile;
  List<DirectorReference> references = [];
  @override
  void setDesignProfile(DesignProfile? value) => profile = value;
  @override
  void setReferences(List<DirectorReference> value) => references = value;
  @override
  void setEditScope(DirectorEditScope scope) {}
  @override
  Future<Uint8List> currentSceneImage() async => profilePng();
}

class GatedSessions extends Sessions {
  final gate = Completer<void>();
  bool writing = false;
  @override
  Future<void> write(DirectorSession next) async {
    writing = true;
    await gate.future;
    return super.write(next);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late ProfileDirectorAi ai;
  late ProfileDirectorImages images;
  late ProjectDirectorTools host;
  late DesignProfile preset;

  test('legacy conversation JSON stays unchanged; profile snapshot survives append, clear and reopen', () {
    final legacy = DirectorSession(
      projectId: 'p',
      messages: [DirectorMessage('user', 'Keep كلام')],
    );
    final json = legacy.toJson();
    expect(json.containsKey('designProfile'), false);
    expect(DirectorSession.fromJson(json).toJson(), json);
    final selected = legacy.withProfile(profile());
    final restored = DirectorSession.fromJson(
      jsonDecode(
        jsonEncode(
          selected.append(DirectorMessage('assistant', 'Reply')).toJson(),
        ),
      ),
    );
    expect(restored.profile!.toJson(), profile().toJson());
    expect(restored.messages.first.toJson(), legacy.messages.first.toJson());
    expect(
      restored.withProfile(null).toJson().containsKey('designProfile'),
      false,
    );
  });
  test('selection persists only after successful write, rejects busy changes, close awaits pending persistence', () async {
    final store = GatedSessions();
    final host = ProfileHost();
    final ai = FakeStudioAi();
    final director = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: host,
      repository: store,
      model: () => 'test',
      effort: () => 'high',
    );
    await director.load();
    final setting = director.setProfile(profile());
    await Future<void>.delayed(Duration.zero);
    expect(store.writing, true);
    expect(director.state.busy, true);
    await director.setProfile(null);
    expect(host.profile, isNull);
    expect(director.state.session.profile, isNull);
    var closed = false;
    final closing = director.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, false);
    store.gate.complete();
    await setting;
    await closing;
    expect(closed, true);
    expect(ai.prompts, isEmpty);
  });
  test('save failure retains prior selection and can retry; restored profile reaches host', () async {
    final store = Sessions();
    final host = ProfileHost();
    final ai = FakeStudioAi();
    DirectorCubit create() => DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: host,
      repository: store,
      model: () => 'test',
      effort: () => 'high',
    );
    var director = create();
    await director.load();
    await director.setProfile(profile());
    store.fail = true;
    await director.setProfile(null);
    expect(director.state.session.profile!.name, 'Profile');
    expect(host.profile!.name, 'Profile');
    expect(director.state.error, isNotEmpty);
    store.fail = false;
    await director.setProfile(null);
    expect(host.profile, isNull);
    expect(store.session!.profile, isNull);
    await director.setProfile(profile());
    await director.close();
    host.profile = null;
    director = create();
    await director.load();
    expect(host.profile!.toJson(), profile().toJson());
    await director.close();
  });
  test('Default sends all four separate style images before target context and preserves reasoning effort', () async {
    final preset = await loadDefaultDesignProfile();
    final ai = ProfileDirectorAi()..answers.add(answer('finish'));
    final host = ProfileHost();
    final store = Sessions();
    final director = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: host,
      repository: store,
      model: () => 'test',
      effort: () => 'high',
    );
    await director.load();
    await director.attachImage(
      DirectorImageRole.style,
      'Single style',
      await png(const Color(0xff123456)),
    );
    await director.attachImage(
      DirectorImageRole.target,
      'Target',
      await png(const Color(0xff654321)),
    );
    await director.setProfile(preset);
    expect(director.state.references.map((r) => r.role), [
      DirectorImageRole.target,
    ]);
    await director.send('Discuss only ناقش');
    expect(ai.sets.single.length, 5);
    for (var i = 0; i < 4; i++) {
      expect(ai.sets.single[i], preset.references[i].png);
    }
    expect(ai.efforts.single, 'high');
    expect(host.calls, 0);
    expect(ai.payloads.single['request']['designProfile']['name'], 'Default');
    expect(store.session!.profile!.references.length, 4);
    await director.attachImage(
      DirectorImageRole.style,
      'Replacement',
      await png(const Color(0xff123456)),
    );
    expect(director.state.session.profile, isNull);
    expect(host.profile, isNull);
    expect(store.session!.profile, isNull);
    expect(director.state.references.map((r) => r.role), [
      DirectorImageRole.target,
      DirectorImageRole.style,
    ]);
    await director.close();
  });
  test('embedded font payloads remain in the saved snapshot and never enter director AI prompts', () async {
    final data = base64Encode(utf8.encode('PRIVATE FONT PAYLOAD'));
    final p = profile().copyWith(
      design: const StudioDesign().copyWith(
        titleFont: StudioTextFont(name: 'Private font', data: data),
        titleLanguages: TextLanguageFonts(
          enabled: true,
          arabic: StudioTextFont(name: 'Private Arabic', data: data),
        ),
      ),
    );
    final ai = ProfileDirectorAi()..answers.add(answer('finish'));
    final store = Sessions();
    final director = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: ProfileHost(),
      repository: store,
      model: () => 'test',
      effort: () => 'high',
    );
    await director.load();
    await director.setProfile(p);
    await director.send('Discuss only');
    expect(store.session!.profile!.design.titleFont.data, data);
    expect(store.session!.profile!.design.titleLanguages.arabic.data, data);
    expect(ai.prompts.single, isNot(contains(data)));
    expect(ai.prompts.single, isNot(contains('Private font')));
    expect(ai.prompts.single, isNot(contains('Private Arabic')));
    expect(ai.payloads.single['request']['designProfile']['design'], {
      'style': classicStudioStyle,
    });
    await director.close();
  });
  test(
    'unsupported vision fails before inference and keeps saved selection',
    () async {
      final ai = FakeStudioAi();
      final director = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: ProfileHost(),
        repository: Sessions(),
        model: () => 'test',
        effort: () => 'high',
      );
      await director.load();
      await director.setProfile(profile());
      await director.send('Discuss');
      expect(ai.prompts, isEmpty);
      expect(
        director.state.error,
        contains('cannot send multiple reference images'),
      );
      expect(director.state.session.profile, isNotNull);
      await director.close();
    },
  );
  test('production identity retains legacy digest while additional refs, order, notes and typography invalidate reuse', () {
    final input = <String, Object?>{
      'script': 'One',
      'direction': 'Ink',
      'recording': 'r',
      'reference': profilePng(),
    };
    final old = directorVisualProductionIdentity(input);
    expect(
      directorVisualProductionIdentity({...input, 'designProfile': null}),
      old,
    );
    final p = profile();
    final selected = directorVisualProductionIdentity({
      ...input,
      'designProfile': p.toJson(),
    });
    expect(selected, isNot(old));
    final full = directorVisualProductionIdentity({
      ...input,
      'designProfile': preset.toJson(),
    });
    expect(
      directorVisualProductionIdentity({
        ...input,
        'designProfile': preset
            .copyWith(references: preset.references.reversed)
            .toJson(),
      }),
      isNot(full),
    );
    expect(
      directorVisualProductionIdentity({
        ...input,
        'designProfile': preset
            .copyWith(design: preset.design.copyWith(style: classicStudioStyle))
            .toJson(),
      }),
      isNot(full),
    );

    expect(
      directorVisualProductionIdentity({
        ...input,
        'designProfile': p.copyWith(direction: 'Pencil').toJson(),
      }),
      isNot(selected),
    );
    expect(
      directorVisualProductionIdentity({
        ...input,
        'designProfile': p
            .copyWith(references: [p.references.single.withNote('Different')])
            .toJson(),
      }),
      isNot(selected),
    );
  });

  setUp(() async {
    preset = await loadDefaultDesignProfile();
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        settings: const ProjectSettings(showBrand: false),
        sourceJson: {'UnknownProject': 'keep'},
        scenes: [
          Scene(
            id: 'manual',
            name: 'Keep',
            graphics: [Graphic(text: 'يدوي Manual', duration: 2, x: 31)],
            sourceJson: {'UnknownScene': 'keep'},
            audioClips: [voice('manual', 0, 4)],
          ),
        ],
      ),
    );
    await editor.rebuild();
    ai = ProfileDirectorAi();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'p:director',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    await studio.load();
    images = ProfileDirectorImages(await png(const Color(0xff2874a6)));
    host = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      backups: Backup(),
      visualProduction: ReferenceProduction(
        planner: ai,
        images: images,
        vectorizer: FakeVectorizer(),
      ),
    );
  });
  tearDown(() async {
    await settleEditor(editor);
    await studio.close();
    await editor.close();
    await art.dispose();
    await images.close();
  });
  for (final useProjectAudio in [false, true]) {
    final operation = useProjectAudio ? 'replace drawings' : 'create video';
    test(
      '$operation skips planning when profile preparation becomes stale',
      () async {
        final before = editor.state.project;
        host.setDesignProfile(preset);
        if (useProjectAudio) {
          await host.projectAudio(() => true);
          await host.attachProjectAudio({'manual'}, () => true);
        }
        expect(studio.state.document.profile, isNull);
        final result = await host.execute(
          DirectorCommand('', 'create_video', {
            'script': useProjectAudio ? '' : 'A new vector plan',
            'brief': '',
            'artworkMode': 'vector',
          }),
          host.captureVersion(),
          // Invalidate at the profile write boundary without relying on timers.
          () => studio.state.document.profile == null,
          (_) {},
        );
        expect(studio.state.document.profile, isNotNull);
        expect(result.data['reason'], 'stale_project');
        expect(ai.prompts, isEmpty);
        expect(ai.sets, isEmpty);
        expect(editor.state.project, same(before));
        expect(editor.canUndo, isFalse);
      },
    );
  }
  test('clearing a reopened director profile removes the saved vector draft reference context before the next plan', () async {
    // The director and its dedicated Studio draft survive independently.
    // This fresh host has no in-memory record of applying the restored profile.
    const manualDesign = StudioDesign(
      style: sketchStudioStyle,
      bodyFont: StudioTextFont(name: 'Inter'),
    );
    await studio.setDesign(manualDesign);
    await studio.setProfile(preset);
    final before = editor.state.project;
    host.setDesignProfile(null);
    final proposal = planJson(scenes: 1);
    for (final scene in proposal['scenes'] as List) {
      for (final element in (scene as Map)['elements'] as List) {
        element['kind'] = 'text';
        element['text'] = 'Fresh native text';
      }
    }
    ai.answers.add(proposal);
    final result = await host.execute(
      DirectorCommand('', 'create_video', {
        'script': 'A new vector plan',
        'brief': '',
        'artworkMode': 'vector',
      }),
      host.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], true, reason: '${result.data}');
    expect(studio.state.document.profile, isNull);
    expect(studio.state.document.design.toJson(), manualDesign.toJson());
    expect(
      ai.sets,
      isEmpty,
      reason: 'A cleared profile must not send its previous references.',
    );
    await settleEditor(editor);
    expect(editor.state.project.scenes.first, before.scenes.first);
    expect(
      sceneDesignProfile(
        editor.state.project,
        editor.state.project.scenes.last,
      ),
      isNull,
    );
  });
  test('new video uses all Default refs with portable snapshot, keeps manual scene and audio, and one Undo/Redo', () async {
    final original = editor.state.project;
    host.setDesignProfile(preset);
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
    ai.answers.add(productionPlan());
    final result = await host.execute(
      DirectorCommand('', 'create_video', {
        'script': 'ملف المشروع Git repository',
        'brief': 'Fresh content',
      }),
      host.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], true, reason: '${result.data}');
    await settleEditor(editor);
    final after = editor.state.project;
    expect(after.scenes.first, original.scenes.first);
    expect(after.sourceJson['UnknownProject'], 'keep');
    expect(images.sets.length, 2);
    for (final set in [...ai.sets, ...images.sets]) {
      expect(set, preset.references.map((r) => r.png).toList());
    }
    expect((after.sourceJson[projectDesignProfilesKey] as Map).length, 1);
    for (final scene in after.scenes.skip(1)) {
      expect(sceneDesignProfile(after, scene)!.toJson(), preset.toJson());
    }
    final saved = DoodleProject.decode(after.encode());
    expect(
      sceneDesignProfile(saved, saved.scenes.last)!.toJson(),
      preset.toJson(),
    );
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, original), true);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.toJson(), after.toJson());
    host.setDesignProfile(preset.copyWith(direction: 'Future style only'));
    expect(editor.state.project.toJson(), after.toJson());
  });
  test('selected project narration uses all refs while preserving scene identity and unselected manual data', () async {
    final outside = Scene(
      id: 'outside',
      graphics: [Graphic(text: 'Keep outside')],
    );
    editor.change(
      editor.state.project.copyWith(
        scenes: [...editor.state.project.scenes, outside],
      ),
    );
    await settleEditor(editor);
    final before = editor.state.project;
    host.setDesignProfile(preset);
    await host.projectAudio(() => true);
    await host.attachProjectAudio({'manual'}, () => true);
    // FakeSpeech supplies three words for this fixture. The real production
    // validates every word partition before any image request.
    final command = DirectorCommand('', 'create_video', {
      'script': '',
      'brief': 'One board',
    });
    final words = (await host.attachProjectAudio({
      'manual',
    }, () => true)).single.transcript.words;
    ai.answers.add({
      'scenes': [
        {
          'title': 'لوحة',
          'prompt': 'One real subject',
          'firstWord': 0,
          'lastWord': words.length - 1,
        },
      ],
    });
    final result = await host.execute(
      command,
      host.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], true, reason: '${result.data}');
    await settleEditor(editor);
    expect(editor.state.project.scenes.last, outside);
    expect(editor.state.project.scenes.first.id, before.scenes.first.id);
    expect(
      editor.state.project.scenes.first.audioClips,
      before.scenes.first.audioClips,
    );
    expect(images.sets.single.length, 4);
    expect(
      sceneDesignProfile(
        editor.state.project,
        editor.state.project.scenes.first,
      )!.references.length,
      4,
    );
  });
  test('automatic storyboard and board generation receive complete profile and checkpoint matches exact style', () async {
    final cache = PreparationMemory();
    host = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      backups: Backup(),
      preparations: cache,
      visualProduction: ReferenceProduction(
        planner: ai,
        images: images,
        vectorizer: FakeVectorizer(),
      ),
    );
    final before = editor.state.project;
    host.setDesignProfile(preset);
    await host.projectAudio(() => true);
    await host.attachProjectAudio({'manual'}, () => true);
    ai.answers.add(story());
    final result = await host.execute(
      DirectorCommand('', 'direct_video', {'brief': 'Complete lesson'}),
      host.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], true, reason: '${result.data}');
    await settleEditor(editor);
    expect(ai.sets.first, preset.references.map((r) => r.png).toList());
    expect(images.sets, hasLength(2));
    expect(ai.finalProfileSets, hasLength(2));
    for (final context in ai.finalProfileSets) {
      expect(context.length, 5);
      expect(
        context.take(4).toList(),
        preset.references.map((r) => r.png).toList(),
      );
    }

    expect(
      cache.saved!.boards.every((b) => b.profile!.references.length == 4),
      true,
    );
    for (final scene in editor.state.project.scenes) {
      expect(
        sceneDesignProfile(editor.state.project, scene)!.references.length,
        4,
      );
    }
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, before), true);
    final calls = images.sets.length;
    // Exact snapshot reuses prepared source; changing a secondary reference
    // note invalidates the checkpoint even though first PNG remains unchanged.
    ai.answers.add(story());
    host.setDesignProfile(
      preset.copyWith(
        references: [
          preset.references.first,
          preset.references[1].withNote('New line treatment'),
          ...preset.references.skip(2),
        ],
      ),
    );
    await host.projectAudio(() => true);
    await host.attachProjectAudio({'manual'}, () => true);
    final changed = await host.execute(
      DirectorCommand('', 'direct_video', {'brief': 'Complete lesson'}),
      host.captureVersion(),
      () => true,
      (_) {},
    );
    expect(changed.data['ok'], true, reason: '${changed.data}');
    expect(images.sets.length, calls + 2);
  });
  test('corrective generation retains frozen board profile and sends all style images before original target', () async {
    final original = await png(const Color(0xff654321));
    final board = ReferenceBoard(
      id: 'correction',
      title: 'Keep title',
      prompt: 'Keep prompt',
      sourceScript: 'One subject',
      narration: 'One subject',
      profile: preset,
      approved: true,
      image: base64Encode(original),
    );
    final correction = await DirectorBoardCorrection(host.visualProduction!)
        .revise(
          board: board,
          issues: ['Fix the subject'],
          reference: preset.references.first.png,
          canvas: editor.state.project.settings.size,
          model: 'test',
          direction: 'Style only',
          providedSourceMaterial: '',
          active: () => true,
          progress: (_) {},
        );
    expect(correction.board.profile!.toJson(), preset.toJson());
    expect(images.sets.single, preset.references.map((r) => r.png).toList());
    expect(images.targets.single, original);
    expect(board.image, base64Encode(original));
    expect(editor.canUndo, false);
  });
  test('intervening manual change rejects late multi-reference production and does not pack a stale snapshot', () async {
    host.setDesignProfile(preset);
    ai.answers.add(productionPlan());
    images.pending = Completer<Uint8List>();
    images.generationStarted = Completer<void>();
    final work = host.execute(
      DirectorCommand('', 'create_video', {
        'script': 'ملف المشروع Git repository',
        'brief': 'Fresh content',
      }),
      host.captureVersion(),
      () => true,
      (_) {},
    );
    await images.generationStarted!.future;
    editor.change(
      editor.state.project.copyWith(title: 'Manual edit أثناء الانتظار'),
    );
    final changed = editor.state.project;
    images.pending!.complete(images.output);
    final result = await work;
    expect(result.data['ok'], false);
    await settleEditor(editor);
    expect(identical(editor.state.project, changed), true);
    expect(editor.state.project.scenes, hasLength(1));
    expect(
      editor.state.project.sourceJson.containsKey(projectDesignProfilesKey),
      false,
    );
  });
  test('subject revision uses all references and an independent final target without changing placement or timing', () async {
    final g = Graphic(
      name: 'Subject',
      svg: '<svg width="100" height="100"><path d="M10 10 L80 80" stroke="#222222" fill="none"/></svg>',
      x: 31,
      y: 27,
      width: 100,
      height: 100,
      duration: 3,
      delay: .5,
      sourceJson: {'Manual': true},
    );
    final result = await DirectorArtworkRevision(ai, art, images: images)
        .revise(
          g,
          instruction: 'Style only',
          model: 'test',
          effort: 'high',
          style: 'classic',
          reference: DirectorReference(
            DirectorImageRole.style,
            preset.name,
            preset.references.first.png,
          ),
          profile: preset,
        );
    expect(images.sets.single, preset.references.map((r) => r.png).toList());
    expect(images.targets.single, isNotNull);
    expect(result.x, g.x);
    expect(result.y, g.y);
    expect(result.duration, g.duration);
    expect(result.delay, g.delay);
    expect(result.id, g.id);
    expect(result.sourceJson['Manual'], true);
  });
}
