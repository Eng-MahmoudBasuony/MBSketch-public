import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/scene_sync/application/scene_sync_cubit.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/data/sync_input_picker.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine_io.dart';
import 'package:mbsketch/features/scene_sync/data/scene_linker.dart';
import 'package:mbsketch/features/scene_sync/presentation/scene_sync/scene_sync_dialog.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'sandbox speech helper and prepared sync audio preview',
    (tester) async {
      final project = DoodleProject.decode(
        await rootBundle.loadString(
          const String.fromEnvironment('SCENE_SYNC_QA_ASSET'),
        ),
      );
      final scene = project.scenes.single;
      final raw = scene.sourceJson[sceneSyncKey] as Map;
      final transcript = SpeechTranscript.fromJson(
        Map<String, dynamic>.from(raw['transcript']),
      );
      final speech = LocalWhisperTimingEngine(
        modelPath: const String.fromEnvironment('SCENE_SYNC_QA_MODEL'),
      );
      final art = ArtworkStore(), audio = AudioPlayback();
      final editor = EditorCubit(art, project: project);
      final draft = SceneSyncCubit(
        editor: editor,
        speech: _VerifiedWords(scene.audioClips, transcript),
        linker: _NoAnalysis(),
        waveforms: WaveformRepository(),
        snapshot: () => throw StateError('Unexpected image analysis'),
      );
      try {
        await art.loadHands();
        await art.loadCustomHand(project.settings.customHand);
        expect(
          Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID'),
          true,
        );
        expect(await speech.ready(), true);
        final timer = Stopwatch()..start();
        final clip = scene.audioClips.first;
        final native = await speech.analyze(
          clip.copyWith(
            clip: AudioClip.fromJson({...clip.clip.toJson(), 'trimEnd': 8}),
          ),
          language: 'auto',
          vocabulary: speechVocabulary(scene, ''),
        );
        expect(native.words.length, greaterThan(3));
        final nativeMs = timer.elapsedMilliseconds;
        await draft.initialize();
        await draft.analyze();
        expect(draft.state.error, null);
        expect(draft.state.canApply, true);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SceneSyncDialog(
                cubit: draft,
                audio: audio,
                inputs: SyncInputPicker(FilePickerMemory()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final rssBefore = ProcessInfo.currentRss;
        await binding.watchPerformance(() async {
          final plan = await draft.state.preview!;
          final nativeMarks = scene.graphics
              .where(
                (g) =>
                    g.svg?.contains('data-mbsketch-reveal="centerline"') ==
                    true,
              )
              .map((g) => g.id)
              .toSet();
          final accentTimes = (raw['cues'] as List)
              .map((v) => SyncCue.fromJson(Map<String, dynamic>.from(v as Map)))
              .where(
                (c) =>
                    (nativeMarks.contains(c.graphicId) ||
                        nativeMarks.contains(c.id)) &&
                    c.duration > 0,
              )
              .map((c) => c.start + c.duration * .2);
          for (final start in [0.0, 17.0, 101.0, ...accentTimes]) {
            tester.widget<Slider>(find.byType(Slider).first).onChanged!(
              start / plan.duration,
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byIcon(Icons.play_arrow));
            await tester.pump(const Duration(milliseconds: 100));
            for (var frame = 0; frame < 240; frame++) {
              await tester.pump();
              await Future<void>.delayed(const Duration(milliseconds: 16));
            }
            await tester.pump(const Duration(milliseconds: 100));
            expect(find.byIcon(Icons.pause), findsOneWidget);
            await tester.tap(find.byIcon(Icons.pause));
            await tester.pumpAndSettle();
          }
        }, reportKey: 'syncPreview');
        expect(tester.takeException(), isNull);
        binding.reportData = {
          ...?binding.reportData,
          'nativeAnalysisMs': nativeMs,
          'wordCount': native.words.length,
          'preparedCues': draft.state.schedule!.cues.length,
          'sandboxHelper': true,
          'audioPreview': true,
          'handsLoaded': art.hands.isNotEmpty,
          'rssBefore': rssBefore,
          'rssAfter': ProcessInfo.currentRss,
        };
        await tester.pumpWidget(const SizedBox());
      } finally {
        await draft.close();
        await speech.close();
        await audio.dispose();
        await editor.close();
        await art.dispose();
      }
    },
    skip: !const bool.fromEnvironment('SCENE_SYNC_QA'),
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

class _VerifiedWords extends LocalWhisperTimingEngine {
  _VerifiedWords(this.clips, this.transcript);
  final List<SceneAudioClip> clips;
  final SpeechTranscript transcript;
  @override
  Future<bool> ready() async => true;
  @override
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  }) async => SpeechTranscript(
    words: transcript.words
        .where(
          (w) => w.start >= clip.start && w.end <= clip.start + clip.duration,
        )
        .toList(),
    engine: transcript.engine,
    fingerprint: transcript.fingerprint.split(
      ':',
    )[clips.indexWhere((c) => c.id == clip.id)],
  );
}

class _NoAnalysis implements SceneSpeechLinker {
  @override
  bool get supportsEmphasisReview => false;
  @override
  Future<List<ElementSpeechLink>> link({
    required Scene scene,
    required SpeechTranscript transcript,
    required String script,
    required Uint8List image,
    Map<String, List<SyncEmphasis>> safeEmphasis = const {},
    Set<String> protectedRegionTargets = const {},
    List<SyncCue> rejectedEmphases = const [],
    List<ElementSpeechLink> baselineLinks = const [],
  }) => throw StateError('Unexpected semantic analysis');
  @override
  Future<void> cancel() async {}
}
