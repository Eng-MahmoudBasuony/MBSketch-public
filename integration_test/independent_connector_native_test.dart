import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual independently timed reference artwork survives native preview export and history',
    (tester) async {
      const input = String.fromEnvironment('CONNECTOR_QA_INPUT');
      const output = String.fromEnvironment('CONNECTOR_QA_OUTPUT');
      const cases = String.fromEnvironment(
        'CONNECTOR_QA_CASES',
        defaultValue: 'code-error,app-ui,without-pub,split',
      );
      expect(input, isNotEmpty);
      expect(output, isNotEmpty);
      await Directory(output).create(recursive: true);
      final report = <String, dynamic>{
        'complete': false,
        'cases': <String, dynamic>{},
      };
      for (final name in cases.split(',')) {
        final path = name == 'split'
            ? '$input/split-project.mbsketch'
            : '$input/generated/$name.mbsketch';
        final file = File(path), originalBytes = await File(path).readAsBytes();
        final project = DoodleProject.decode(utf8.decode(originalBytes));
        final graphics = project.scenes.single.graphics;
        final independent = name == 'split'
            ? graphics.skip(1).toList()
            : graphics
                  .where((g) => g.sourceJson['FlutterConnection'] is Map)
                  .toList();
        expect(
          independent.length,
          greaterThanOrEqualTo(name == 'split' ? 5 : 2),
        );
        final editor = EditorCubit(ArtworkStore(), project: project);
        try {
          final arrow = independent.first;
          editor.updateGraphic(
            arrow.copyWith(
              delay: arrow.delay + .75,
              duration: arrow.duration + .25,
            ),
          );
          final edited = editor.state.project;
          expect(
            edited.scenes.single.graphics
                .where((g) => g.id != arrow.id)
                .map((g) => g.toJson()),
            graphics.where((g) => g.id != arrow.id).map((g) => g.toJson()),
          );
          editor.undo();
          expect(editor.state.project.toJson(), project.toJson());
          editor.redo();
          expect(editor.state.project.toJson(), edited.toJson());
          expect(
            DoodleProject.decode(edited.encode()).toJson(),
            edited.toJson(),
          );
          await tester.runAsync(() async {
            await editor.rebuild();
            await editor.artworks.loadHands();
          });
          final plan = editor.state.plan!,
              renderer = DoodleRenderer(editor.artworks),
              samples = exportSamples(editor.state.plan!);
          final boundary = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 960,
                    child: RepaintBoundary(
                      key: boundary,
                      child: ProjectPlanPreview(
                        plan: Future.value(plan),
                        artworks: editor.artworks,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
          final targets = <double>{
            .25 * plan.duration,
            .6 * plan.duration,
            plan.duration,
          };
          for (final g in plan.segments.single.plan.graphics.where(
            (g) => independent.any((a) => a.id == g.graphic.id),
          )) {
            targets.add((g.start - 1 / 30).clamp(0.0, plan.duration));
            targets.add((g.start + g.duration).clamp(0.0, plan.duration));
          }
          await tester.runAsync(() async {
            final sceneOut = Directory('$output/$name');
            await sceneOut.create();
            var frameNumber = 0;
            for (final target in targets.toList()..sort()) {
              final sample = samples.reduce(
                (a, b) =>
                    (a.time - target).abs() < (b.time - target).abs() ? a : b,
              );
              final recorder = ui.PictureRecorder();
              renderer.paintProject(
                ui.Canvas(recorder),
                const ui.Size(960, 540),
                plan,
                sample.time,
                hideHand: sample.hideHand,
                usePreviewCache: false,
              );
              final picture = recorder.endRecording(),
                  preview = await picture.toImage(960, 540);
              final exported = await renderer.frame(
                plan,
                sample.time,
                hideHand: sample.hideHand,
                exportSample: sample,
              );
              try {
                final a = (await preview.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!.buffer.asUint8List();
                final b = (await exported.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!.buffer.asUint8List();
                expect(
                  a,
                  b,
                  reason: '$name native intermediate time ${sample.time}',
                );
                await File(
                  '${sceneOut.path}/frame-${frameNumber++}.png',
                ).writeAsBytes(
                  (await exported.toByteData(format: ui.ImageByteFormat.png))!
                      .buffer
                      .asUint8List(),
                );
              } finally {
                preview.dispose();
                exported.dispose();
                picture.dispose();
              }
            }
            final video = await ExportService().mp4(plan, renderer, (_) {});
            await File('${sceneOut.path}/independent-timing.mp4')
                .writeAsBytes(video);
            await File('${sceneOut.path}/review.mbsketch')
                .writeAsString(edited.encode());
            report['cases'][name] = {
              'independentArrows': independent.length,
              'previewExportExactFrames': frameNumber,
              'mp4Bytes': video.length,
              'duration': plan.duration,
              'undoRedo': true,
              'saveReopen': true,
              'unrelatedGraphicsPreserved': true,
            };
          });
          tester.widget<Slider>(find.byType(Slider)).onChanged!(.6);
          await tester.pump();
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage(pixelRatio: 1);
            try {
              await File('$output/$name/ui-preview.png').writeAsBytes(
                (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                    .asUint8List(),
              );
            } finally {
              image.dispose();
            }
          });
          expect(await file.readAsBytes(), originalBytes);
          await tester.pumpWidget(const SizedBox());
          expect(tester.takeException(), isNull);
        } finally {
          await editor.close();
          await editor.artworks.dispose();
        }
        await File('$output/validation.json').writeAsString(jsonEncode(report));
      }
      report['complete'] = true;
      await File('$output/validation.json').writeAsString(jsonEncode(report));
    },
    timeout: const Timeout(Duration(minutes: 40)),
  );
}
