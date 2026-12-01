import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/stroke_reveal.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all presets keep pen geometry, custom ink and preview/export parity at intermediate frames', () async {
    final store = ArtworkStore();
    final handRecorder = PictureRecorder();
    Canvas(handRecorder).drawRect(
      const Rect.fromLTWH(0, 0, 20, 20),
      Paint()..color = const Color(0xffff00ff),
    );
    final handPicture = handRecorder.endRecording();
    store.hands[0] = await handPicture.toImage(20, 20);
    store.handSizes[0] = const Size(20, 20);
    handPicture.dispose();
    final sheet = PictureRecorder();
    final sheetCanvas = Canvas(sheet)
      ..drawColor(const Color(0xffffffff), BlendMode.src);
    try {
      final tools = DrawingTool.values.where((t) => t.isPreset).toList();
      expect(tools.length, 16);
      for (final (index, tool) in tools.indexed) {
        final stroke = DrawingStroke(
          tool: tool,
          style: const DrawingStyle(color: 0xff8647c9, width: 20),
          points: const [Offset(100, 100), Offset(880, 415)],
        );
        final graphic = DrawingGeometry.graphic(stroke, name: tool.name);
        final art = await store.load(graphic);
        expect(art.warnings, isEmpty, reason: tool.name);
        final original = DrawingGeometry.fromStroke(stroke).path
            .computeMetrics()
            .toList();
        expect(art.metrics.length, original.length, reason: tool.name);
        for (var i = 0; i < original.length; i++) {
          for (final f in [0.0, .25, .5, .75, 1.0]) {
            final expected = original[i]
                .getTangentForOffset(original[i].length * f)!
                .position;
            final actual =
                art.metrics[i]
                    .getTangentForOffset(art.metrics[i].length * f)!
                    .position +
                Offset(graphic.x, graphic.y);
            expect(
              (actual - expected).distance * 110 / 540,
              lessThan(.1),
              reason: '${tool.name} pen at $f',
            );
            expect(
              revealCenterline(
                art.metrics[i],
                f,
              ).computeMetrics().fold<double>(0, (s, m) => s + m.length),
              closeTo(
                art.metrics[i].length * f,
                art.metrics[i].length * .001 + .01,
              ),
            );
          }
        }
        final saved = Graphic.fromJson(graphic.toJson());
        expect(saved.svg, graphic.svg);
        expect(saved.rect, graphic.rect);
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: ProjectSettings(
              videoWidth: 200,
              videoHeight: 110,
              strokeColor: 0xff00aa00,
              strokeWidth: 12,
            ),
            scenes: [
              Scene(graphics: [saved]),
            ],
          ),
          store,
        );
        expect(
          plan.segments.first.plan.graphics.first.centerlineInk!.color
              .toARGB32(),
          0xff8647c9,
        );
        expect(
          plan.segments.first.plan.graphics.first.centerlineInk!.width,
          20,
        );
        final renderer = DoodleRenderer(store);
        for (final (column, time) in [.2, .55, 1.0].indexed) {
          final recorder = PictureRecorder();
          renderer.paintProject(
            Canvas(recorder),
            const Size(200, 110),
            plan,
            time,
            hideHand: true,
          );
          final picture = recorder.endRecording();
          final preview = await picture.toImage(200, 110);
          final exported = await renderer.frame(
            plan,
            time,
            hideHand: true,
            scale: 110 / 540,
          );
          try {
            final pixels = (await preview.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            expect(
              pixels,
              orderedEquals(
                (await exported.toByteData(format: ImageByteFormat.rawRgba))!
                    .buffer
                    .asUint8List(),
              ),
            );
            var ink = 0;
            for (var i = 0; i < pixels.length; i += 4) {
              if (pixels[i] == 0x86 &&
                  pixels[i + 1] == 0x47 &&
                  pixels[i + 2] == 0xc9) {
                ink++;
              }
              // The global green pen must never replace this preset's chosen ink.
              expect(
                pixels[i] == 0 && pixels[i + 1] == 0xaa && pixels[i + 2] == 0,
                false,
              );
            }
            expect(ink, greaterThan(0), reason: '${tool.name} at $time');
            sheetCanvas.drawImage(
              preview,
              Offset(column * 200.0, index * 110.0),
              Paint(),
            );
          } finally {
            preview.dispose();
            exported.dispose();
            picture.dispose();
          }
        }
        for (final (column, time) in [.2, .55].indexed) {
          double cursor = 0;
          Offset? tip;
          for (final (i, metric) in art.metrics.indexed) {
            final duration = art.strokeLengths[i] / art.strokeLength;
            final f = ((time - cursor) / duration).clamp(0.0, 1.0);
            if (time >= cursor) {
              tip =
                  metric.getTangentForOffset(metric.length * f)!.position +
                  Offset(graphic.x, graphic.y);
            }
            cursor += duration;
          }
          final recorder = PictureRecorder();
          renderer.paintProject(
            Canvas(recorder),
            const Size(200, 110),
            plan,
            time,
          );
          final picture = recorder.endRecording();
          final preview = await picture.toImage(200, 110);
          final frame = await renderer.frame(plan, time, scale: 110 / 540);
          try {
            final pixels = (await frame.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            expect(
              pixels,
              orderedEquals(
                (await preview.toByteData(format: ImageByteFormat.rawRgba))!
                    .buffer
                    .asUint8List(),
              ),
            );
            final point = tip! * (110 / 540);
            final pixel =
                ((point.dy + 2).floor() * 200 + (point.dx + 2).floor()) * 4;
            expect(pixels.sublist(pixel, pixel + 4), [
              255,
              0,
              255,
              255,
            ], reason: '${tool.name} hand tip at $time');
            sheetCanvas.drawImage(
              frame,
              Offset((column + 3) * 200.0, index * 110.0),
              Paint(),
            );
          } finally {
            frame.dispose();
            preview.dispose();
            picture.dispose();
          }
        }
      }
      final picture = sheet.endRecording();
      try {
        final destination = Platform.environment['MBSKETCH_PRESET_REVIEW'];
        if (destination != null) {
          final image = await picture.toImage(1000, tools.length * 110);
          try {
            await File(destination).writeAsBytes(
              (await image.toByteData(format: ImageByteFormat.png))!.buffer
                  .asUint8List(),
            );
          } finally {
            image.dispose();
          }
        }
      } finally {
        picture.dispose();
      }
    } finally {
      await store.dispose();
    }
  });

  test(
    'white preset ink stays visible on transparent output at every stage',
    () async {
      final store = ArtworkStore();
      try {
        for (final tool in DrawingTool.values.where((t) => t.isPreset)) {
          final graphic = DrawingGeometry.graphic(
            DrawingStroke(
              tool: tool,
              style: const DrawingStyle(color: 0xffffffff, width: 8),
              points: const [Offset(30, 30), Offset(180, 100)],
            ),
            name: tool.name,
          );
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: const ProjectSettings(
                boardBackground: BoardBackground.transparent,
              ),
              scenes: [
                Scene(graphics: [graphic]),
              ],
            ),
            store,
          );
          for (final time in [.2, .55, 1.0]) {
            final frame = await DoodleRenderer(store)
                .frame(plan, time, scale: 1, hideHand: true);
            try {
              final pixels = (await frame.toByteData(
                format: ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              expect(pixels[3], 0);
              var white = 0;
              for (var i = 0; i < pixels.length; i += 4) {
                if (pixels[i + 3] == 255 &&
                    pixels[i] == 255 &&
                    pixels[i + 1] == 255 &&
                    pixels[i + 2] == 255) {
                  white++;
                }
              }
              expect(
                white,
                greaterThan(0),
                reason: '${tool.name} white ink at $time',
              );
            } finally {
              frame.dispose();
            }
          }
        }
      } finally {
        await store.dispose();
      }
    },
  );

  test(
    'horizontal, reverse and vertical preset drags remain finite and drawable',
    () {
      for (final tool in DrawingTool.values.where((t) => t.isPreset)) {
        for (final end in [
          const Offset(180, 20),
          const Offset(20, 180),
          const Offset(-140, -45),
        ]) {
          final geometry = DrawingGeometry.fromStroke(
            DrawingStroke(
              tool: tool,
              style: const DrawingStyle(),
              points: [const Offset(20, 20), end],
            ),
          );
          expect(geometry.path.getBounds().isEmpty, false, reason: tool.name);
          expect(geometry.data, isNot(contains('NaN')));
          expect(geometry.data, isNot(contains('Infinity')));
        }
      }
    },
  );
}
