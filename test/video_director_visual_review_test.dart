import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/media/application/audio_file_reader.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine_io.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/studio_repository_io.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/data/director_backup_io.dart';
import 'package:mbsketch/core/media/export_service.dart';

class _ReviewPaths extends PathProviderPlatform {
  _ReviewPaths(this.directory);
  final String directory;
  @override
  Future<String?> getTemporaryPath() async => directory;
  @override
  Future<String?> getApplicationSupportPath() async => directory;
}

class _ReviewPlanner extends LocalStudioAi {
  _ReviewPlanner(super.rpc, this.output);
  final Directory output;
  var plans = 0;
  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
    Uint8List? image,
    Duration responseTimeout = const Duration(minutes: 4),
  }) async {
    final result = await super.generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      effort: effort,
      image: image,
      responseTimeout: responseTimeout,
    );
    if ((schema['properties'] as Map).containsKey('boards')) {
      await File('${output.path}/storyboard-response-${++plans}.json')
          .writeAsString(jsonEncode(result));
    }
    return result;
  }
}

/// Records actual service outputs for visual review, without replacing inference.
class _ReviewImages implements ReferenceImageAi {
  _ReviewImages(this.delegate, this.directory);
  final ReferenceImageAi delegate;
  final Directory directory;
  var count = 0, regionsCount = 0;
  @override
  Future<bool> available() => delegate.available();
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    final bytes = await delegate.generate(
      model: model,
      prompt: prompt,
      reference: reference,
      target: target,
    );
    await File('${directory.path}/board-${++count}.png').writeAsBytes(bytes);
    return bytes;
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async {
    final result = await delegate.regions(model: model, image: image);
    await File('${directory.path}/parts-${++regionsCount}.json')
        .writeAsString(jsonEncode(result));
    return result;
  }

  @override
  Future<void> cancel() => delegate.cancel();
  @override
  Future<void> close() => delegate.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'actual visual-studio production and source recording synchronize, reopen and export',
    () async {
      const homePath = String.fromEnvironment('DIRECTOR_REVIEW_HOME');
      const supportPath = String.fromEnvironment('DIRECTOR_REVIEW_SUPPORT');
      const audioPath = String.fromEnvironment('DIRECTOR_REVIEW_AUDIO');
      const referencePath = String.fromEnvironment('DIRECTOR_REVIEW_REFERENCE');
      const outputPath = String.fromEnvironment('DIRECTOR_REVIEW_OUTPUT');
      const projectAudio = bool.fromEnvironment(
        'DIRECTOR_REVIEW_PROJECT_AUDIO',
      );
      const automatic = bool.fromEnvironment('DIRECTOR_REVIEW_AUTOMATIC');
      const silentGap = bool.fromEnvironment('DIRECTOR_REVIEW_SILENT_GAP');
      expect(
        [
          homePath,
          supportPath,
          audioPath,
          referencePath,
          outputPath,
        ].every((s) => s.isNotEmpty),
        true,
      );
      final output = await Directory(outputPath).create(recursive: true);
      final previousPaths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _ReviewPaths(output.path);
      final home = Directory(homePath);
      final ai = _ReviewPlanner(CodexRpcClient(home: home), output);
      final images = _ReviewImages(
        CodexReferenceImageAi(
          CodexRpcClient(home: home, imageGeneration: true),
          home: home,
          segmenter: LocalStudioAi(CodexRpcClient(home: home)),
        ),
        output,
      );
      final vectorizer = LocalReferenceVectorizer(supportDirectory: output);
      final speech = LocalWhisperTimingEngine(
        nativeTest: true,
        supportDirectory: Directory(supportPath),
        executablePath: File('assets/native_tools/whisper/whisper-macos')
            .absolute
            .path,
      );
      final art = ArtworkStore();
      final editor = EditorCubit(
        art,
        project: DoodleProject(
          settings: const ProjectSettings(
            showBrand: false,
            hand: 4,
            videoWidth: 960,
            videoHeight: 540,
          ),
          scenes: [Scene(holdDuration: 0)],
        ),
      );
      final studio = StudioCubit(
        repository: FileStudioRepository(Directory('${output.path}/studio')),
        ai: ai,
        projectId: 'isolated-visual-review',
        size: editor.state.project.settings.size,
        artworks: art,
      );
      try {
        await studio.load();
        if (studio.state.connecting) {
          await studio.stream
              .firstWhere((s) => !s.connecting)
              .timeout(const Duration(seconds: 30));
        }
        expect(
          studio.state.connection.signedIn,
          true,
          reason: studio.state.message,
        );
        final tools = ProjectDirectorTools(
          editor: editor,
          studio: studio,
          speech: speech,
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
          backups: FileDirectorBackupStore(
            Directory('${output.path}/original-backups'),
          ),
          visualProduction: ReferenceProduction(
            planner: ai,
            images: images,
            vectorizer: vectorizer,
          ),
        );
        final audio = File(audioPath),
            bytes = await File(audioPath).readAsBytes();
        final recording = await tools.attachRecording(
          SceneAudioFile(
            audio.uri.pathSegments.last,
            () async => bytes,
            size: bytes.length,
          ),
          () => true,
        );
        await File('${output.path}/recording.json')
            .writeAsString(jsonEncode(recording.toJson()));
        if (projectAudio) {
          // Two original-source trims separated by real silence exercise the
          // timeline input without synthesizing or re-encoding either clip.
          final split = recording
              .transcript
              .words[recording.transcript.words.length ~/ 2]
              .start;
          editor.change(
            editor.state.project.copyWith(
              scenes: [
                Scene(
                  id: 'project-audio-review',
                  name: 'Original narration scene',
                  graphics: [
                    Graphic(text: 'Old artwork to replace', duration: .1),
                  ],
                  holdDuration: recording.clip.sourceDuration + 1 - .1,
                  audioClips: [
                    SceneAudioClip(
                      id: 'first-part',
                      start: 0,
                      sourceDuration: recording.clip.sourceDuration,
                      clip: AudioClip(
                        name: 'First original-source trim.m4a',
                        data: recording.clip.clip.data,
                        trimStart: 0,
                        trimEnd: split,
                        volume: .8,
                      ),
                    ),
                    SceneAudioClip(
                      id: 'second-part',
                      start: split + 1,
                      sourceDuration: recording.clip.sourceDuration,
                      clip: AudioClip(
                        name: 'Second original-source trim.m4a',
                        data: recording.clip.clip.data,
                        trimStart: split,
                        trimEnd: recording.clip.sourceDuration,
                        volume: .9,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
          if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
          if (silentGap) {
            expect(automatic, true);
            final first = editor.state.project.scenes.single;
            editor.change(
              editor.state.project.copyWith(
                scenes: [
                  first.copyWith(
                    holdDuration: split - .1,
                    audioClips: [first.audioClips.first],
                  ),
                  Scene(
                    id: 'silent-old-diagram',
                    name: 'Old visual-only explanation',
                    graphics: [Graphic(text: 'Old Git diagram', duration: 1)],
                    cameras: [CameraMove(start: 0, end: 2)],
                    holdDuration: 180,
                  ),
                  first.copyWith(
                    id: 'second-source-scene',
                    holdDuration: recording.clip.sourceDuration - split - .1,
                    audioClips: [first.audioClips.last.copyWith(start: 0)],
                  ),
                ],
              ),
            );
            if (editor.state.busy) {
              await editor.stream.firstWhere((s) => !s.busy);
            }
          }
          final choices = await tools.projectAudio(() => true);
          await tools.attachProjectAudio(
            choices.map((s) => s.scene.id).toSet(),
            () => true,
          );
          await File('${output.path}/original.mbsketch')
              .writeAsString(editor.state.project.encode());
        }
        tools.setReferences([
          DirectorReference(
            DirectorImageRole.style,
            'Supplied visual reference',
            await File(referencePath).readAsBytes(),
          ),
        ]);
        final original = editor.state.project;
        final result = await tools.execute(
          DirectorCommand('', automatic ? 'direct_video' : 'create_video', {
            'script': '',
            'brief': 'Create a professional coherent educational sequence for ONLY the supplied recording. Match the reference craftsmanship, rich pencil texture, hatching and colour accents. Preserve original audio exactly. Use correct visible technical spelling for source, package, url, ref, commit and develop when relevant; the spoken transcript remains unchanged. Keep each scene readable and each meaningful group separate for timed animation. Do not copy the reference subject or composition.',
          }),
          tools.captureVersion(),
          () => true,
          stdout.writeln,
        );
        await File('${output.path}/tool-result.json')
            .writeAsString(jsonEncode(result.data));
        expect(result.data['ok'], true, reason: result.data.toString());
        if (silentGap) {
          expect(result.data['replacedSilentSceneIds'], ['silent-old-diagram']);
          expect(
            DoodleProject.decode(
              await File(result.data['backup'] as String).readAsString(),
            ).encode(),
            original.encode(),
          );
        }
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        final produced = editor.state.project;
        await File('${output.path}/project.mbsketch')
            .writeAsString(produced.encode());
        final reopened = DoodleProject.decode(produced.encode());
        expect(reopened.toJson(), produced.toJson());
        final added = projectAudio
            ? produced.scenes
            : produced.scenes.skip(original.scenes.length).toList();
        if (projectAudio && !automatic) {
          expect(produced.scenes.single.id, original.scenes.single.id);
          expect(
            produced.scenes.single.audioClips,
            original.scenes.single.audioClips,
          );
          expect(
            produced.scenes.single.graphics.any(
              (g) => g.text == 'Old artwork to replace',
            ),
            false,
          );
        }
        expect(
          added.every(
            (s) => s.audioClips.every(
              (c) => c.clip.data == recording.clip.clip.data,
            ),
          ),
          true,
        );
        expect(added.first.audioClips.first.clip.trimStart, 0);
        expect(
          added.last.audioClips.last.clip.trimEnd,
          recording.clip.sourceDuration,
        );
        final clips = added.expand((s) => s.audioClips).toList();
        for (var i = 1; i < clips.length; i++) {
          expect(clips[i].clip.trimStart, clips[i - 1].clip.trimEnd);
        }
        final plan = await ProjectPlan.build(reopened, art);
        expect(
          plan.duration,
          closeTo(
            recording.clip.sourceDuration +
                (projectAudio && !automatic ? 1 : 0),
            .001,
          ),
        );
        final renderer = DoodleRenderer(art);
        for (final fraction in [.1, .35, .65, .95]) {
          final image = await renderer.frame(
            plan,
            plan.duration * fraction,
            scale: .5,
          );
          try {
            final data = (await image.toByteData(format: ImageByteFormat.png))!;
            await File('${output.path}/frame-$fraction.png').writeAsBytes(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            );
          } finally {
            image.dispose();
          }
        }
        final video = await ExportService().mp4(plan, renderer, (_) {});
        await File('${output.path}/video.mp4').writeAsBytes(video);
        editor.undo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        expect(identical(editor.state.project, original), true);
        editor.redo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        expect(editor.state.project.toJson(), produced.toJson());
        await File('${output.path}/validation.json').writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'actualInference': true,
            'pipeline': result.data['productionPipeline'],
            'scenes': added.length,
            'elements': added.map((s) => s.graphics.length).toList(),
            'duration': plan.duration,
            'sourceDuration': recording.clip.sourceDuration,
            'audioSha256': sha256.convert(bytes).toString(),
            'sourceAudioUnchanged':
                sha256.convert(await audio.readAsBytes()).toString() ==
                sha256.convert(bytes).toString(),
            'continuousRecordingPartitions': true,
            'projectAudioInput': projectAudio,
            'automaticReflow': automatic,
            'silentInterveningSceneReplaced': silentGap,
            if (projectAudio) 'retainedGapSeconds': automatic ? 0 : 1,
            if (projectAudio)
              'sourceSceneAndAudioPlacementsPreserved': !automatic,
            'saveReopen': true,
            'undoRedo': true,
            'nativeMp4Bytes': video.length,
            'notes': result.data['synchronizationNotes'],
            'humanListeningAcceptance': false,
            'visualReviewPending': true,
          }),
        );
      } finally {
        await images.close();
        await speech.close();
        await vectorizer.cancel();
        await studio.close();
        await editor.close();
        art.dispose();
        PathProviderPlatform.instance = previousPaths;
      }
    },
    skip: !const bool.fromEnvironment('DIRECTOR_VISUAL_REVIEW'),
    timeout: const Timeout(Duration(minutes: 40)),
  );
}
