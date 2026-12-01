import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

/// Read-only external cached-project qualification. It produces a separate QA
/// excerpt, not a new automatic production or a repair of missing experiments.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  Future<Uint8List> Function()? readInput;
  if (const bool.fromEnvironment('REAL_ARTWORK_PROBE')) {
    // Native chooser/AX interaction may enable the platform's application-wide
    // semantics handle. Acquire input before testWidgets records its baseline;
    // the ordinary leak assertion still checks all test-owned handles.
    setUpAll(() async {
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text('Select the preserved external QA project'),
            ),
          ),
        ),
      );
      const staged = String.fromEnvironment('REAL_PROJECT_INPUT');
      if (staged.isNotEmpty) {
        final temporary = (await getTemporaryDirectory()).path;
        expect(staged.startsWith('$temporary/independent-qa-inputs/'), true);
        readInput = File(staged).readAsBytes;
      } else {
        final selected = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: ['mbsketch'],
        ).timeout(const Duration(seconds: 90));
        expect(selected, isNotNull);
        readInput = selected!.readAsBytes;
      }
      debugPrint(
        'REAL_INPUT ${jsonEncode({'platformSemanticsEnabled': binding.platformDispatcher.semanticsEnabled, 'bindingSemanticsHandles': binding.debugOutstandingSemanticsHandles})}',
      );
    });
  }
  testWidgets(
    'bounded cached artwork and original first recording',
    (tester) async {
      final store = ArtworkStore();
      final progress = ValueNotifier<double>(0);
      final export = ExportService();
      final watch = Stopwatch()..start();
      void checkpoint(String stage) => debugPrint(
        'REAL_GPU ${jsonEncode({'stage': stage, 'pid': pid, 'elapsedMs': watch.elapsedMilliseconds, 'rssBytes': ProcessInfo.currentRss, 'platformSemanticsEnabled': binding.platformDispatcher.semanticsEnabled, 'bindingSemanticsHandles': binding.debugOutstandingSemanticsHandles})}',
      );
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text('Select the preserved external QA project'),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          checkpoint('before-read');
          final originalBytes = await readInput!();
          final originalHash = sha256.convert(originalBytes).toString();
          expect(
            originalHash,
            'f7a8924341f63dd24001935612962f4a6e6dad4c36ec55e9fecf8b4e0f909809',
            reason: 'Only the independently preserved cached review is qualified here.',
          );
          final source = DoodleProject.decode(utf8.decode(originalBytes));
          const complete = bool.fromEnvironment('REAL_AUDIO_COMPLETE');
          const prefixHD = bool.fromEnvironment('REAL_PREFIX_HD');
          final scene = source.scenes.first;
          final firstAudio = scene.audioClips.first;
          checkpoint('before-preparation');
          await store.loadHands();
          final excerpt = scene.copyWith(
            audioClips: [firstAudio],
            holdDuration: 0,
          );
          final drawing = await ScenePlan.build(
            excerpt,
            source.settings,
            store,
          );
          final audioEnd = firstAudio.start + firstAudio.duration;
          final hold = math.max(0.0, audioEnd - drawing.duration);
          // Keep the full first supplied recording and its existing trims/gain.
          // Exclude later recordings only in this independent QA excerpt.
          final project = complete
              ? source
              : source.copyWith(
                  settings: prefixHD
                      ? source.settings
                      : source.settings.copyWith(
                          videoWidth: 640,
                          videoHeight: 360,
                        ),
                  scenes: [excerpt.copyWith(holdDuration: hold)],
                );
          final plan = await ProjectPlan.build(project, store);
          final renderer = DoodleRenderer(store);
          if (complete) {
            final recordedSeconds = source.scenes
                .expand((s) => s.audioClips)
                .fold<double>(0, (sum, clip) => sum + clip.duration);
            expect(plan.duration, closeTo(recordedSeconds, 1e-6));
          } else {
            expect(plan.duration, lessThan(12));
            expect(
              plan.duration,
              closeTo(audioEnd, 1e-6),
              reason:
                  'The QA excerpt must retain the entire original recording.',
            );
          }
          checkpoint('after-preparation');
          runApp(
            MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: CustomPaint(
                            painter: ScenePainter(
                              renderer: renderer,
                              plan: plan,
                              time: plan.segments.first.end - .001,
                            ),
                          ),
                        ),
                      ),
                    ),
                    ValueListenableBuilder<double>(
                      valueListenable: progress,
                      builder: (_, value, _) =>
                          LinearProgressIndicator(value: value),
                    ),
                  ],
                ),
              ),
            ),
          );
          await WidgetsBinding.instance.endOfFrame.timeout(
            const Duration(seconds: 3),
          );
          final sampleTimes = complete
              ? [
                  for (final segment in plan.segments.where(
                    (s) => s.plan.graphics.isNotEmpty,
                  )) ...[
                    segment.contentStart + segment.plan.duration * .1,
                    segment.contentStart + segment.plan.duration * .5,
                    segment.end - .001,
                  ],
                ]
              : [0.0, .5, 1.0, 2.0, 4.0, 4.5, 6.0, 10.0];
          for (final time in sampleTimes) {
            final image = await renderer.frame(
              plan,
              time.clamp(0, plan.duration),
            );
            try {
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.rawStraightRgba,
              );
              expect(
                bytes!.lengthInBytes,
                project.settings.outputSize.width.round() *
                    project.settings.outputSize.height.round() *
                    4,
              );
            } finally {
              image.dispose();
            }
          }
          checkpoint('after-sampled-real-frames');
          if (const bool.fromEnvironment('REAL_AUDIO_EXPORT')) {
            // The measured full-HD throughput was14–15fps. Budget12fps plus
            //20seconds for codec close; do not mistake the former90s cap for a hang.
            final seconds = (exportFrameCount(plan) / 12).ceil() + 20;
            expect(seconds, lessThanOrEqualTo(210));
            debugPrint(
              'REAL_WORKLOAD ${jsonEncode({
                'frames': exportFrameCount(plan),
                'secondsBudget': seconds,
                'size': [project.settings.outputSize.width, project.settings.outputSize.height],
              })}',
            );
            final encoding = export.mp4(plan, renderer, (value) {
              progress.value = value;
              final frame = (value * exportFrameCount(plan)).round();
              if (frame % 60 == 0) checkpoint('export-frame-$frame');
            });
            late Uint8List encoded;
            try {
              encoded = await encoding.timeout(Duration(seconds: seconds));
            } on TimeoutException {
              export.cancelled = true;
              // Retain the renderer/store until owned codec/source cleanup ends.
              try {
                await encoding.timeout(const Duration(seconds: 5));
              } catch (_) {}
              rethrow;
            }
            final directory = await Directory(
              '${(await getTemporaryDirectory()).path}/mbsketch-native-real-proof',
            ).create(recursive: true);
            final file = File(
              '${directory.path}/${complete ? 'cached-complete' : 'first-recording'}-${DateTime.now().microsecondsSinceEpoch}.mp4',
            );
            await file.writeAsBytes(encoded, flush: true);
            debugPrint(
              'REAL_EXPORT ${jsonEncode({
                'path': file.path,
                'bytes': encoded.length,
                'expectedFrames': exportFrameCount(plan),
                'duration': plan.duration,
                'audioName': firstAudio.clip.name,
                'sourceAudioSeconds': firstAudio.duration,
                'allOriginalRecordings': complete,
                'outputSize': [project.settings.outputSize.width, project.settings.outputSize.height],
                'qaHoldSeconds': hold,
                'audioSHA256': sha256.convert(base64Decode(firstAudio.clip.data)).toString(),
                'originalProjectSHA256': originalHash,
                'scope': complete ? 'Complete independently preserved cached project at original resolution/timing/audio; not fresh AI production' : 'Independent first-recording cached-artwork excerpt; original source untouched; not fresh AI production',
              })}',
            );
            checkpoint('after-real-export');
          }
          expect(sha256.convert(await readInput!()).toString(), originalHash);
        });
      } finally {
        export.cancelled = true;
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(store.dispose);
        progress.dispose();
      }
    },
    timeout: const Timeout(Duration(seconds: 360)),
    skip: !const bool.fromEnvironment('REAL_ARTWORK_PROBE'),
  );
}
