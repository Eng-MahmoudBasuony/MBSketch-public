import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/element_exit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/domain/director_focus.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';

import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'script_studio_test.dart' show FakeStudioAi, MemoryStudioRepository;
import 'video_director_project_audio_test.dart' show voice;
import 'video_director_tools_test.dart' show settleEditor;
import 'video_director_cubit_test.dart' show Tools, Sessions, answer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final transcript = SpeechTranscript(
    words: [
      for (var i = 0; i < 12; i++)
        SpeechWord('كلمة $i', i.toDouble(), i + .8, 1),
    ],
    engine: 'fixture',
    fingerprint: 'source',
  );
  final graphic = Graphic(
    id: 'code',
    x: 500,
    y: 200,
    width: 220,
    height: 140,
    svg: '<svg width="100" height="100"><path d="M10 10L80 80"/></svg>',
    duration: 1,
  );
  final original = Scene(
    id: 'scene',
    graphics: [graphic],
    holdDuration: 11,
    audioClips: [voice('audio', 0, 12)],
    sourceJson: {'Owner': 'preserved'},
  );
  Map<String, dynamic> request() => {
    'ids': ['code'],
    'firstWord': 3,
    'lastWord': 7,
    'purpose': 'شرح العلاقة بين الإعداد والكود',
  };
  Scene focus(Scene scene, [Map<String, dynamic>? args]) => focusDirectorScene(
    scene: scene,
    canvas: const Size(960, 540),
    duration: 12,
    transcript: transcript,
    args: args ?? request(),
    availability: const {
      'code': (revealStart: 0, revealedAt: 1, visibleUntil: 12),
      'label': (revealStart: 0, revealedAt: 1, visibleUntil: 12),
    },
  );

  test('phrase focus holds, returns, preserves artwork/audio and reopens without a parallel playback plan', () {
    final next = focus(original);
    expect(next.graphics.single, same(original.graphics.single));
    expect(next.audioClips.single, same(original.audioClips.single));
    expect(next.holdDuration + next.cameras.last.end, 12);
    expect(next.sourceJson['Owner'], 'preserved');
    final camera = CameraTimeline(next.cameras);
    expect(camera.resolve(const Size(960, 540), 2).scale, 1);
    expect(camera.resolve(const Size(960, 540), 5).scale, 2);
    expect(camera.resolve(const Size(960, 540), 9).scale, 1);
    expect(camera.resolve(const Size(960, 540), 9).translate, Offset.zero);
    final reopened = DoodleProject.decode(
      DoodleProject(scenes: [next]).encode(),
    ).scenes.first;
    expect(identical(focus(reopened), reopened), true);
    final clear = focusDirectorScene(
      scene: reopened,
      canvas: const Size(960, 540),
      duration: 12,
      args: {'operation': 'clear'},
    );
    expect(clear.cameras, isEmpty);
    expect(clear.sourceJson.containsKey(directorFocusKey), false);
    expect(clear.graphics.single.id, 'code');
  });
  test(
    'groups retain all members and rotated normalized regions fit the viewport',
    () {
      final group = original.copyWith(
        graphics: [
          graphic.copyWith(groupId: 'g'),
          graphic.copyWith(
            id: 'label',
            groupId: 'g',
            x: 420,
            y: 175,
            width: 80,
            height: 40,
            duration: 0,
          ),
        ],
      );
      final next = focus(group);
      expect((next.sourceJson[directorFocusKey] as Map)['ids'], [
        'code',
        'label',
      ]);
      expect(next.graphics.map((g) => g.id), ['code', 'label']);
      final rotated = original.copyWith(
        graphics: [graphic.copyWith(rotation: math.pi / 6)],
      );
      final result = focus(rotated, {
        ...request(),
        'region': [.2, .2, .8, .8],
      });
      expect(result.cameras.first.toZoom, inInclusiveRange(1, 2));
      expect(result.cameras.last.toZoom, 1);
    },
  );
  test('invalid geometry, missing targets, fast/early windows and protected content reject', () {
    for (final args in [
      {
        ...request(),
        'ids': ['missing'],
      },
      {
        ...request(),
        'ids': ['code', 'code'],
      },
      {
        ...request(),
        'region': [-.1, 0, 1, 1],
      },
      {
        ...request(),
        'region': [0, 0, double.nan, 1],
      },
      {
        ...request(),
        'region': [0, 0, 0, 1],
      },
      {...request(), 'firstWord': 0},
      {...request(), 'lastWord': 3},
      {...request(), 'lastWord': 11},
    ]) {
      expect(() => focus(original, args), throwsFormatException);
    }
    for (final g in [
      graphic.copyWith(locked: true),
      graphic.copyWith(visible: false),
      graphic.copyWith(x: -30),
    ]) {
      expect(
        () => focus(original.copyWith(graphics: [g])),
        throwsFormatException,
      );
    }
  });
  test('manual or manually changed cameras reject refinement and clearing', () {
    final manual = original.copyWith(cameras: [CameraMove()]);
    expect(() => focus(manual), throwsFormatException);
    final next = focus(original);
    final changed = next.copyWith(
      cameras: [
        CameraMove(id: next.cameras.first.id),
        next.cameras.last,
      ],
    );
    expect(() => focus(changed), throwsFormatException);
    expect(() => focus(changed, {'operation': 'clear'}), throwsFormatException);
    expect(() => focus(next.copyWith(cameras: [])), throwsFormatException);
    expect(() => focus(next.copyWith(holdDuration: 8)), throwsFormatException);
    final refined = focus(next, {...request(), 'lastWord': 8});
    expect(refined.cameras.length, 2);
    expect(refined.cameras.map((c) => c.id), next.cameras.map((c) => c.id));
  });

  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late ProjectDirectorTools tools;
  late FakeSpeech speech;
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'project',
        scenes: [
          original,
          Scene(id: 'outside'),
        ],
        music: const AudioClip(name: 'music', data: 'bXVzaWM='),
      ),
    );
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: FakeStudioAi(),
      projectId: 'review',
      size: const Size(960, 540),
      artworks: art,
    );
    await studio.load();
    await editor.rebuild();
    await settleEditor(editor);
    speech = FakeSpeech();
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: speech,
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
    );
  });
  tearDown(() async {
    await settleEditor(editor);
    await studio.close();
    await editor.close();
    await art.dispose();
  });
  Future<Map<String, dynamic>> run(
    String action,
    Map<String, dynamic> args, {
    bool Function()? active,
  }) async => (await tools.execute(
    DirectorCommand('', action, args),
    tools.captureVersion(),
    active ?? () => true,
    (_) {},
  )).data;
  Future<Map<String, dynamic>> inspect() async {
    final result = await run('inspect_scene_timing', {'sceneId': 'scene'});
    expect(result['ok'], true, reason: '$result');
    await run('inspect_frame', {'time': 5});
    return result;
  }

  test('shared fade minimum and exit availability reject focus on incomplete or disappearing artwork', () async {
    Future<Scene> propose(
      Scene scene,
      ProjectSettings settings,
      SpeechTranscript words,
      int first,
      int last,
    ) async {
      final plan = await ScenePlan.build(scene, settings, art);
      return focusDirectorScene(
        scene: scene,
        canvas: settings.size,
        duration: plan.duration,
        args: {...request(), 'firstWord': first, 'lastWord': last},
        transcript: words,
        availability: {
          for (final g in plan.graphics)
            g.graphic.id: (
              revealStart: g.start,
              revealedAt: g.start + g.duration,
              visibleUntil: g.exit?.start ?? plan.duration,
            ),
        },
      );
    }

    final fade = original.copyWith(
      graphics: [graphic.copyWith(duration: 0)],
      holdDuration: 12,
    );
    final early = SpeechTranscript(
      words: const [
        SpeechWord('أول', .05, .25, 1),
        SpeechWord('جزء', 2, 2.5, 1),
        SpeechWord('أخير', 3, 3.8, 1),
      ],
      engine: 'fixture',
      fingerprint: 'fade',
    );
    await expectLater(
      propose(
        fade,
        const ProjectSettings(entrance: Entrance.fadeIn),
        early,
        0,
        2,
      ),
      throwsFormatException,
    );
    final exiting = original.copyWith(
      graphics: [
        ElementExitSettings.apply(
          graphic,
          const ElementExitSettings(hold: 4, duration: 1),
        ),
      ],
    );
    await expectLater(
      propose(exiting, const ProjectSettings(), transcript, 3, 7),
      throwsFormatException,
    );
    expect(
      (await propose(
        exiting,
        const ProjectSettings(),
        transcript,
        1,
        2,
      )).cameras.length,
      2,
    );
  });

  test('fresh speech plus visual inspection commits once; no-op, Undo/Redo and save preserve exact source', () async {
    final source = editor.state.project;
    final reading = await inspect();
    expect(identical(editor.state.project, source), true);
    final result = await run('focus_scene', {
      'sceneId': 'scene',
      'inspectionId': reading['inspectionId'],
      ...request(),
    });
    expect(result['ok'], true, reason: '$result');
    await settleEditor(editor);
    final next = editor.state.project;
    expect(next.scenes.last, same(source.scenes.last));
    expect(next.music, same(source.music));
    expect(editor.state.plan!.duration, 12);
    expect(DoodleProject.decode(next.encode()).encode(), next.encode());
    final repeat = await inspect();
    final repeated = await run('focus_scene', {
      'sceneId': 'scene',
      'inspectionId': repeat['inspectionId'],
      ...request(),
    });
    expect(repeated['changed'], false);
    expect(editor.state.project, same(next));
    editor.undo();
    await settleEditor(editor);
    expect(editor.state.project, same(source));
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.encode(), next.encode());
  });
  test(
    'uninspected, stale, cancelled and selection-scope commands cannot commit',
    () async {
      final source = editor.state.project;
      expect(
        (await run('focus_scene', {'sceneId': 'scene', ...request()}))['ok'],
        false,
      );
      final reading = await inspect();
      tools.setEditScope(DirectorEditScope.selection);
      expect(
        (await run('focus_scene', {
          'sceneId': 'scene',
          'inspectionId': reading['inspectionId'],
          ...request(),
        }))['ok'],
        false,
      );
      tools.setEditScope(DirectorEditScope.request);
      await tools.cancel();
      expect(
        (await run('focus_scene', {
          'sceneId': 'scene',
          'inspectionId': reading['inspectionId'],
          ...request(),
        }))['ok'],
        false,
      );
      expect(editor.state.project, same(source));
      final fresh = await inspect();
      editor.change(source.copyWith(title: 'Intervening edit'));
      await settleEditor(editor);
      expect(
        (await run('focus_scene', {
          'sceneId': 'scene',
          'inspectionId': fresh['inspectionId'],
          ...request(),
        }))['ok'],
        false,
      );
    },
  );
  test(
    'cancelled or stale speech inspection cannot authorize a later focus',
    () async {
      speech.gate = Completer<void>();
      var active = true;
      final result = run('inspect_scene_timing', {
        'sceneId': 'scene',
      }, active: () => active);
      while (speech.analyses == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      active = false;
      speech.gate!.complete();
      expect((await result)['ok'], false);
      expect(
        (await run('focus_scene', {'sceneId': 'scene', ...request()}))['ok'],
        false,
      );
    },
  );
  test(
    'discussion permits timing inspection and rejects focus mutation',
    () async {
      final ai = FakeStudioAi()
        ..answers.addAll([
          answer('inspect_scene_timing'),
          answer('focus_scene'),
          answer('finish'),
        ]);
      final host = Tools();
      final director = DirectorCubit(
        projectId: 'project',
        ai: ai,
        tools: host,
        repository: Sessions(),
        model: () => 'model',
        effort: () => 'medium',
      );
      await director.load();
      await director.send('Review timing');
      expect(host.actions, ['inspect_scene_timing']);
      expect(
        jsonEncode(director.state.session.toJson()),
        contains('discussion_mode_is_read_only'),
      );
      await director.close();
    },
  );
}
