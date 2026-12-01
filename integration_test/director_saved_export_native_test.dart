import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:mbsketch/core/rendering/export_timeline.dart';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

/// Export an already committed QA result in a new native process. This does not
/// rerun or replace automatic direction, model review, or subjective acceptance.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // A native encoder runs between real UI frames in the application. The live
  // host must service progress frames during runAsync, rather than withholding
  // them until the test's next pump (which retains native/GPU resources).
  binding.framePolicy =
      const bool.fromEnvironment('DIRECTOR_DIAGNOSTIC_FADE_POINTERS')
      ? LiveTestWidgetsFlutterBindingFramePolicy.fadePointers
      : LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets(
    'native export of unchanged saved director result without inference',
    (tester) async {
      final root = Directory(
        Platform.environment['DIRECTOR_SAVED_EXPORT_ROOT']!,
      );
      final input = File('${root.path}/project.mbsketch');
      final output = Directory('${root.path}/export-only');
      expect(
        await output.exists(),
        false,
        reason: 'Keep previous export evidence.',
      );
      await output.create();
      final bytes = await input.readAsBytes();
      final inputSHA256 = sha256.convert(bytes).toString();
      expect(inputSHA256, Platform.environment['DIRECTOR_SAVED_EXPORT_SHA256']);
      final art = ArtworkStore(), export = ExportService();
      final images = Set<ui.Image>.identity();
      final pictures = Set<ui.Picture>.identity();
      final priorImageCreate = ui.Image.onCreate,
          priorImageDispose = ui.Image.onDispose;
      final priorPictureCreate = ui.Picture.onCreate,
          priorPictureDispose = ui.Picture.onDispose;
      ui.Image.onCreate = (image) {
        images.add(image);
        priorImageCreate?.call(image);
      };
      ui.Image.onDispose = (image) {
        images.remove(image);
        priorImageDispose?.call(image);
      };
      ui.Picture.onCreate = (picture) {
        pictures.add(picture);
        priorPictureCreate?.call(picture);
      };
      ui.Picture.onDispose = (picture) {
        pictures.remove(picture);
        priorPictureDispose?.call(picture);
      };
      final phases = <Map<String, Object?>>[];
      final progress = ValueNotifier<double?>(0);
      final report = <String, Object?>{
        'classification': 'Independent native export of actual saved production; no AI or source/region/word/timing edits; not whole UI acceptance',
        'modelCalls': 0,
        'imageCalls': 0,
        'pid': pid,
        'inputSHA256': inputSHA256,
        'result': 'incomplete',
        'subjectiveListeningAcceptance': false,
      };
      Future<void> checkpoint(String stage) async {
        report['stage'] = stage;
        report['rssBytes'] = ProcessInfo.currentRss;
        phases.add({
          'stage': stage,
          'rssBytes': ProcessInfo.currentRss,
          'openImages': images.length,
          'openImagePixels': images.fold<int>(
            0,
            (sum, image) => sum + image.width * image.height,
          ),
          'openPictures': pictures.length,
          'timestampUTC': DateTime.now().toUtc().toIso8601String(),
        });
        await File('${output.path}/phases.json')
            .writeAsString(jsonEncode(phases));
        await File('${output.path}/validation.json')
            .writeAsString(jsonEncode(report));
      }

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ValueListenableBuilder<double?>(
                  valueListenable: progress,
                  builder: (_, value, _) =>
                      CircularProgressIndicator(value: value),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await checkpoint('before-preparation');
          final project = DoodleProject.decode(utf8.decode(bytes));
          final plan = await ProjectPlan.build(project, art);
          await art.loadHands();
          report.addAll({
            'duration': plan.duration,
            'outputSize': [
              project.settings.outputSize.width,
              project.settings.outputSize.height,
            ],
            'projectUUID': project.id,
            'scenes': [
              for (final segment in plan.segments)
                {
                  'id': segment.plan.scene.id,
                  'name': segment.plan.scene.name,
                  'contentStart': segment.contentStart,
                  'end': segment.end,
                  'graphics': segment.plan.graphics.length,
                },
            ],
          });
          await checkpoint('prepared');
          if (const bool.fromEnvironment('DIRECTOR_SAVED_RENDER_ONLY')) {
            final service = await developer.Service.getInfo();
            await File('${output.path}/vm-service.json').writeAsString(
              jsonEncode({'uri': service.serverUri?.toString(), 'pid': pid}),
            );
            await Future<void>.delayed(const Duration(seconds: 3));
          }
          if (const bool.fromEnvironment('DIRECTOR_SAVED_RENDER_ONLY')) {
            const probeFrames = int.fromEnvironment(
              'DIRECTOR_RENDER_PROBE_FRAMES',
              defaultValue: 48,
            );
            expect(probeFrames, inInclusiveRange(1, 120));
            var count = 0;
            for (final sample in exportSamples(plan).take(probeFrames)) {
              final image = await DoodleRenderer(art).frame(
                plan,
                sample.time,
                hideHand: sample.hideHand,
                exportSample: sample,
              );
              try {
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.rawStraightRgba,
                );
                expect(
                  data!.lengthInBytes,
                  project.settings.outputSize.width *
                      project.settings.outputSize.height *
                      4,
                );
              } finally {
                image.dispose();
              }
              count++;
              progress.value = count / probeFrames;
              report['renderedFrames'] = count;
              await checkpoint('render-only-$count');
            }
            await checkpoint('render-only-idle-start');
            await Future<void>.delayed(const Duration(seconds: 3));
            await checkpoint('render-only-idle-end');
            report['result'] = 'render-probe-passed';
            report['inputUnchanged'] =
                (await input.openRead().transform(sha256).single).toString() ==
                inputSHA256;
            return;
          }
          var bucket = -1;
          final video = await export.mp4(plan, DoodleRenderer(art), (value) {
            progress.value = value;
            final next = (value * 20).floor();
            if (next != bucket) {
              bucket = next;
              File('${output.path}/progress.json').writeAsStringSync(
                jsonEncode({
                  'progress': value,
                  'rssBytes': ProcessInfo.currentRss,
                  'timestampUTC': DateTime.now().toUtc().toIso8601String(),
                }),
              );
            }
          });
          await File('${output.path}/video.mp4')
              .writeAsBytes(video, flush: true);
          report['videoBytes'] = video.length;
          report['videoSHA256'] = sha256.convert(video).toString();
          expect(
            (await input.openRead().transform(sha256).single).toString(),
            inputSHA256,
          );
          report['inputUnchanged'] = true;
          report['result'] = 'passed';
          await checkpoint('exported');
        });
      } catch (error) {
        report['result'] = 'failed';
        report['error'] = '$error';
        rethrow;
      } finally {
        export.cancelled = true;
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(art.dispose);
        progress.dispose();
        ui.Image.onCreate = priorImageCreate;
        ui.Image.onDispose = priorImageDispose;
        ui.Picture.onCreate = priorPictureCreate;
        ui.Picture.onDispose = priorPictureDispose;
        await File('${output.path}/validation.json')
            .writeAsString(jsonEncode(report));
      }
    },
    timeout: const Timeout(Duration(minutes: 15)),
    skip: !const bool.fromEnvironment('DIRECTOR_SAVED_EXPORT'),
  );
}
