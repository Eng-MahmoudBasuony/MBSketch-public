import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/audio_file_reader.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import 'package:mbsketch/features/design_system/presentation/buttons/app_button.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/video_director/domain/contracts/director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_project_audio.dart';
import 'package:mbsketch/features/video_director/domain/director_recording.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_dialog.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'design_profiles_test.dart' show profile;
import 'scene_sync_dialog_test.dart' show PreviewAudio;
import 'script_studio_test.dart' show FakeStudioAi, MemoryStudioRepository;
import 'support/async_test_driver.dart';
import 'video_director_cubit_test.dart' show Sessions, Tools, answer;

class _GatedAudio extends PreviewAudio {
  int calls = 0;
  Completer<void>? nextPause;

  @override
  Future<void> pause() {
    calls++;
    final gate = nextPause;
    nextPause = null;
    return gate?.future ?? Future<void>.value();
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets(
    'director serializes both actions, keeps failed drafts and drops late pauses',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final art = ArtworkStore();
      final editor = EditorCubit(art);
      final audio = _GatedAudio();
      final ai = FakeStudioAi()..answers.add(answer('finish'));
      final tools = ProjectAudioChoices();
      final studio = StudioCubit(
        repository: MemoryStudioRepository(),
        ai: ai,
        projectId: 'p:director',
        size: editor.state.project.settings.size,
        artworks: art,
      );
      final director = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: Sessions(),
        model: () => studio.state.model,
        effort: () => studio.state.effort,
      );
      try {
        await pumpPendingOperation(tester, () async {
          await studio.load();
          await director.load();
          await director.loadProjectAudio();
          await director.attachProjectAudio();
          await director.setProfile(profile());
        }());
        await tester.pumpWidget(
          MaterialApp(
            home: VideoDirectorDialog(
              director: director,
              studio: studio,
              editor: editor,
              picker: FilePickerMemory(),
              audio: audio,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byKey(const ValueKey('director-input'));
        final input = tester
            .widget<TextField>(
              find.descendant(of: field, matching: find.byType(TextField)),
            )
            .controller!;
        VoidCallback? action(String key) =>
            tester.widget<AppButton>(find.byKey(ValueKey(key))).onPressed;
        final pauseError = find.byKey(const ValueKey('director-pause-error'));
        const draft = 'Keep this draft';
        input.text = draft;
        final send = action('director-send')!;
        final automatic = action('director-automatic')!;
        final before = audio.calls;
        final failure = audio.nextPause = Completer<void>();
        // All three requests arrive before a rebuild can disable either button.
        send();
        automatic();
        send();
        await tester.pump();
        expect(audio.calls, before + 1);
        expect(action('director-send'), isNull);
        expect(action('director-automatic'), isNull);
        expect(input.text, draft);
        failure.completeError(StateError('audio backend unavailable'));
        await tester.pumpAndSettle();
        expect(input.text, draft);
        expect(
          find.text(tester.element(field).l10n.directorPauseFailed),
          findsOneWidget,
        );
        expect(pauseError, findsOneWidget);
        expect(ai.prompts, isEmpty);
        expect(tools.calls, 0);

        await pumpPendingOperation(tester, director.setProfile(null));
        await tester.pumpAndSettle();
        action('director-send')!();
        await tester.pumpAndSettle();
        expect(pauseError, findsNothing);
        expect(input.text, isEmpty);
        expect(ai.prompts, hasLength(1));

        input.text = 'Dismiss before dispatch';
        final latePause = audio.nextPause = Completer<void>();
        action('director-send')!();
        await tester.pumpWidget(const SizedBox());
        latePause.complete();
        await tester.pump();
        expect(ai.prompts, hasLength(1));
        expect(tools.calls, 0);
        expect(tester.takeException(), isNull);
      } finally {
        await disposeWidgetFixture(tester, () async {
          await director.close();
          await studio.close();
          await editor.close();
          await art.dispose();
        });
      }
    },
  );
  for (final language in ['ar', 'en']) {
    for (final width in [480.0, 600.0, 1280.0]) {
      testWidgets(
        'director chat preserves $language input and borrowed resources at $width',
        (tester) async {
          tester.view.physicalSize = Size(width, width == 480 ? 620 : 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          late ArtworkStore art;
          late EditorCubit editor;
          late FakeStudioAi ai;
          late StudioCubit studio;
          late Tools tools;
          late DirectorCubit director;
          late PreviewAudio audio;
          await tester.runAsync(() async {
            art = ArtworkStore();
            editor = EditorCubit(
              art,
              project: DoodleProject(
                settings: const ProjectSettings(showBrand: false),
                scenes: [
                  Scene(
                    graphics: [
                      Graphic(
                        svg: '<svg width="100" height="100"><path d="M10 10 L70 70"/></svg>',
                      ),
                    ],
                  ),
                ],
              ),
            );
            ai = FakeStudioAi()
              ..answers.add(
                answer('finish', reply: 'We can discuss the direction.'),
              );
            studio = StudioCubit(
              repository: MemoryStudioRepository(),
              ai: ai,
              projectId: 'p:director',
              size: editor.state.project.settings.size,
              artworks: art,
            );
            tools = ProjectAudioChoices();
            director = DirectorCubit(
              projectId: 'p',
              ai: ai,
              tools: tools,
              repository: Sessions(),
              model: () => studio.state.model,
              effort: () => studio.state.effort,
            );
            audio = PreviewAudio();
            await studio.load();
            await director.load();
            await editor.rebuild();
          });
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: VideoDirectorDialog(
                director: director,
                studio: studio,
                editor: editor,
                picker: FilePickerMemory(),
                audio: audio,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final composer = tester.getRect(
            find.byKey(const ValueKey('director-composer-scroll')),
          );
          expect(
            composer.bottom,
            closeTo((width == 480 ? 620 : 820) - 16, 1),
            reason: 'The composer remains at the bottom when its content fits; unused height belongs to conversation.',
          );
          expect(
            find.text(language == 'ar' ? 'مخرج الفيديو' : 'Video director'),
            findsOneWidget,
          );
          final send = tester.widget<FilledButton>(
            find.descendant(
              of: find.byKey(const ValueKey('director-send')),
              matching: find.byType(FilledButton),
            ),
          );
          expect(
            send.onPressed,
            isNotNull,
            reason: 'Account completion must enable Send without another director-state change.',
          );
          await tester.enterText(
            find.byKey(const ValueKey('director-input')),
            'ناقش الفكرة فقط Hello',
          );
          final beforeProfile = editor.state.project;
          final profilePicker = tester.widget<DesignProfilePicker>(
            find.byKey(const ValueKey('director-design-profile')),
          );
          expect(profilePicker.enabled, true);
          await tester.runAsync(
            () => profilePicker.onSelect(() async => profile()),
          );
          await tester.pumpAndSettle();
          expect(find.text('Profile'), findsOneWidget);
          expect(director.state.session.profile!.name, 'Profile');
          expect((tools as ProjectAudioChoices).profile!.name, 'Profile');
          expect(identical(editor.state.project, beforeProfile), true);
          expect(editor.canUndo, false);
          expect(
            tester
                .widget<TextField>(
                  find.descendant(
                    of: find.byKey(const ValueKey('director-input')),
                    matching: find.byType(TextField),
                  ),
                )
                .controller!
                .text,
            'ناقش الفكرة فقط Hello',
          );
          final selectedPicker = tester.widget<DesignProfilePicker>(
            find.byKey(const ValueKey('director-design-profile')),
          );
          await tester.runAsync(() async => selectedPicker.onClear!());
          await tester.pumpAndSettle();
          expect(director.state.session.profile, isNull);
          await tester.ensureVisible(
            find.byKey(const ValueKey('director-send')),
          );
          await tester.tap(find.byKey(const ValueKey('director-send')));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pumpAndSettle();
          expect(find.text('ناقش الفكرة فقط Hello'), findsOneWidget);
          expect(tools.calls, 0);
          expect(ai.prompts, hasLength(1));
          expect(editor.canUndo, isFalse);
          await tester.ensureVisible(
            find.byKey(const ValueKey('director-project-audio')),
          );
          await tester.tap(
            find.byKey(const ValueKey('director-project-audio')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(CheckboxListTile), findsNWidgets(2));
          expect(
            find.textContaining(
              language == 'ar'
                  ? 'بما فيه الرسومات والكاميرات التي بلا صوت بينهما'
                  : 'including silent drawings and cameras between them',
            ),
            findsOneWidget,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('director-audio-scene-choice-b')),
          );
          await tester.tap(
            find.byKey(const ValueKey('director-audio-scene-choice-b')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('director-use-selected-audio')),
          );
          await tester.pumpAndSettle();
          expect((tools as ProjectAudioChoices).attached, {'choice-a'});
          expect(director.state.projectAudio, true);
          expect(
            find.textContaining(
              language == 'ar'
                  ? 'ويستبدل الرسومات والكاميرات التي بلا صوت داخله'
                  : 'replacing silent drawings and cameras inside it',
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              language == 'ar' ? 'التعليق الصوتي للمشروع' : 'Project narration',
            ),
            findsOneWidget,
          );
          await tester.runAsync(() => director.setProfile(profile()));
          expect(director.state.busy, false, reason: director.state.stage);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
          expect(find.byType(LinearProgressIndicator), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          await tester.pumpAndSettle();
          final narrationTitle = find.text(
            language == 'ar' ? 'التعليق الصوتي للمشروع' : 'Project narration',
          );
          await tester.ensureVisible(narrationTitle);
          await tester.tap(narrationTitle);
          await tester.pumpAndSettle();
          expect(find.text('ملف Path'), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const ValueKey('director-input')),
          );
          await tester.pumpAndSettle();
          expect(editor.canUndo, false);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          expect(audio.disposals, 0);
          expect(editor.isClosed, isFalse);
          expect(director.isClosed, isFalse);
          await disposeWidgetFixture(tester, () async {
            await director.close();
            await studio.close();
            await editor.close();
            await art.dispose();
          });
        },
      );
    }
  }
}

class ProjectAudioChoices extends Tools
    implements
        DirectorProjectAudioTools,
        DirectorRecordingTools,
        DirectorDesignProfileTools {
  DesignProfile? profile;
  @override
  void setDesignProfile(DesignProfile? value) => profile = value;
  Set<String> attached = {};
  @override
  Future<bool> speechReady() async => true;
  @override
  Future<void> prepareSpeech(void Function(double) progress) async {}
  @override
  Future<DirectorRecording> attachRecording(
    SceneAudioFile file,
    bool Function() active,
  ) => throw UnimplementedError();
  @override
  void removeRecording() {}
  final choices = [
    for (final id in ['choice-a', 'choice-b'])
      DirectorProjectAudioScene(
        scene: Scene(id: id, name: id),
        start: 0,
        duration: 3,
        clips: [
          SceneAudioClip(
            id: '$id-clip',
            start: 0,
            sourceDuration: 3,
            clip: AudioClip(name: '$id.m4a', data: 'YWJj'),
          ),
        ],
      ),
  ];
  @override
  Future<List<DirectorProjectAudioScene>> projectAudio(
    bool Function() active,
  ) async => choices;
  @override
  Future<List<DirectorProjectNarration>> attachProjectAudio(
    Set<String> sceneIds,
    bool Function() active,
  ) async {
    attached = sceneIds;
    return [
      for (final choice in choices.where((s) => sceneIds.contains(s.scene.id)))
        DirectorProjectNarration(choice, [
          SpeechTranscript(
            engine: 'test',
            fingerprint: choice.scene.id,
            words: const [SpeechWord('ملف Path', 0, 1, 1)],
          ),
        ]),
    ];
  }
}
