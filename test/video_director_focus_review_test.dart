import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine_io.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/studio_repository_io.dart';
import 'package:mbsketch/features/video_director/application/director_attention_review.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/core/media/export_service.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const sourcePath = String.fromEnvironment('DIRECTOR_FOCUS_REVIEW_PROJECT');
  test(
    'automatic conservative AI review preserves context and exports matching before/after audio',
    () async {
      final sourceFile = File(sourcePath);
      final sourceBytes = await sourceFile.readAsBytes();
      final original = DoodleProject.decode(utf8.decode(sourceBytes));
      const index = int.fromEnvironment('DIRECTOR_FOCUS_REVIEW_SCENE');
      final source = original.copyWith(scenes: [original.scenes[index]]);
      final output = await Directory(
        const String.fromEnvironment('DIRECTOR_FOCUS_REVIEW_OUTPUT'),
      ).absolute.create(recursive: true);
      final prior = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(output.path);
      final art = ArtworkStore();
      final editor = EditorCubit(art, project: source);
      final ai = LocalStudioAi(
        CodexRpcClient(
          home: Directory(
            const String.fromEnvironment('DIRECTOR_FOCUS_CODEX_HOME'),
          ),
        ),
      );
      final speech = LocalWhisperTimingEngine(
        supportDirectory: output,
        modelPath: const String.fromEnvironment('DIRECTOR_FOCUS_MODEL'),
        executablePath: 'assets/native_tools/whisper/whisper-macos',
        nativeTest: true,
      );
      final studio = StudioCubit(
        repository: FileStudioRepository(Directory('${output.path}/studio')),
        ai: ai,
        projectId: 'local-focus-review',
        size: source.settings.size,
        artworks: art,
      );
      final clock = Stopwatch()..start();
      try {
        await art.loadHands();
        await studio.load();
        if (studio.state.connecting) {
          await studio.stream.firstWhere((s) => !s.connecting);
        }
        expect(studio.state.connection.signedIn, true);
        expect(await speech.ready(), true);
        await editor.rebuild();
        if (editor.state.busy) {
          await editor.stream.firstWhere((s) => !s.busy);
        }
        final host = ProjectDirectorTools(
          editor: editor,
          studio: studio,
          speech: speech,
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
        );
        final choices = await host.projectAudio(() => true);
        final narration = await host.attachProjectAudio(
          choices.map((s) => s.scene.id).toSet(),
          () => true,
        );
        final reviewed = await DirectorAttentionReview(ai, art).review(
          source: source,
          scene: source.scenes.single,
          transcript: narration.single.transcript,
          direction: 'Camera-only comparison: keep approved graphics exactly as supplied, without supplemental text or detail cards. Choose static if focusing would lose necessary context.',
          model: studio.state.model,
          intact: true,
          returning: false,
          active: () => true,
        );
        await File('${output.path}/attention-decision.json')
            .writeAsString(jsonEncode(reviewed.note));
        editor.change(source.copyWith(scenes: [reviewed.scene]));
        if (editor.state.busy) {
          await editor.stream.firstWhere((s) => !s.busy);
        }
        final after = editor.state.project;
        expect(
          after.scenes.single.sourceJson[directorAttentionKey],
          isA<Map>(),
        );
        expect(
          after.scenes.single.cameras,
          isEmpty,
          reason: 'Unverified intact-panel crops must preserve full context.',
        );
        expect(
          jsonEncode(
            after.scenes.single.graphics.map((g) => g.toJson()).toList(),
          ),
          jsonEncode(
            source.scenes.single.graphics.map((g) => g.toJson()).toList(),
          ),
        );
        expect(
          jsonEncode(
            after.scenes.single.audioClips.map((c) => c.toJson()).toList(),
          ),
          jsonEncode(
            source.scenes.single.audioClips.map((c) => c.toJson()).toList(),
          ),
        );
        expect(after.music, same(source.music));
        expect(after.settings, same(source.settings));
        expect(DoodleProject.decode(after.encode()).encode(), after.encode());
        await File('${output.path}/after.mbsketch')
            .writeAsString(after.encode());
        final inferenceMs = clock.elapsedMilliseconds;
        final renderer = DoodleRenderer(art);
        for (final (label, project) in [('before', source), ('after', after)]) {
          final plan = await ProjectPlan.build(project, art);
          for (final time in [
            plan.duration * .2,
            plan.duration * .8,
            plan.duration * .97,
          ]) {
            final image = await renderer.frame(
              plan,
              time.clamp(0, plan.duration),
              scale: .5,
            );
            try {
              final bytes = (await image.toByteData(
                format: ImageByteFormat.png,
              ))!;
              await File('${output.path}/$label-${time.toStringAsFixed(2)}.png')
                  .writeAsBytes(
                    bytes.buffer.asUint8List(
                      bytes.offsetInBytes,
                      bytes.lengthInBytes,
                    ),
                  );
            } finally {
              image.dispose();
            }
          }
          final video = await ExportService().mp4(
            plan,
            renderer,
            (p) => stdout.writeln('$label export ${(p * 100).floor()}%'),
          );
          await File('${output.path}/$label.mp4').writeAsBytes(video);
        }
        editor.undo();
        if (editor.state.busy) {
          await editor.stream.firstWhere((s) => !s.busy);
        }
        expect(editor.state.project, same(source));
        editor.redo();
        if (editor.state.busy) {
          await editor.stream.firstWhere((s) => !s.busy);
        }
        expect(editor.state.project.encode(), after.encode());
        expect(
          sha256.convert(await sourceFile.readAsBytes()),
          sha256.convert(sourceBytes),
        );
        await File('${output.path}/validation.json').writeAsString(
          jsonEncode({
            'originalSourceUnchanged': true,
            'realAiAttentionReview': true,
            'realWhisperTiming': true,
            'newImageRequests': 0,
            'inferenceAndControlMilliseconds': inferenceMs,
            'totalMilliseconds': clock.elapsedMilliseconds,
            'inputTokens': ai.inputTokens,
            'outputTokens': ai.outputTokens,
            'ownerCorrectionsMeasured': false,
            'monetaryCostMeasured': false,
            'subjectiveLearningOutcomeMeasured': false,
            'sourceDuration': (await ProjectPlan.build(source, art)).duration,
            'afterDuration': (await ProjectPlan.build(after, art)).duration,
            'saveReopen': true,
            'undoRedo': true,
          }),
        );
      } finally {
        await studio.close();
        await speech.close();
        await editor.close();
        await art.dispose();
        PathProviderPlatform.instance = prior;
      }
    },
    skip: sourcePath.isEmpty,
    timeout: const Timeout(Duration(minutes: 40)),
  );
}
