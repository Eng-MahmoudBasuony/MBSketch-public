import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all promotional templates render complete across the board', () async {
    final store = ArtworkStore();
    final frames = <ui.Image>[];
    final lessonFrames = <ui.Image>[];
    try {
      for (final name in BuiltInTemplates.names) {
        final scene = await BuiltInTemplates.load(name);
        final project = DoodleProject(
          settings: const ProjectSettings(hand: 4),
          scenes: [scene],
        );
        final plan = await ProjectPlan.build(project, store);
        expect(
          plan.segments.single.plan.graphics.last.progress(plan.duration),
          1,
          reason: '$name final item must be settled at the scene endpoint',
        );
        if (name == BuiltInTemplates.dartAsyncGenerators) {
          expect(plan.duration, greaterThanOrEqualTo(64.8));
          expect(scene.voiceover, isNotNull);
          const reviewTimes = [12.0, 32.0, 56.0];
          for (final time in reviewTimes) {
            lessonFrames.add(
              await DoodleRenderer(store)
                  .frame(plan, time, scale: .5, hideHand: true),
            );
          }
          for (final time in [0.0, 12.5, 30.0, 56.0, 64.8]) {
            final camera = plan.segments.single.plan.cameraTimeline.resolve(
              const ui.Size(960, 540),
              time,
            );
            for (final graphic in scene.graphics) {
              final transformed = ui.Rect.fromLTRB(
                graphic.rect.left * camera.scale + camera.translate.dx,
                graphic.rect.top * camera.scale + camera.translate.dy,
                graphic.rect.right * camera.scale + camera.translate.dx,
                graphic.rect.bottom * camera.scale + camera.translate.dy,
              );
              expect(
                const ui.Rect.fromLTWH(
                  0,
                  0,
                  960,
                  540,
                ).contains(transformed.topLeft),
                true,
                reason: '${graphic.name} top-left clipped at $time seconds',
              );
              expect(
                const ui.Rect.fromLTWH(
                  0,
                  0,
                  960,
                  540,
                ).contains(transformed.bottomRight),
                true,
                reason: '${graphic.name} bottom-right clipped at $time seconds',
              );
            }
          }
        }
        final frame = await DoodleRenderer(store)
            .frame(plan, plan.duration, scale: .5, hideHand: true);
        frames.add(frame);
        final bytes = (await frame.toByteData())!;
        var leftInk = 0, rightInk = 0;
        for (var y = 0; y < frame.height; y += 3) {
          for (var x = 0; x < frame.width; x += 3) {
            if (bytes.getUint8((y * frame.width + x) * 4) < 235) {
              if (x < frame.width ~/ 2) {
                leftInk++;
              } else {
                rightInk++;
              }
            }
          }
        }
        expect(leftInk, greaterThan(100), reason: '$name left composition');
        expect(rightInk, greaterThan(100), reason: '$name right composition');
      }

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (final (index, frame) in frames.indexed) {
        canvas.drawImage(
          frame,
          ui.Offset((index % 3) * 480, (index ~/ 3) * 270),
          ui.Paint(),
        );
      }
      final picture = recorder.endRecording();
      final montage = await picture.toImage(1440, 540);
      final png = await montage.toByteData(format: ui.ImageByteFormat.png);
      await Directory('artifacts').create(recursive: true);
      await File('artifacts/built-in-templates-review.png')
          .writeAsBytes(png!.buffer.asUint8List());
      montage.dispose();
      picture.dispose();

      final lessonRecorder = ui.PictureRecorder();
      final lessonCanvas = ui.Canvas(lessonRecorder);
      final storyboard = [...lessonFrames, frames.last];
      for (final (index, frame) in storyboard.indexed) {
        lessonCanvas.drawImage(frame, ui.Offset(index * 480, 0), ui.Paint());
      }
      final lessonPicture = lessonRecorder.endRecording();
      final lessonMontage = await lessonPicture.toImage(
        storyboard.length * 480,
        270,
      );
      final lessonPng = await lessonMontage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      await File('artifacts/flutter-learning-storyboard.png')
          .writeAsBytes(lessonPng!.buffer.asUint8List());
      lessonMontage.dispose();
      lessonPicture.dispose();
    } finally {
      for (final frame in frames) {
        frame.dispose();
      }
      for (final frame in lessonFrames) {
        frame.dispose();
      }
      await store.dispose();
    }
  });
}
