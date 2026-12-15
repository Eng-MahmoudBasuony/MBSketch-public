import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_production.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine_io.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/studio_repository_io.dart';
import 'package:mbsketch/features/script_studio/data/studio_preferences.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_production.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/domain/director_example_qualification.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_example_qualification.dart';
import 'package:mbsketch/features/video_director/data/project_director_tools.dart';
import 'package:mbsketch/features/video_director/data/director_backup_io.dart';
import 'package:mbsketch/features/video_director/data/director_repository_io.dart';
import 'package:mbsketch/features/video_director/data/director_preparation_io.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/illustration_visual_direction.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';

import 'support/reference_region_replay.dart';
import 'support/review_budget_rpc.dart';
import 'support/review_storyboard_budget.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

/// Only the operating-system chooser is supplied a preapproved sandbox copy.
/// The real menu, attachment handler, decoder and director state still execute.
class _StylePicker extends FilePickerMemory {
  _StylePicker(this.style);
  final File style;
  int calls = 0;
  @override
  Future<List<PlatformFile>> pickFiles(
    PickerLocation location, {
    required List<String> extensions,
  }) async {
    if (location != PickerLocation.image) throw StateError('Unexpected picker');
    calls++;
    return [DarwinPlatformFile(name: 'Approved reference.png', uri: style.uri)];
  }
}

class _Planner extends LocalStudioAi {
  _Planner(super.rpc, this.output, {this.replayStory});
  final Directory output;
  final Map<String, dynamic>? replayStory;
  int calls = 0;
  int negativeUnitReviewCalls = 0;
  @override
  Future<Map<String, dynamic>> generate({
    required String model,
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    String effort = '',
    Uint8List? image,
    Duration responseTimeout = const Duration(minutes: 4),
  }) async {
    final index = ++calls;
    if (image != null) {
      await File('${output.path}/ai-$index-image.png')
          .writeAsBytes(image, flush: true);
    }
    await File('${output.path}/ai-$index-request.json').writeAsString(
      jsonEncode({
        'model': model,
        'instructions': instructions,
        'prompt': prompt,
        'imageAttached': image != null,
        'schema': schema,
      }),
    );
    final storyRequest =
        (schema['properties'] as Map).containsKey('boards') &&
        (schema['properties'] as Map).containsKey('corrections');
    final result = storyRequest && replayStory != null
        ? replayStory!
        : await super.generate(
            model: model,
            instructions: instructions,
            prompt: prompt,
            schema: schema,
            effort: effort,
            image: image,
            responseTimeout: responseTimeout,
          );
    await File('${output.path}/ai-$index-response.json')
        .writeAsString(jsonEncode(result));
    const boardBudget = int.fromEnvironment('TECHNICAL_UI_MAX_NEW_BOARDS');
    if (storyRequest && boardBudget > 0) {
      final audit = reviewStoryboardImageBudget(result, boardBudget);
      await File('${output.path}/storyboard-image-budget.json')
          .writeAsString(jsonEncode(audit), flush: true);
      if (audit['withinProvenUpperBound'] != true) {
        throw StateError(
          'QA stopped before images: the required image count is not proven '
          'within the authorized ceiling. The original plan is preserved.',
        );
      }
    }
    if (const bool.fromEnvironment('TECHNICAL_UI_NEGATIVE_UNIT_CHECK') &&
        negativeUnitReviewCalls == 0 &&
        image != null &&
        (schema['properties'] as Map).containsKey('reviewedPartIds') &&
        result['approved'] == true) {
      // Negative QA proposal only: the PNG and successful production regions
      // are immutable. Cut the separately explained fixture file's proposed
      // region and require the same live reviewer to reject lost lettering.
      final invalid = jsonDecode(prompt) as Map<String, dynamic>;
      final part = (invalid['parts'] as List).cast<Map>().singleWhere(
        (p) => (p['name'] as String).contains('pubspec.yaml'),
      );
      final crop = (part['crop'] as List).cast<num>().toList();
      part['crop'] = [crop[0], crop[1], crop[2] * .35, crop[3]];
      negativeUnitReviewCalls++;
      await File('${output.path}/qa-negative-unit-request.json').writeAsString(
        jsonEncode({
          'scope': 'Deliberately damaged proposal only, never applied to the product candidate.',
          'target': part['id'],
          'pngSHA256': sha256.convert(image).toString(),
          'prompt': invalid,
          'instructions': instructions,
        }),
      );
      final rejected = await super.generate(
        model: model,
        instructions: instructions,
        prompt: jsonEncode(invalid),
        schema: schema,
        effort: effort,
        image: image,
        responseTimeout: responseTimeout,
      );
      await File('${output.path}/qa-negative-unit-response.json')
          .writeAsString(jsonEncode(rejected));
      expect(
        rejected['approved'],
        false,
        reason: 'A separately explained named file with cut content cannot be approved as incidental folder detail.',
      );
      expect(rejected['issues'] as List, isNotEmpty);
    }
    return result;
  }
}

class _Images implements ReferenceImageAi {
  _Images(
    this.inner,
    this.output, {
    this.replayImage,
    this.replayRequest,
    this.replayRegionsRoot,
  });
  final ReferenceImageAi inner;
  final Directory output;
  final File? replayImage;
  final Map<String, dynamic>? replayRequest;
  final Directory? replayRegionsRoot;
  int calls = 0, regionsCalls = 0;
  int regionModelCalls = 0;
  @override
  Future<bool> available() => inner.available();
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    final index = ++calls;
    await File('${output.path}/image-$index-request.json').writeAsString(
      jsonEncode({
        'model': model,
        'prompt': prompt,
        'referenceSHA256': sha256.convert(reference).toString(),
        'targetSHA256': target == null
            ? null
            : sha256.convert(target).toString(),
      }),
    );
    final replay = replayImage;
    const correctionTarget = String.fromEnvironment(
      'TECHNICAL_UI_CORRECTION_TARGET_SHA256',
    );
    if (correctionTarget.isNotEmpty &&
        (target == null ||
            sha256.convert(target).toString() != correctionTarget)) {
      throw StateError(
        'This review permits only the declared rejected board target.',
      );
    }
    if (replay == null &&
        const int.fromEnvironment(
              'TECHNICAL_UI_IMAGE_LIMIT',
              defaultValue: 3,
            ) ==
            0) {
      // A zero-image resume must stop before even entering the image provider.
      await File(
        '${output.path}/image-provider-entry-blocked.json',
      ).writeAsString(jsonEncode({'attempt': index, 'providerEntered': false}));
      throw StateError('This review forbids entering the image provider.');
    }
    late final Uint8List bytes;
    if (replay != null) {
      const reviewPolicyDelta = bool.fromEnvironment(
        'TECHNICAL_UI_REVIEW_POLICY_DELTA',
      );
      String compositionRequest(String value) => reviewPolicyDelta
          ? value
                .replaceAll(directorVisualDirection, '')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim()
          : value;
      expect(
        compositionRequest(prompt),
        compositionRequest(replayRequest!['prompt'] as String),
        reason: 'A diagnostic may only review the same generated composition; the named owner-approved visual policy may be added explicitly, never content or reference changes.',
      );
      expect(
        sha256.convert(reference).toString(),
        replayRequest!['referenceSHA256'],
      );
      expect(
        target == null ? null : sha256.convert(target).toString(),
        replayRequest!['targetSHA256'],
      );
      bytes = await replay.readAsBytes();
    } else {
      bytes = await inner.generate(
        model: model,
        prompt: prompt,
        reference: reference,
        target: target,
      );
    }
    await File('${output.path}/image-$index.png').writeAsBytes(bytes);
    return bytes;
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async {
    final index = ++regionsCalls;
    late final List<Map<String, dynamic>> result;
    final saved = replayRegionsRoot;
    if (saved != null) {
      await File('${output.path}/region-request-observed.json').writeAsString(
        jsonEncode({
          'model': model,
          'normalizedInputSHA256': sha256.convert(image).toString(),
          'referenceSHA256': replayRequest!['referenceSHA256'],
        }),
      );
      try {
        final replay = await readReviewedRegionReplay(
          saved,
          model: model,
          image: image,
          referenceSHA256: replayRequest!['referenceSHA256'] as String,
        );
        result = replay.regions;
        await File('${output.path}/reused-regions-provenance.json')
            .writeAsString(jsonEncode(replay.provenance));
      } catch (error, stack) {
        await File('${output.path}/region-replay-error.json').writeAsString(
          jsonEncode({
            'type': error.runtimeType.toString(),
            'message': error.toString(),
            'stack': stack.toString(),
          }),
        );
        rethrow;
      }
    } else {
      regionModelCalls++;
      result = await inner.regions(model: model, image: image);
    }
    await File('${output.path}/regions-$index.json')
        .writeAsString(jsonEncode(result));
    return result;
  }

  @override
  Future<void> cancel() => inner.cancel();
  @override
  Future<void> close() => inner.close();
}

void main({bool nativeHost = false}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'normal director UI with empty brief and real multi-step narration',
    (tester) async {
      if (!nativeHost) {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      }
      final root = Directory(
        Platform.environment['TECHNICAL_UI_REVIEW_ROOT'] ??
            (throw StateError('Set the independent sandbox review root.')),
      );
      final output = Directory('${root.path}/output');
      if (await output.exists()) {
        throw StateError('Preserve the previous UI attempt.');
      }
      await output.create(recursive: true);
      final sourceFile = File('${root.path}/input.mbsketch'),
          style = File('${root.path}/style.png');
      final original = await sourceFile.readAsString();
      final source = DoodleProject.decode(original);
      const freshAudioOnly = bool.fromEnvironment(
        'TECHNICAL_UI_FRESH_AUDIO_ONLY',
      );
      final preparationDirectory = Directory(
        Platform.environment['TECHNICAL_UI_PREPARATION_ROOT'] ??
            '${root.path}/preparation',
      );
      if (freshAudioOnly) {
        expect(
          const bool.fromEnvironment('TECHNICAL_UI_NEGATIVE_UNIT_CHECK'),
          false,
        );
        expect(
          const bool.fromEnvironment('TECHNICAL_UI_REPLAY_CANDIDATE'),
          false,
        );
        expect(
          const bool.fromEnvironment('TECHNICAL_UI_EXPECT_PREPARATION_RESUME'),
          false,
        );
        expect(
          Platform.environment['TECHNICAL_UI_REPLAY_REGIONS_FROM'],
          isNull,
        );
        expect(Platform.environment['TECHNICAL_UI_REPLAY_FROM'], isNull);
        expect(await preparationDirectory.exists(), false);
        expect(
          source.scenes.every(
            (s) =>
                s.graphics.isEmpty &&
                s.cameras.isEmpty &&
                !s.sourceJson.containsKey(sceneSyncKey),
          ),
          true,
        );
      }
      final support = Directory(
        Platform.environment['TECHNICAL_REVIEW_SUPPORT'] ??
            (throw StateError('Set existing app-owned support directory.')),
      );
      final home = Directory('${support.path}/Script Studio/codex');
      final priorPaths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(output.path);
      const replayCandidate = bool.fromEnvironment(
        'TECHNICAL_UI_REPLAY_CANDIDATE',
      );
      final replayRoot = replayCandidate
          ? Directory(
              Platform.environment['TECHNICAL_UI_REPLAY_FROM'] ??
                  (throw StateError('Missing recorded candidate provenance.')),
            )
          : null;
      final textRpc = ReviewBudgetRpc(
        CodexRpcClient(home: home),
        limit: const int.fromEnvironment(
          'TECHNICAL_UI_TEXT_TURN_LIMIT',
          defaultValue: 1000,
        ),
        audit: File('${output.path}/text-rpc-budget.json'),
      );
      final planner = _Planner(
        textRpc,
        output,
        replayStory: replayRoot == null
            ? null
            : jsonDecode(
                await File('${replayRoot.path}/ai-1-response.json')
                    .readAsString(),
              ) as Map<String, dynamic>,
      );
      const imageLimit = int.fromEnvironment(
        'TECHNICAL_UI_IMAGE_LIMIT',
        defaultValue: 3,
      );
      const previousImages = int.fromEnvironment(
        'TECHNICAL_UI_PREVIOUS_IMAGES',
      );
      const totalImageReviewLimit = int.fromEnvironment(
        'TECHNICAL_UI_TOTAL_IMAGE_LIMIT',
        defaultValue: 3,
      );
      const expectPreparationResume = bool.fromEnvironment(
        'TECHNICAL_UI_EXPECT_PREPARATION_RESUME',
      );
      const expectBoardCorrection = bool.fromEnvironment(
        'TECHNICAL_UI_EXPECT_BOARD_CORRECTION',
      );
      const expectExampleQualification = bool.fromEnvironment(
        'TECHNICAL_UI_EXPECT_EXAMPLE_QUALIFICATION',
      );
      if (expectExampleQualification) {
        expect(expectPreparationResume, true);
        expect(
          expectBoardCorrection || freshAudioOnly || replayCandidate,
          false,
        );
        expect(imageLimit, 0);
      }
      if (expectBoardCorrection) {
        expect(expectPreparationResume, true);
        expect(freshAudioOnly || replayCandidate, false);
        expect(imageLimit, 1);
        expect(
          const String.fromEnvironment('TECHNICAL_UI_CORRECTION_TARGET_SHA256'),
          isNotEmpty,
        );
      }
      expect(
        imageLimit,
        inInclusiveRange(
          replayCandidate || expectPreparationResume ? 0 : 1,
          totalImageReviewLimit,
        ),
      );
      expect(totalImageReviewLimit, inInclusiveRange(1, 100));
      expect(
        imageLimit + previousImages,
        lessThanOrEqualTo(totalImageReviewLimit),
      );
      final imageRpc = ReviewBudgetRpc(
        CodexRpcClient(home: home, imageGeneration: true),
        limit: imageLimit,
        audit: File('${output.path}/image-rpc-budget.json'),
      );
      final images = _Images(
        CodexReferenceImageAi(
          imageRpc,
          home: home,
          segmenter: planner,
          regionPurpose: ReferenceRegionPurpose.completeTeachingUnits,
        ),
        output,
        replayImage: replayRoot == null
            ? null
            : File('${replayRoot.path}/image-1.png'),
        replayRequest: replayRoot == null
            ? null
            : jsonDecode(
                await File('${replayRoot.path}/image-1-request.json')
                    .readAsString(),
              ) as Map<String, dynamic>,
        replayRegionsRoot:
            Platform.environment['TECHNICAL_UI_REPLAY_REGIONS_FROM'] == null
            ? null
            : Directory(
                Platform.environment['TECHNICAL_UI_REPLAY_REGIONS_FROM']!,
              ),
      );
      final speech = LocalWhisperTimingEngine(
        supportDirectory: output,
        modelPath: '${support.path}/Scene Sync/ggml-large-v3-turbo-q5_0.bin',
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
        ai: planner,
        preferences: PreferencesStudioStore(),
        projectId: '${source.id}:fresh-ui-review',
        size: source.settings.size,
        artworks: art,
      );
      final waveforms = WaveformRepository();
      final tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: speech,
        waveforms: waveforms,
        save: () async => true,
        export: () async {},
        preparations: FileDirectorPreparationRepository(preparationDirectory),
        backups: FileDirectorBackupStore(
          Directory('${output.path}/original-backups'),
        ),
        visualProduction: ReferenceProduction(
          planner: planner,
          images: images,
          vectorizer: vectorizer,
          technical: TechnicalBoardProduction(
            planner,
            TechnicalBoardComposer(art),
          ),
        ),
      );
      final director = DirectorCubit(
        projectId: source.id,
        ai: planner,
        tools: tools,
        repository: FileDirectorRepository(
          Directory('${output.path}/conversation'),
        ),
        model: () => studio.state.model,
        effort: () => studio.state.effort,
      );
      final audio = AudioPlayback(), picker = _StylePicker(style);
      final boundary = GlobalKey();
      final exportProgress = ValueNotifier<double?>(null);
      final clock = Stopwatch()..start();
      final stageEvents = <Map<String, dynamic>>[];
      final stageSubscription = director.stream.listen((state) {
        if (stageEvents.isEmpty || stageEvents.last['stage'] != state.stage) {
          stageEvents.add({
            'seconds': clock.elapsedMilliseconds / 1000,
            'stage': state.stage,
            'busy': state.busy,
          });
        }
      });
      final states = <Map<String, dynamic>>[];
      var snapshotIndex = 0;
      final validation = <String, dynamic>{
        'nativeHost': nativeHost,
        'mountedNormalDialog': true,
        'brief': '',
        'forcedOneBoard': false,
        'manualWordTimingOrTranscriptCorrections': false,
        'osStyleChooserSuppliedApprovedPath': true,
        'freshPlanningAndImageServices':
            !replayCandidate && !expectPreparationResume,
        'diagnosticSavedRegionsReplay': images.replayRegionsRoot != null,
        'productPreparationResumeExpected': expectPreparationResume,
        'singleRejectedBoardCorrectionExpected': expectBoardCorrection,
        'nativeExampleQualificationExpected': expectExampleQualification,
        'freshAudioOnly': freshAudioOnly,
        'diagnosticNegativeUnitReviewEnabled': const bool.fromEnvironment(
          'TECHNICAL_UI_NEGATIVE_UNIT_CHECK',
        ),
        'pilotReplayed': replayCandidate,
        'diagnosticSavedStoryboardAndImageReplay': replayCandidate,
        'reviewOwnerVisualPolicyDelta': const bool.fromEnvironment(
          'TECHNICAL_UI_REVIEW_POLICY_DELTA',
        ),
        'newImageRpcDisabled': imageLimit == 0,
        'imageRequestCeiling': imageLimit,
        'previousAttemptImageRequests': previousImages,
        'authorizedTotalImageReviewLimit': totalImageReviewLimit,
        'subjectiveAcceptance': false,
      };
      Future<void> snapshot(String action) async {
        await tester.pump();
        final button = find.byKey(const ValueKey('director-automatic'));
        final input = tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const ValueKey('director-input')),
            matching: find.byType(TextField),
          ),
        );
        final state = {
          'action': action,
          'seconds': clock.elapsedMilliseconds / 1000,
          'busy': director.state.busy,
          'stage': director.state.stage,
          'error': director.state.error,
          'intent': director.state.intent.name,
          'loaded': director.state.loaded,
          'speechReady': director.state.speechReady,
          'audioChoices': director.state.audioChoices.length,
          'selectedAudioSceneIds': director.state.selectedAudioSceneIds
              .toList(),
          'input': input.controller!.text,
          'recording': director.state.recordingName,
          'automaticEnabled':
              button.evaluate().isNotEmpty &&
              tester.widget<OutlinedButton>(button).onPressed != null,
        };
        states.add(state);
        await File('${output.path}/ui-states.json')
            .writeAsString(jsonEncode(states));
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final screenshot = await render.toImage();
        try {
          final data = (await screenshot.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File('${output.path}/ui-${++snapshotIndex}.png')
              .writeAsBytes(data.buffer.asUint8List());
        } finally {
          screenshot.dispose();
        }
        // Never log credentials, raw RPC events or embedded media.
        stdout.writeln('UI REVIEW: $action | ${director.state.stage}');
      }

      Future<void> until(bool Function() done, Duration timeout) async {
        final end = DateTime.now().add(timeout);
        while (!done()) {
          if (director.state.error.isNotEmpty) {
            throw StateError('Director UI error: ${director.state.error}');
          }
          if (DateTime.now().isAfter(end)) {
            throw TimeoutException('UI review wait');
          }
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
        }
        await tester.pump();
      }

      try {
        final audioPreflight = await tester.runAsync(() async {
          await art.loadHands();
          await editor.rebuild();
          final plan = await ProjectPlan.build(source, art);
          final clips = source.scenes.single.audioClips;
          final audioEnd = clips
              .map((c) => c.start + c.duration)
              .reduce((a, b) => a > b ? a : b);
          final decoded = <double>[];
          if (freshAudioOnly) {
            for (final clip in clips) {
              decoded.add((await waveforms.load(clip.clip.data)).duration);
            }
          }
          return (
            duration: plan.duration,
            audioEnd: audioEnd,
            clips: clips,
            decoded: decoded,
          );
        });
        // runAsync reports asynchronous test errors without necessarily stopping
        // its caller. Keep this generation barrier in the test body itself.
        expect(audioPreflight, isNotNull);
        final preflight = audioPreflight!;
        expect(
          preflight.duration,
          closeTo(preflight.audioEnd, .001),
          reason:
              'The independent audio-only QA scene must cover its recordings.',
        );
        if (freshAudioOnly) {
          expect(preflight.clips, hasLength(6));
          expect(preflight.audioEnd, closeTo(122.666666667, .001));
          for (var i = 0; i < preflight.clips.length; i++) {
            expect(
              preflight.decoded[i],
              closeTo(preflight.clips[i].sourceDuration, .04),
            );
          }
        }
        validation['audioPreflight'] = {
          'clipCount': preflight.clips.length,
          'planDuration': preflight.duration,
          'audioEnd': preflight.audioEnd,
          'nativeDecodedDurations': preflight.decoded,
          'textTurnsBeforeGeneration': textRpc.snapshot,
          'imageTurnsBeforeGeneration': imageRpc.snapshot,
        };
        await File(
          '${output.path}/audio-preflight.json',
        ).writeAsString(jsonEncode(validation['audioPreflight']), flush: true);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (_, child) => RepaintBoundary(
              key: boundary,
              child: Stack(
                children: [
                  child!,
                  ValueListenableBuilder<double?>(
                    valueListenable: exportProgress,
                    builder: (_, value, _) => value == null
                        ? const SizedBox.shrink()
                        : Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: LinearProgressIndicator(value: value),
                          ),
                  ),
                ],
              ),
            ),
            home: VideoDirectorDialog(
              director: director,
              studio: studio,
              editor: editor,
              picker: picker,
              audio: audio,
            ),
          ),
        );
        await until(
          () =>
              director.state.loaded &&
              studio.state.loaded &&
              !studio.state.connecting &&
              !editor.state.busy,
          const Duration(seconds: 45),
        );
        expect(studio.state.connection.signedIn, true);
        const reviewEffort = String.fromEnvironment('TECHNICAL_UI_EFFORT');
        if (reviewEffort.isNotEmpty) {
          expect(
            studio.state.connection.efforts[studio.state.model],
            contains(reviewEffort),
          );
          studio.selectEffort(reviewEffort);
          await tester.pump();
        }
        validation['planningModel'] = studio.state.model;
        validation['planningEffort'] = studio.state.effort;
        await snapshot('dialog-ready');
        await tester.tap(find.text('إنشاء وتعديل'));
        await tester.pump();
        await snapshot('create-and-edit-selected');
        await tester.tap(find.byKey(const ValueKey('director-project-audio')));
        await until(
          () => find
              .byKey(const ValueKey('director-use-selected-audio'))
              .evaluate()
              .isNotEmpty,
          const Duration(seconds: 15),
        );
        expect(director.state.audioChoices, isNotEmpty);
        if (freshAudioOnly) {
          final offeredClips = director.state.audioChoices
              .expand((choice) => choice.clips)
              .toList();
          expect(offeredClips, hasLength(6));
          expect(
            offeredClips.fold<double>(0, (sum, clip) => sum + clip.duration),
            closeTo(preflight.audioEnd, .001),
          );
          validation['audioChoicesPreflight'] = {
            'clipCount': offeredClips.length,
            'seconds': offeredClips.fold<double>(
              0,
              (sum, clip) => sum + clip.duration,
            ),
          };
        }
        await snapshot('project-audio-choices-open');
        for (final choice in director.state.audioChoices) {
          if (!director.state.selectedAudioSceneIds.contains(choice.scene.id)) {
            await tester.tap(
              find.byKey(ValueKey('director-audio-scene-${choice.scene.id}')),
            );
            await tester.pump();
          }
        }
        await tester.tap(
          find.byKey(const ValueKey('director-use-selected-audio')),
        );
        await snapshot('selected-audio-confirmed');
        await until(
          () => director.state.recordingName.isNotEmpty && !director.state.busy,
          const Duration(minutes: 4),
        );
        await snapshot('project-audio-attached-through-picker');
        await tester.tap(find.byKey(const ValueKey('director-attach-image')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('إرفاق مرجع الستايل'));
        await until(
          () => director.state.references.isNotEmpty && !director.state.busy,
          const Duration(seconds: 30),
        );
        expect(picker.calls, 1);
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
          isEmpty,
        );
        await snapshot('ready-to-direct-empty-brief');
        await File('${output.path}/usage-before.json').writeAsString(
          jsonEncode(await planner.rpc.request('account/rateLimits/read', {})),
        );
        expect(
          tester
              .widget<OutlinedButton>(
                find.descendant(
                  of: find.byKey(const ValueKey('director-automatic')),
                  matching: find.byType(OutlinedButton),
                ),
              )
              .onPressed,
          isNotNull,
        );
        await tester.tap(find.byKey(const ValueKey('director-automatic')));
        await until(() => director.state.busy, const Duration(seconds: 5));
        await snapshot('actual-automatic-button-pressed');
        var stage = director.state.stage;
        final end = DateTime.now().add(const Duration(minutes: 35));
        while (director.state.busy) {
          await tester.pump(const Duration(milliseconds: 200));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)),
          );
          if (director.state.stage != stage) {
            stage = director.state.stage;
            await snapshot('production-stage');
          }
          if (DateTime.now().isAfter(end)) {
            throw TimeoutException('Production review bounded wait');
          }
        }
        await snapshot('production-returned');
        validation['directorError'] = director.state.error;
        await File('${output.path}/conversation.json').writeAsString(
          jsonEncode(
            director.state.session.messages.map((m) => m.toJson()).toList(),
          ),
        );
        expect(director.state.error, isEmpty);
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        final produced = editor.state.project;
        await File('${output.path}/project.mbsketch')
            .writeAsString(produced.encode());
        await File('${output.path}/conversation.json').writeAsString(
          jsonEncode(
            director.state.session.messages.map((m) => m.toJson()).toList(),
          ),
        );
        final results = [
          for (final message in director.state.session.messages)
            if (message.role == 'tool') jsonDecode(message.text) as Map,
        ];
        final tool = results.singleWhere((r) => r['action'] == 'direct_video');
        final result = tool['result'] as Map;
        validation['directVideoResult'] = result;
        expect(result['ok'], true, reason: '${result['reason']}');
        if (expectPreparationResume) {
          expect(result['reusedReviewedStoryboard'], true);
          expect(result['reusedReviewedBoardIds'] as List, isNotEmpty);
          if (expectBoardCorrection) {
            expect(images.calls, 1);
            expect(images.regionsCalls, 1);
            expect(imageRpc.counts['turn/start'] ?? 0, 1);
          } else {
            expect(images.calls, 0);
            expect(images.regionsCalls, 0);
            expect(imageRpc.counts['turn/start'] ?? 0, 0);
          }
        }
        expect(produced.scenes, isNotEmpty);
        if (!freshAudioOnly) {
          expect(
            produced.scenes.length,
            greaterThan(1),
            reason: 'A genuine multi-scene result is required.',
          );
        }
        expect(
          DoodleProject.decode(produced.encode()).encode(),
          produced.encode(),
        );
        final plan = await ProjectPlan.build(produced, art);
        if (expectExampleQualification) {
          final qualified = produced.scenes
              .where(
                (scene) => scene.graphics.any(isDirectorExampleQualification),
              )
              .toList();
          expect(qualified, isNotEmpty);
          await tester.runAsync(() async {
            for (final entry in qualified.indexed) {
              await verifyDirectorExampleQualificationTiming(
                scene: entry.$2,
                settings: produced.settings,
                art: art,
                active: () => true,
              );
              final sample = await ProjectPlan.build(
                produced.copyWith(scenes: [entry.$2]),
                art,
              );
              for (final time in [0.0, sample.duration]) {
                final frame = await DoodleRenderer(art).frame(
                  sample,
                  time,
                  scale: 480 / produced.settings.size.width,
                );
                try {
                  final bytes = (await frame.toByteData(
                    format: ui.ImageByteFormat.png,
                  ))!;
                  await File(
                    '${output.path}/qualification-${entry.$1}-${time == 0 ? 'opening' : 'final'}.png',
                  ).writeAsBytes(bytes.buffer.asUint8List());
                } finally {
                  frame.dispose();
                }
              }
            }
            final sceneIndex = produced.scenes.indexOf(qualified.first);
            final scene = qualified.first;
            final caption = scene.graphics.firstWhere(
              isDirectorExampleQualification,
            );
            final changed = caption.copyWith(
              text: caption.text!.contains('مثال')
                  ? 'مثال توضيحي\nللمجلدات'
                  : 'Example\nfile structure',
            );
            final scenes = [...produced.scenes];
            scenes[sceneIndex] = scene.copyWith(
              graphics: [
                for (final g in scene.graphics)
                  if (g.id == caption.id) changed else g,
              ],
            );
            editor.change(produced.copyWith(scenes: scenes));
            if (editor.state.busy) {
              await editor.stream.firstWhere((s) => !s.busy);
            }
            final edited = editor.state.project.encode();
            final file = File(
              '${output.path}/native-qualification-edit.mbsketch',
            );
            await file.writeAsString(edited, flush: true);
            final reopened = DoodleProject.decode(await file.readAsString());
            expect(reopened.encode(), edited);
            final reopenedEditor = EditorCubit(art, project: reopened);
            try {
              await reopenedEditor.rebuild();
              expect(
                reopenedEditor.state.project.scenes[sceneIndex].graphics
                    .firstWhere((g) => g.id == caption.id)
                    .text,
                changed.text,
              );
              await verifyDirectorExampleQualificationTiming(
                scene: reopenedEditor.state.project.scenes[sceneIndex],
                settings: produced.settings,
                art: art,
                active: () => true,
              );
            } finally {
              await reopenedEditor.close();
            }
            editor.undo();
            if (editor.state.busy) {
              await editor.stream.firstWhere((s) => !s.busy);
            }
            expect(editor.state.project.encode(), produced.encode());
            editor.redo();
            if (editor.state.busy) {
              await editor.stream.firstWhere((s) => !s.busy);
            }
            expect(editor.state.project.encode(), edited);
            editor.undo();
            if (editor.state.busy) {
              await editor.stream.firstWhere((s) => !s.busy);
            }
            expect(editor.state.project.encode(), produced.encode());
          });
          validation['nativeQualificationChecks'] = {
            'qualifiedVisits': qualified.length,
            'actualSharedPlanOpeningTiming': true,
            'openingAndFinal480FramesSaved': true,
            'editableTextSavedAndReopenedInNativeEditor': true,
            'undoRedoRestoresExactProject': true,
            'sourceRegionCheckpointNotUsedForNativeOverlay': true,
          };
        }
        validation.addAll({
          'scenes': produced.scenes.length,
          'duration': plan.duration,
          'saveReopen': true,
          'inputSHA256': sha256.convert(utf8.encode(original)).toString(),
        });
        final beats = <Map<String, dynamic>>[];
        final renderer = DoodleRenderer(art);
        final connectorBeats = <Map<String, dynamic>>[];
        for (final (sceneIndex, segment) in plan.segments.indexed) {
          for (final step in segment.plan.graphics) {
            final link = step.graphic.sourceJson['FlutterConnection'];
            if (link is! Map) continue;
            final endpoints = [
              for (final id in [link['from'], link['to']])
                segment.plan.graphics.singleWhere((g) => g.graphic.id == id),
            ];
            final endpointsEnd = endpoints
                .map((g) => g.start + g.duration)
                .reduce((a, b) => a > b ? a : b);
            expect(
              step.start + syncTimeTolerance,
              greaterThanOrEqualTo(endpointsEnd),
            );
            final record = <String, dynamic>{
              'sceneIndex': sceneIndex,
              'scene': segment.plan.scene.name,
              'graphicId': step.graphic.id,
              'name': step.graphic.name,
              'from': link['from'],
              'to': link['to'],
              'endpoints': [
                for (final g in endpoints)
                  {
                    'id': g.graphic.id,
                    'start': segment.contentStart + g.start,
                    'end': segment.contentStart + g.start + g.duration,
                  },
              ],
              'start': segment.contentStart + step.start,
              'end': segment.contentStart + step.start + step.duration,
              'alreadyPresentOnReturn': step.duration == 0,
              'frames': <Map<String, dynamic>>[],
            };
            connectorBeats.add(record);
            if (step.duration == 0) continue;
            final times = {
              'before': (segment.contentStart + endpointsEnd - .15).clamp(
                0.0,
                plan.duration,
              ),
              'during': (segment.contentStart + step.start + step.duration / 2)
                  .clamp(0.0, plan.duration),
              'after': (segment.contentStart + step.start + step.duration + .1)
                  .clamp(0.0, plan.duration),
            };
            for (final entry in times.entries) {
              final frame = await renderer.frame(
                plan,
                entry.value.toDouble(),
                scale: .5,
              );
              try {
                final bytes = (await frame.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!;
                final name =
                    'connector-${connectorBeats.length}-${entry.key}.png';
                await File('${output.path}/$name')
                    .writeAsBytes(bytes.buffer.asUint8List());
                (record['frames'] as List).add({
                  'kind': entry.key,
                  'time': entry.value,
                  'file': name,
                });
              } finally {
                frame.dispose();
              }
            }
          }
        }
        await File('${output.path}/connector-beats.json')
            .writeAsString(jsonEncode(connectorBeats));
        validation['nativeConnectorBeats'] = connectorBeats.length;
        var sceneOffset = 0.0;
        for (final scene in produced.scenes) {
          var cursor = 0.0;
          for (final g in scene.graphics.where((g) => g.visible)) {
            final start = cursor + g.delay;
            cursor = start + g.duration;
            if (g.name == 'Source emphasis' || g.name == 'تمييز الكود') {
              beats.add({
                'scene': scene.name,
                'graphic': g.name,
                'group': g.groupId,
                'start': start,
                'duration': g.duration,
                'speechCue': g.sourceJson[graphicSyncKey],
              });
              for (final delta in [-.15, .35]) {
                final image = await renderer.frame(
                  plan,
                  (sceneOffset + start + delta).clamp(0, plan.duration),
                  scale: .5,
                );
                try {
                  final bytes = (await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  ))!;
                  await File(
                    '${output.path}/highlight-${beats.length}-${delta < 0 ? 'before' : 'after'}.png',
                  ).writeAsBytes(bytes.buffer.asUint8List());
                } finally {
                  image.dispose();
                }
              }
            }
          }
          sceneOffset = plan.segments[produced.scenes.indexOf(scene)].end;
        }
        await File('${output.path}/highlight-beats.json')
            .writeAsString(jsonEncode(beats));
        validation['phraseHighlightBeats'] = beats.length;
        editor.undo();
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        expect(editor.state.project.encode(), source.encode());
        editor.redo();
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        expect(editor.state.project.encode(), produced.encode());
        validation['undoRedo'] = true;
        // Exercise a real document edit after production, rather than only
        // undoing the production transaction itself. Scene.copyWith uses the
        // same connector resolution and document history as the editor.
        final connectedIndex = produced.scenes.indexWhere(
          (scene) => scene.graphics.any(
            (graphic) => graphic.sourceJson['FlutterConnection'] is Map,
          ),
        );
        final editableIndex = connectedIndex >= 0
            ? connectedIndex
            : produced.scenes.indexWhere(
                (scene) => scene.graphics.any(
                  (g) => g.visible && !g.locked && !g.isGeneratedSpeechEmphasis,
                ),
              );
        expect(editableIndex, greaterThanOrEqualTo(0));
        final editableScene = produced.scenes[editableIndex];
        final connector = editableScene.graphics
            .where((graphic) => graphic.sourceJson['FlutterConnection'] is Map)
            .firstOrNull;
        final link = connector?.sourceJson['FlutterConnection'] as Map?;
        final endpoint = link == null
            ? editableScene.graphics.firstWhere(
                (g) => g.visible && !g.locked && !g.isGeneratedSpeechEmphasis,
              )
            : editableScene.graphics.singleWhere((g) => g.id == link['from']);
        final editedScene = editableScene.copyWith(
          graphics: [
            for (final graphic in editableScene.graphics)
              if (graphic.id == endpoint.id)
                graphic.copyWith(y: graphic.y + graphic.height * .05)
              else
                graphic,
          ],
        );
        if (connector != null) {
          final editedConnector = editedScene.graphics.singleWhere(
            (g) => g.id == connector.id,
          );
          expect(editedConnector.svg, isNot(connector.svg));
        }
        final editedScenes = [...produced.scenes];
        editedScenes[editableIndex] = editedScene;
        editor.change(produced.copyWith(scenes: editedScenes));
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        expect(editor.state.error, isNull);
        final edited = editor.state.project.encode();
        expect(edited, isNot(produced.encode()));
        await File('${output.path}/edited-project.mbsketch')
            .writeAsString(edited);
        expect(
          DoodleProject.decode(
            await File('${output.path}/edited-project.mbsketch').readAsString(),
          ).encode(),
          edited,
        );
        editor.undo();
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        expect(editor.state.project.encode(), produced.encode());
        editor.redo();
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        expect(editor.state.project.encode(), edited);
        editor.undo();
        await until(() => !editor.state.busy, const Duration(seconds: 30));
        expect(editor.state.project.encode(), produced.encode());
        validation['localEndpointEdit'] = {
          'sceneId': editableScene.id,
          'endpointId': endpoint.id,
          'connectorId': connector?.id,
          'connectorTestApplicable': connector != null,
          'connectorRerouted': connector != null,
          'saveReopen': true,
          'undoRedo': true,
          'originalProductionRestoredForExport': true,
        };
        exportProgress.value = 0;
        await tester.runAsync(() async {
          final video = await ExportService().mp4(
            plan,
            renderer,
            (progress) => exportProgress.value = progress,
          );
          await File('${output.path}/video.mp4').writeAsBytes(video);
        });
        validation['nativeVideoExport'] = true;
      } finally {
        await stageSubscription.cancel();
        await File('${output.path}/director-stages.json')
            .writeAsString(jsonEncode(stageEvents));
        await File('${output.path}/project-at-stop.mbsketch')
            .writeAsString(editor.state.project.encode());
        validation['projectUnchangedAtStop'] =
            editor.state.project.encode() == source.encode();
        if (boundary.currentContext != null) {
          await snapshot('final-ui-state');
        }
        validation.addAll({
          'lastDirectorState': {
            'busy': director.state.busy,
            'error': director.state.error,
            'stage': director.state.stage,
            'speechReady': director.state.speechReady,
            'audioChoices': director.state.audioChoices.length,
            'selectedAudioSceneIds': director.state.selectedAudioSceneIds
                .toList(),
          },
          'seconds': clock.elapsedMilliseconds / 1000,
          'modelCalls': planner.calls + planner.negativeUnitReviewCalls,
          'negativeUnitReviewCalls': planner.negativeUnitReviewCalls,
          'inputTokens': planner.inputTokens,
          'outputTokens': planner.outputTokens,
          'imageGenerateCalls': images.calls,
          'imageRegionCalls': images.regionsCalls,
          'regionModelCalls': images.regionModelCalls,
          'imageRpcCounts': imageRpc.counts,
          'textRpcBudget': textRpc.snapshot,
          'imageRpcBudget': imageRpc.snapshot,
          'inputUnchanged': await sourceFile.readAsString() == original,
        });
        try {
          await File('${output.path}/usage-after.json').writeAsString(
            jsonEncode(
              await planner.rpc.request('account/rateLimits/read', {}),
            ),
          );
        } catch (_) {
          validation['usageAfterUnavailable'] = true;
        }
        await File('${output.path}/validation.json')
            .writeAsString(jsonEncode(validation));
        await tester.pumpWidget(const SizedBox());
        exportProgress.dispose();
        await tester.runAsync(() async {
          await director.close();
          await images.close();
          await audio.dispose();
          await speech.close();
          await vectorizer.cancel();
          await studio.close();
          await editor.close();
          await art.dispose();
        });
        PathProviderPlatform.instance = priorPaths;
      }
    },
    timeout: const Timeout(Duration(hours: 1)),
    skip: !const bool.fromEnvironment('TECHNICAL_STUDIO_UI_REVIEW'),
  );
}
