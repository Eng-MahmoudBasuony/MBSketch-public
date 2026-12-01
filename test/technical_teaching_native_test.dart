import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine_io.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/studio_repository_io.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/data/director_repository_io.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/data/director_backup_io.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/features/technical_studio/application/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/application/technical_board_production.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';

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
  var plans = 0, technicalCalls = 0, allCalls = 0;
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
    allCalls++;
    final props = schema['properties'] as Map;
    if (props.containsKey('visual')) {
      await File('${output.path}/technical-request-${technicalCalls + 1}.json')
          .writeAsString(
            jsonEncode({
              'prompt': jsonDecode(prompt),
              'instructions': instructions,
            }),
          );
      await File('${output.path}/technical-response-${++technicalCalls}.json')
          .writeAsString(jsonEncode(result));
    }
    if (props.containsKey('decision') || props.containsKey('approved')) {
      await File(
        '${output.path}/review-${props.containsKey('approved') ? 'rendered' : 'proposal'}.json',
      ).writeAsString(jsonEncode(result));
    }
    if ((schema['properties'] as Map).containsKey('boards')) {
      await File('${output.path}/storyboard-response-${++plans}.json')
          .writeAsString(jsonEncode(result));
    }
    return result;
  }
}

class _NoImages implements ReferenceImageAi {
  int availableCalls = 0, imageCalls = 0, regionCalls = 0;
  @override
  Future<bool> available() async {
    availableCalls++;
    return false;
  }

  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    imageCalls++;
    throw StateError('Image generation is disabled in this native-only review');
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async {
    regionCalls++;
    throw StateError('Image separation is disabled in this native-only review');
  }

  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}

void main({bool nativeHost = false}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'actual public Direct from audio workflow with a short operating request',
    () async {
      final outputDirectory = Directory(
        Platform.environment['TECHNICAL_REVIEW_OUTPUT'] ??
            'artifacts/qa/technical-styles/native-review',
      ).absolute;
      if (await outputDirectory.exists() &&
          !await outputDirectory.list().isEmpty) {
        throw StateError('Use an empty review output directory.');
      }
      final output = await outputDirectory.create(recursive: true);
      final support = Platform.environment['TECHNICAL_REVIEW_SUPPORT'];
      if (support == null) {
        throw StateError(
          'Set TECHNICAL_REVIEW_SUPPORT to the existing application support directory.',
        );
      }
      final sourceFile = File(
        Platform.environment['TECHNICAL_REVIEW_SOURCE'] ??
            (throw StateError(
              'Set TECHNICAL_REVIEW_SOURCE to an owned project copy.',
            )),
      );
      if (sourceFile.absolute.path ==
          File('${output.path}/project.mbsketch').absolute.path) {
        throw StateError('Use an independent output directory.');
      }
      final originalEncoding = await sourceFile.readAsString();
      final source = DoodleProject.decode(originalEncoding);
      final priorPaths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _ReviewPaths(output.path);
      final home = Directory('$support/Script Studio/codex');
      final ai = _ReviewPlanner(CodexRpcClient(home: home), output);
      final images = _NoImages();
      final speech = LocalWhisperTimingEngine(
        supportDirectory: output,
        modelPath: '$support/Scene Sync/ggml-large-v3-turbo-q5_0.bin',
        executablePath: nativeHost
            ? null
            : 'assets/native_tools/whisper/whisper-macos',
        nativeTest: !nativeHost,
      );
      final vectorizer = LocalReferenceVectorizer(supportDirectory: output),
          art = ArtworkStore();
      final editor = EditorCubit(art, project: source);
      final studio = StudioCubit(
        repository: FileStudioRepository(Directory('${output.path}/studio')),
        ai: ai,
        projectId: 'full-lesson-isolated-review',
        size: source.settings.size,
        artworks: art,
      );
      DirectorCubit? director;
      try {
        await art.loadHands();
        await studio.load();
        if (studio.state.connecting) {
          await studio.stream
              .firstWhere((s) => !s.connecting)
              .timeout(const Duration(seconds: 30));
        }
        expect(studio.state.connection.signedIn, true);
        await editor.rebuild();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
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
            technical: TechnicalBoardProduction(
              ai,
              TechnicalBoardComposer(art),
            ),
          ),
        );
        director = DirectorCubit(
          projectId: source.id,
          ai: ai,
          tools: tools,
          repository: FileDirectorRepository(
            Directory('${output.path}/conversation'),
          ),
          model: () => studio.state.model,
          effort: () => studio.state.effort,
        );
        await director.load();
        await director.loadProjectAudio();
        await director.attachProjectAudio();
        expect(director.state.error, isEmpty);
        await director.attachImage(
          DirectorImageRole.style,
          'Previously supplied style',
          await File(
            Platform.environment['TECHNICAL_REVIEW_STYLE'] ??
                (throw StateError(
                  'Set TECHNICAL_REVIEW_STYLE to the supplied style image.',
                )),
          ).readAsBytes(),
        );
        expect(director.state.error, isEmpty);
        final brief =
            Platform.environment['TECHNICAL_REVIEW_BRIEF'] ??
            'Explain this complete Git recording on one pubspec.yaml file board using editable YAML and pen drawing. Keep the original voice and order. The code is illustrative; use the new technical template without generated images.';
        const defaultRequest =
            'Automatically direct the selected audio: back up the original, rebuild scene timing and connected reference-style boards, preserve the original voice and review the result.';
        final request = arabicStrings[defaultRequest] ?? defaultRequest;
        await File('${output.path}/operating-request.txt')
            .writeAsString('$request\n$brief');
        final subscription = director.stream.listen((s) {
          if (s.stage.isNotEmpty) stdout.writeln(s.stage);
        });
        try {
          await director.directFromAudio('$request\n$brief', brief);
        } finally {
          await subscription.cancel();
        }
        expect(director.state.error, isEmpty);
        final results = [
          for (final message in director.state.session.messages)
            if (message.role == 'tool')
              jsonDecode(message.text) as Map<String, dynamic>,
        ];
        final productionResult = results.singleWhere(
          (r) => r['action'] == 'direct_video',
        );
        final resultData = Map<String, dynamic>.from(
          productionResult['result'],
        );
        await File('${output.path}/tool-result.json')
            .writeAsString(jsonEncode(resultData));
        expect(resultData['ok'], true, reason: '${resultData['reason']}');
        await File('${output.path}/public-workflow.json').writeAsString(
          jsonEncode({
            'publicDirectFromAudio': true,
            'brief': brief,
            'defaultRequest': request,
            'canonicalSpellingDictionarySupplied': false,
            'forcedOneBoardOneScene': brief.contains(
              'one pubspec.yaml file board',
            ),
            'manualWordTimingOrElementChanges': false,
            'actions': [
              for (final r in results)
                if (r['action'] != null) r['action'],
            ],
            'error': director.state.error,
          }),
        );
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        final produced = editor.state.project;
        await File('${output.path}/project.mbsketch')
            .writeAsString(produced.encode());
        expect(
          DoodleProject.decode(produced.encode()).encode(),
          produced.encode(),
        );
        final plan = await ProjectPlan.build(produced, art);
        expect(produced.scenes, isNotEmpty);
        expect(
          produced.scenes.every((s) => s.sourceJson[technicalBoardKey] is Map),
          true,
        );
        expect(
          produced.scenes
              .expand((s) => s.graphics)
              .any((g) => g.text?.contains('git:') == true),
          true,
        );
        expect(images.availableCalls, 0);
        expect(images.imageCalls, 0);
        expect(images.regionCalls, 0);
        final renderer = DoodleRenderer(art);
        for (final fraction in [.05, .18, .32, .48, .65, .8, .95, .999]) {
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
        editor.undo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        expect(identical(editor.state.project, source), true);
        editor.redo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        expect(editor.state.project.encode(), produced.encode());
        await File('${output.path}/validation.json').writeAsString(
          jsonEncode({
            'reviewSourceCommit':
                ?Platform.environment['TECHNICAL_REVIEW_COMMIT'],
            'nativeSandboxHost': nativeHost,
            'localTechnicalCandidate': true,
            'realFreshModelStoryPlan': true,
            'modelStoryPlanCalls': ai.plans,
            'approvedImageAndRegionReplay': false,
            'actualTechnicalPlanningCalls': ai.technicalCalls,
            'actualAllModelCalls': ai.allCalls,
            'inputTokens': ai.inputTokens,
            'outputTokens': ai.outputTokens,
            'imageAvailabilityCalls': images.availableCalls,
            'imageGenerationCalls': images.imageCalls,
            'imageRegionCalls': images.regionCalls,
            'newImageRequests': 0,
            'freshImageAndRegionInference': false,
            'realFreshWhisperTiming': true,
            'scenes': produced.scenes.length,
            'graphics': produced.scenes.fold<int>(
              0,
              (n, s) => n + s.graphics.length,
            ),
            'duration': plan.duration,
            'originalAudioSeconds': 34.02666666666667,
            'saveReopen': true,
            'undoRedo': true,
            'nativeVideoExportPending': true,
            'subjectiveAcceptance': false,
          }),
        );
        {
          final video = await ExportService().mp4(plan, renderer, (_) {});
          await File('${output.path}/video.mp4').writeAsBytes(video);
          final validation = File('${output.path}/validation.json');
          final data = jsonDecode(
            await validation.readAsString(),
          ) as Map<String, dynamic>;
          data['nativeVideoExportPending'] = false;
          await validation.writeAsString(jsonEncode(data));
        }
      } finally {
        expect(await sourceFile.readAsString(), originalEncoding);
        await director?.close();
        await images.close();
        await speech.close();
        await vectorizer.cancel();
        await studio.close();
        await editor.close();
        await art.dispose();
        PathProviderPlatform.instance = priorPaths;
      }
    },
    timeout: const Timeout(Duration(hours: 2)),
    skip: !const bool.fromEnvironment('TECHNICAL_STUDIO_REVIEW'),
  );
}
