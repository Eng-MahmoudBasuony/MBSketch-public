import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/features/output_variants/domain/use_cases/output_scene_snapshot.dart';
import 'package:mbsketch/features/scene_sync/domain/sessions/scene_sync_cubit.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine_io.dart';
import 'package:mbsketch/features/scene_sync/data/scene_linker.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'real Hosted audio, vision linking, scheduling and shared preview preparation',
    () async {
      final root = Directory('${Directory.current.path}/artifacts/scene-sync');
      final project = DoodleProject.decode(
        await File('${root.path}/hosted/hosted-source.mbsketch').readAsString(),
      );
      final art = ArtworkStore(),
          editor = EditorCubit(ArtworkStore(), project: project);
      final account = const String.fromEnvironment('SCENE_SYNC_ACCOUNT_HOME');
      final ai = LocalStudioAi(CodexRpcClient(home: Directory(account)));
      final speech = LocalWhisperTimingEngine(
        supportDirectory: Directory('${root.path}/native-cache'),
        modelPath: '${root.path}/engine/ggml-large-v3-turbo-q5_0.bin',
        executablePath: '${root.path}/engine/build/bin/whisper-cli',
        nativeTest: true,
      );
      final draft = SceneSyncCubit(
        editor: editor,
        speech: speech,
        linker: const bool.fromEnvironment('SCENE_SYNC_USE_EVIDENCE')
            ? _EvidenceLinker(File('${root.path}/hosted/initial-review.json'))
            : CodexSceneSpeechLinker(ai),
        waveforms: WaveformRepository(),
        snapshot: () async {
          final bytes = await OutputSceneSnapshot(art).capture(project, 0);
          await File('${root.path}/hosted/analysis-scene.png')
              .writeAsBytes(bytes);
          return bytes;
        },
      );
      final timer = Stopwatch()..start();
      try {
        await draft.initialize();
        draft.setPolicy(semanticOrder: true);
        await draft.analyze();
        final reportName = const bool.fromEnvironment('SCENE_SYNC_USE_EVIDENCE')
            ? 'final-review'
            : 'initial-review';
        await File('${root.path}/hosted/$reportName.json').writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'elapsedMs': timer.elapsedMilliseconds,
            'error': draft.state.error,
            'transcript': draft.state.transcript?.toJson(),
            'links': draft.state.links.map((l) => l.toJson()).toList(),
            'cues': draft.state.schedule?.cues.map((c) => c.toJson()).toList(),
            'issues': draft.state.schedule?.issues
                .map(
                  (i) => {
                    'message': i.message,
                    'cueId': i.cueId,
                    'blocking': i.blocking,
                  },
                )
                .toList(),
          }),
        );
        if (draft.state.scene != null) {
          await File('${root.path}/hosted/synchronized.mbsketch').writeAsString(
            project.copyWith(scenes: [draft.state.scene!]).encode(),
          );
        }
        expect(draft.state.error, null);
        expect(draft.state.links, isNotEmpty);
        if (const bool.fromEnvironment('SCENE_SYNC_USE_EVIDENCE')) {
          expect(
            draft.state.schedule!.valid,
            true,
            reason: draft.state.schedule!.issues
                .map((i) => i.message)
                .join(';'),
          );
          expect(draft.state.scene, isNotNull);
        }
        expect(editor.state.project, same(project));
        expect(editor.canUndo, false);
        if (draft.state.schedule?.valid == true) {
          if (const bool.fromEnvironment('SCENE_SYNC_RENDER')) {
            final previous = PathProviderPlatform.instance;
            final temporary = await Directory.systemTemp.createTemp(
              'mbsketch-sync-review-',
            );
            PathProviderPlatform.instance = _Paths(temporary.path);
            addTearDown(() async {
              PathProviderPlatform.instance = previous;
              await temporary.delete(recursive: true);
            });
            final review = project.copyWith(
              scenes: [draft.state.scene!],
              settings: project.settings.copyWith(
                videoWidth: 960,
                videoHeight: 540,
                videoRate: VideoRate.film,
              ),
            );
            await editor.artworks.loadHands();
            await editor.artworks.loadCustomHand(review.settings.customHand);
            if (review.settings.hand < 4) {
              expect(editor.artworks.hands[review.settings.hand], isNotNull);
            }
            final plan = await ProjectPlan.build(review, editor.artworks);
            final renderer = DoodleRenderer(editor.artworks);
            if (review.settings.hand < 4) {
              final moving = draft.state.schedule!.cues.firstWhere(
                (c) => !c.isEmphasis && c.duration > .1,
              );
              final time = moving.start + moving.duration * .3;
              final visibleHand = await renderer.frame(plan, time);
              final hiddenHand = await renderer.frame(
                plan,
                time,
                hideHand: true,
              );
              try {
                final shown = await visibleHand.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final hidden = await hiddenHand.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                expect(
                  shown!.buffer.asUint8List(),
                  isNot(orderedEquals(hidden!.buffer.asUint8List())),
                );
              } finally {
                visibleHand.dispose();
                hiddenHand.dispose();
              }
            }
            for (final t in [
              .5,
              18.8,
              23.5,
              80.0,
              103.0,
              105.0,
              132.0,
              for (final cue in draft.state.schedule!.cues.where(
                (c) => c.isEmphasis && c.duration > 0,
              ))
                cue.start + cue.duration / 2,
            ]) {
              final image = await renderer.frame(plan, t);
              try {
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                await File('${root.path}/hosted/frame-$t.png')
                    .writeAsBytes(data!.buffer.asUint8List());
              } finally {
                image.dispose();
              }
            }
            final video = await ExportService().mp4(plan, renderer, (_) {});
            await File('${root.path}/hosted/sync-preview.mp4')
                .writeAsBytes(video);
          }
          expect(draft.apply(), true);
          await editor.rebuild();
          editor.undo();
          await editor.rebuild();
          expect(editor.state.project, same(project));
          expect(editor.canUndo, false);
          editor.redo();
          await editor.rebuild();
          expect(
            editor.state.scene.graphics.length,
            greaterThanOrEqualTo(project.scenes.single.graphics.length),
          );
        }
      } finally {
        await draft.close();
        await speech.close();
        await ai.close();
        await editor.close();
        await editor.artworks.dispose();
        await art.dispose();
      }
    },
    skip: !const bool.fromEnvironment('SCENE_SYNC_REVIEW'),
    timeout: const Timeout(Duration(minutes: 20)),
  );
}

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

class _EvidenceLinker implements SceneSpeechLinker {
  @override
  bool get supportsEmphasisReview => false;
  _EvidenceLinker(this.file);
  final File file;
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
  }) async {
    final evidence =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    if (evidence['transcript']['fingerprint'] != transcript.fingerprint) {
      throw const FormatException('Evidence inputs changed.');
    }
    return parseSceneLinks(
      evidence,
      scene.graphics.where((g) => g.visible).map((g) => g.id).toSet(),
      transcript.words.length,
    );
  }

  @override
  Future<void> cancel() async {}
}
