import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/audio_file_reader.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_dialog.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';

import '../test/scene_sync_cubit_test.dart' show FakeSpeech;
import '../test/script_studio_test.dart'
    show FakeStudioAi, MemoryStudioRepository, planJson, drawingJson;
import '../test/video_director_cubit_test.dart' show Sessions, answer;

/// Real macOS renderer/codec/UI review with deterministic agent replies. A
/// separate opt-in test checks live Codex; these two types of evidence differ.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native director creates, reviews, edits, saves/reopens and encodes actual MP4',
    (tester) async {
      final output = await Directory.systemTemp.createTemp(
        'mbsketch-director-native-',
      );
      final art = ArtworkStore(), audio = AudioPlayback();
      final editor = EditorCubit(
        art,
        project: DoodleProject(
          settings: const ProjectSettings(
            showBrand: false,
            videoWidth: 640,
            videoHeight: 360,
          ),
          scenes: [Scene()],
        ),
      );
      final source = editor.state.project;
      final ai = FakeStudioAi();
      final studio = StudioCubit(
        repository: MemoryStudioRepository(),
        ai: ai,
        projectId: '${source.id}:native-director',
        size: source.settings.size,
        artworks: art,
      );
      final tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: FakeSpeech(),
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
      );
      final director = DirectorCubit(
        projectId: source.id,
        ai: ai,
        tools: tools,
        repository: Sessions(),
        model: () => studio.state.model,
        effort: () => studio.state.effort,
      );
      try {
        await art.loadHands();
        await studio.load();
        await director.load();
        director.setIntent(DirectorIntent.produce);
        await editor.rebuild();
        final plan = planJson();
        ai.answers.addAll([
          answer(
            'create_video',
            args: {'script': 'Back up files safely.', 'brief': ''},
          ),
          plan,
          drawingJson(),
          answer('finish'),
        ]);
        await director.send('Create this short educational video.');
        expect(director.state.error, isEmpty);
        expect(editor.state.project.scenes.length, 2);
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        final generatedScene = editor.state.project.scenes.last;
        final graphic = generatedScene.graphics.single;
        ai.answers.addAll([
          answer(
            'edit_scene',
            args: {
              'sceneId': generatedScene.id,
              'edits': [
                {
                  'graphicId': graphic.id,
                  'property': 'x',
                  'value': graphic.x + 10,
                },
              ],
            },
          ),
          answer('finish'),
        ]);
        await director.send('Move the drawing slightly to the right.');
        expect(
          editor.state.project.scenes.last.graphics.single.x,
          graphic.x + 10,
        );
        expect(editor.state.project.scenes.last.graphics.single.id, graphic.id);
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        final prepared = editor.state.plan!;
        for (final fraction in [.15, .5, 1.0]) {
          final image = await DoodleRenderer(art)
              .frame(prepared, prepared.duration * fraction);
          try {
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('${output.path}/frame-$fraction.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        }
        final json = editor.state.project.encode();
        await File('${output.path}/project.mbsketch').writeAsString(json);
        expect(
          DoodleProject.decode(json).scenes.last.graphics.single.svg,
          isNotEmpty,
        );
        final mp4 = await ExportService().mp4(
          prepared,
          DoodleRenderer(art),
          (_) {},
        );
        expect(mp4.length, greaterThan(100));
        await File('${output.path}/video.mp4').writeAsBytes(mp4);
        editor.undo();
        expect(editor.state.project.scenes.last.graphics.single.x, graphic.x);
        editor.undo();
        expect(identical(editor.state.project, source), isTrue);
        editor.redo();
        editor.redo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        final capture = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: capture,
              child: VideoDirectorDialog(
                director: director,
                studio: studio,
                editor: editor,
                picker: FilePickerMemory(),
                audio: audio,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('director-input')), findsOneWidget);
        final boundary =
            capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final screenshot = await boundary.toImage();
        try {
          final bytes = await screenshot.toByteData(
            format: ui.ImageByteFormat.png,
          );
          await File('${output.path}/director-ui.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
        } finally {
          screenshot.dispose();
        }
        await File('${output.path}/validation.json').writeAsString(
          jsonEncode({
            'nativeRenderer': true,
            'nativeMp4': true,
            'agent': 'deterministic_fake',
            'liveCodex': false,
            'speechListeningVerified': false,
            'projectScenes': editor.state.project.scenes.length,
            'duration': prepared.duration,
            'mp4Bytes': mp4.length,
          }),
        );
        // Prints only an owned QA output path, never account data or credentials.
        debugPrint('DIRECTOR_NATIVE_OUTPUT=${output.path}');
        await tester.pumpWidget(const SizedBox());
      } finally {
        await director.close();
        await audio.dispose();
        await studio.close();
        await editor.close();
        await art.dispose();
      }
    },
  );

  if (const bool.fromEnvironment('DIRECTOR_LIVE_PRODUCTION')) {
    testWidgets(
      'live Codex produces and visually reviews an editable Arabic video',
      (tester) async {
        final output = await Directory.systemTemp.createTemp(
          'mbsketch-director-live-',
        );
        final art = ArtworkStore();
        final editor = EditorCubit(
          art,
          project: DoodleProject(
            settings: const ProjectSettings(
              showBrand: false,
              videoWidth: 640,
              videoHeight: 360,
            ),
            scenes: [Scene()],
          ),
        );
        final ai = await createStudioAi();
        final studio = StudioCubit(
          repository: MemoryStudioRepository(),
          ai: ai,
          projectId: '${editor.state.project.id}:live-director',
          size: editor.state.project.settings.size,
          artworks: art,
        );
        final tools = ProjectDirectorTools(
          editor: editor,
          studio: studio,
          speech: FakeSpeech(),
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
        );
        final director = DirectorCubit(
          projectId: editor.state.project.id,
          ai: ai,
          tools: tools,
          repository: Sessions(),
          model: () => studio.state.model,
          effort: () => studio.state.effort,
        );
        try {
          await studio.load();
          if (studio.state.connecting) {
            await studio.stream.firstWhere((state) => !state.connecting);
          }
          expect(
            studio.state.connection.signedIn,
            isTrue,
            reason: studio.state.message,
          );
          if (studio.state.connection.efforts[studio.state.model]?.contains(
                'low',
              ) ??
              false) {
            studio.selectEffort('low');
          }
          await director.load();
          director.setIntent(DirectorIntent.produce);
          await art.loadHands();
          await editor.rebuild();
          await director.send(
            'نفّذ الآن فيديو رسم تعليمي من مشهد واحد فقط، بدون ملف صوت، بالاسكريبت التالي حرفيًا: تستقبل الألواح الشمسية ضوء الشمس وتحوله إلى كهرباء تستخدمها الأجهزة. استخدم رسمًا واضحًا للوح شمسي وشمس، وعنوانًا عربيًا قصيرًا ونصوصًا قليلة. أنشئ المشاهد كاملة، ثم افحص فريمًا في منتصف الرسم وفريمًا نهائيًا وعدّل أي مشكلة ظاهرة. لا تحفظ ولا تفتح التصدير؛ المطلوب إنشاء ومراجعة داخل هذا المشروع فقط.',
          );
          expect(
            director.state.error,
            isEmpty,
            reason: director.state.session.messages.last.text,
          );
          expect(
            editor.state.project.scenes.length,
            greaterThan(1),
            reason: director.state.session.messages.last.text,
          );
          if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
          final plan = editor.state.plan!;
          expect(plan.duration, greaterThan(0));
          final results = director.state.session.messages
              .where((m) => m.role == 'tool')
              .map((m) => jsonDecode(m.text) as Map)
              .where(
                (m) =>
                    m['action'] == 'inspect_frame' &&
                    (m['result'] as Map?)?['ok'] == true,
              )
              .toList();
          expect(
            results.length,
            greaterThanOrEqualTo(2),
            reason: 'Real model must inspect intermediate and final frames.',
          );
          await File('${output.path}/project.mbsketch')
              .writeAsString(editor.state.project.encode());
          await File('${output.path}/conversation.json')
              .writeAsString(jsonEncode(director.state.session.toJson()));
          for (final fraction in [.25, .5, 1.0]) {
            final image = await DoodleRenderer(art)
                .frame(plan, plan.duration * fraction);
            try {
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await File('${output.path}/frame-$fraction.png')
                  .writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          }
          final mp4 = await ExportService().mp4(
            plan,
            DoodleRenderer(art),
            (_) {},
          );
          await File('${output.path}/video.mp4').writeAsBytes(mp4);
          await File('${output.path}/validation.json').writeAsString(
            jsonEncode({
              'liveCodexProduction': true,
              'visualReviewFrames': results.length,
              'duration': plan.duration,
              'mp4Bytes': mp4.length,
              'speechListeningVerified': false,
              'projectReopen':
                  DoodleProject.decode(editor.state.project.encode())
                      .scenes
                      .length ==
                  editor.state.project.scenes.length,
            }),
          );
          debugPrint('DIRECTOR_LIVE_OUTPUT=${output.path}');
        } finally {
          await director.close();
          await studio.close();
          await editor.close();
          await art.dispose();
        }
      },
      timeout: const Timeout(Duration(minutes: 15)),
    );
  }

  if (const bool.fromEnvironment('DIRECTOR_LIVE_AUDIO')) {
    testWidgets(
      'live recording transcription, scene generation and native audio export',
      (tester) async {
        final output = await Directory.systemTemp.createTemp(
          'mbsketch-director-audio-',
        );
        final art = ArtworkStore();
        final editor = EditorCubit(
          art,
          project: DoodleProject(
            settings: const ProjectSettings(
              showBrand: false,
              videoWidth: 640,
              videoHeight: 360,
            ),
            scenes: [Scene()],
          ),
        );
        final ai = await createStudioAi();
        final speech = createSpeechTimingEngine();
        final studio = StudioCubit(
          repository: MemoryStudioRepository(),
          ai: ai,
          projectId: '${editor.state.project.id}:audio-director',
          size: editor.state.project.settings.size,
          artworks: art,
        );
        final tools = ProjectDirectorTools(
          editor: editor,
          studio: studio,
          speech: speech,
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
        );
        final director = DirectorCubit(
          projectId: editor.state.project.id,
          ai: ai,
          tools: tools,
          repository: Sessions(),
          model: () => studio.state.model,
          effort: () => studio.state.effort,
        );
        try {
          await studio.load();
          if (studio.state.connecting) {
            await studio.stream.firstWhere((state) => !state.connecting);
          }
          expect(
            studio.state.connection.signedIn,
            isTrue,
            reason: studio.state.message,
          );
          if (studio.state.connection.efforts[studio.state.model]?.contains(
                'low',
              ) ??
              false) {
            studio.selectEffort('low');
          }
          await director.load();
          director.setIntent(DirectorIntent.produce);
          expect(
            director.state.speechReady,
            isTrue,
            reason: 'Use an already-prepared model; this test must never download it.',
          );
          final file = File(
            const String.fromEnvironment('DIRECTOR_QA_RECORDING'),
          );
          await director.attachRecording(
            SceneAudioFile(
              'recording.wav',
              file.readAsBytes,
              size: await file.length(),
            ),
          );
          expect(director.state.error, isEmpty);
          expect(director.state.transcript.toLowerCase(), contains('solar'));
          await art.loadHands();
          await editor.rebuild();
          await director.send(
            'Create one clear educational scene from the attached recording. Keep the complete recording and match drawing timing to its spoken words. Use a recognizable solar panel, sun and lamp, a short title and minimal captions. Generate and synchronize the full scene, then inspect one intermediate frame and the final frame. Do not save or open export dialogs.',
          );
          expect(
            director.state.error,
            isEmpty,
            reason: director.state.session.messages.last.text,
          );
          expect(
            editor.state.project.scenes.length,
            greaterThan(1),
            reason: director.state.session.messages.last.text,
          );
          if (editor.state.busy) {
            await editor.stream.firstWhere((state) => !state.busy);
          }
          final plan = editor.state.plan!;
          final sourceDuration = tools.recording!.clip.sourceDuration;
          final added = editor.state.project.scenes.skip(1).toList();
          await File('${output.path}/project.mbsketch')
              .writeAsString(editor.state.project.encode());
          await File('${output.path}/conversation.json')
              .writeAsString(jsonEncode(director.state.session.toJson()));
          debugPrint('DIRECTOR_AUDIO_OUTPUT=${output.path}');
          expect(added.every((scene) => scene.audioClips.isNotEmpty), isTrue);
          final originalCues = [
            for (final scene in added)
              for (final value
                  in scene.sourceJson[sceneSyncKey]['cues'] as List)
                SyncCue.fromJson(Map<String, dynamic>.from(value)),
          ].where((cue) => cue.id == cue.graphicId).toList();
          expect(
            originalCues.every((cue) => !cue.pinStart && !cue.pinDuration),
            isTrue,
            reason: 'New artwork has no manual pins; speech scheduling owns its timing.',
          );
          expect(
            originalCues.any((cue) => cue.start > 0 && cue.duration > 0),
            isTrue,
          );
          expect(
            added.fold<double>(0, (n, s) => n + s.audioClips.single.duration),
            closeTo(sourceDuration, .002),
          );
          expect(
            added.every(
              (s) =>
                  s.audioClips.single.clip.data ==
                  tools.recording!.clip.clip.data,
            ),
            isTrue,
          );
          expect(plan.duration, closeTo(sourceDuration, .05));
          await File('${output.path}/project.mbsketch')
              .writeAsString(editor.state.project.encode());
          await File('${output.path}/conversation.json')
              .writeAsString(jsonEncode(director.state.session.toJson()));
          for (final fraction in [.25, .5, 1.0]) {
            final image = await DoodleRenderer(art)
                .frame(plan, plan.duration * fraction);
            try {
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await File('${output.path}/frame-$fraction.png')
                  .writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          }
          final mp4 = await ExportService().mp4(
            plan,
            DoodleRenderer(art),
            (_) {},
          );
          await File('${output.path}/video.mp4').writeAsBytes(mp4);
          await File('${output.path}/validation.json').writeAsString(
            jsonEncode({
              'liveCodex': true,
              'speechEngine': speech.identity,
              'recordingDuration': sourceDuration,
              'projectDuration': plan.duration,
              'mp4Bytes': mp4.length,
              'originalRecordingRetained': true,
              'recordingSource': 'system Albert voice for QA only',
              'humanListeningAcceptance': false,
            }),
          );
          debugPrint('DIRECTOR_AUDIO_OUTPUT=${output.path}');
        } finally {
          await director.close();
          await speech.close();
          await studio.close();
          await editor.close();
          await art.dispose();
        }
      },
      timeout: const Timeout(Duration(minutes: 15)),
    );
  }

  if (const bool.fromEnvironment('DIRECTOR_LIVE_REVIEW')) {
    testWidgets(
      'live Codex director discussion returns a real structured response',
      (tester) async {
        final ai = await createStudioAi();
        try {
          final connection = await ai.connect();
          expect(
            connection.signedIn,
            isTrue,
            reason: 'Sign in through Script Studio before live acceptance.',
          );
          final response = await ai.generate(
            instructions: 'You are a whiteboard director. Discuss one concise visual approach in Arabic; do not execute tools. Return schema JSON.',
            prompt:
                'اقترح مشهدًا بسيطًا يشرح كيف تعمل الطاقة الشمسية. مناقشة فقط.',
            schema: {
              'type': 'object',
              'additionalProperties': false,
              'properties': {
                'reply': {'type': 'string'},
              },
              'required': ['reply'],
            },
            model: connection.model,
          );
          expect(response['reply'], isA<String>());
          expect((response['reply'] as String).trim(), isNotEmpty);
        } finally {
          await ai.close();
        }
      },
    );
  }
}
