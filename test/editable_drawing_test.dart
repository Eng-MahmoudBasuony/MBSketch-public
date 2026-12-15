import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/artwork_placement.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/domain/editable_drawing.dart';

Graphic shape(DrawingTool tool, {int color = 0xff8647c9}) =>
    DrawingGeometry.graphic(
      DrawingStroke(
        tool: tool,
        style: DrawingStyle(color: color, width: 6),
        points: const [Offset(220, 160), Offset(700, 320)],
      ),
      name: tool.name,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'optional provenance preserves defaults and legacy/future data intact',
    () {
      for (final tool in DrawingTool.values) {
        if (tool == DrawingTool.select) continue;
        final graphic = shape(tool);
        final descriptor = EditableDrawing.of(graphic);
        expect(descriptor != null, EditableDrawing.supports(tool));
        if (descriptor != null) {
          final reopened = Graphic.fromJson(graphic.toJson());
          expect(EditableDrawing.of(reopened)!.toJson(), descriptor.toJson());
          expect(
            descriptor.apply(graphic, const DrawingShapeOptions()),
            same(graphic),
          );
          expect(
            () =>
                (graphic.sourceJson[EditableDrawing.key] as Map)['curvature'] =
                    2,
            throwsUnsupportedError,
          );
          final legacy = graphic.copyWith(sourceJson: const {});
          expect(EditableDrawing.of(legacy), isNull);
          expect(legacy.svg, graphic.svg);
          final future = graphic.copyWith(
            sourceJson: {
              EditableDrawing.key: {'version': 2},
            },
          );
          expect(EditableDrawing.of(future), isNull);
          expect(future.svg, graphic.svg);
        }
      }
    },
  );
  test(
    'path-only drafts match saved geometry for original and edited tools',
    () {
      for (final tool in DrawingTool.values) {
        if (tool == DrawingTool.select) continue;
        for (final options in [
          const DrawingShapeOptions(),
          const DrawingShapeOptions(
            curvature: 1.8,
            headScale: 1.7,
            reverse: true,
          ),
        ]) {
          final stroke = DrawingStroke(
            tool: tool,
            style: const DrawingStyle(),
            points: const [Offset(100, 100), Offset(250, 180)],
            options: options,
          );
          final saved = DrawingGeometry.fromStroke(stroke);
          final draft = DrawingGeometry.fromStroke(
            stroke,
            includeSvgData: false,
          );
          expect(draft.data, isEmpty);
          expect(saved.data, isNotEmpty);
          expect(draft.path.getBounds(), saved.path.getBounds());
          expect(
            draft.path.computeMetrics().map((m) => m.length),
            orderedEquals(saved.path.computeMetrics().map((m) => m.length)),
          );
        }
      }
    },
  );
  test('invalid provenance and parameters cannot corrupt SVG', () {
    final empty = DrawingGeometry.graphic(
      DrawingStroke(
        tool: DrawingTool.curvedArrow,
        style: const DrawingStyle(),
        points: const [],
      ),
      name: 'Empty',
    );
    expect(EditableDrawing.of(empty), isNull);
    final graphic = shape(DrawingTool.curvedArrow);
    final valid = EditableDrawing.of(graphic)!.toJson();
    for (final change in [
      {
        'points': [
          [double.nan, 0],
          [20, 20],
        ],
      },
      {
        'points': [
          [0, 0],
        ],
      },
      {'curvature': double.infinity},
      {'headScale': 50},
      {'tool': 'freehand'},
      {'reverse': 'true'},
      {'width': 0},
      {'color': -1},
    ]) {
      final invalid = graphic.copyWith(
        sourceJson: {
          EditableDrawing.key: {...valid, ...change},
        },
      );
      expect(EditableDrawing.of(invalid), isNull);
      expect(invalid.svg, graphic.svg);
    }
    final descriptor = EditableDrawing.of(graphic)!;
    final bounded = descriptor.apply(
      graphic,
      const DrawingShapeOptions(
        curvature: double.nan,
        headScale: double.infinity,
      ),
    );
    expect(bounded, same(graphic));
    expect(
      descriptor
          .apply(
            graphic.copyWith(locked: true),
            const DrawingShapeOptions(curvature: 2),
          )
          .svg,
      graphic.svg,
    );
  });
  test('apply is one reversible edit and preserves placement, timing and unrelated data', () async {
    final store = ArtworkStore();
    final graphic = shape(DrawingTool.curvedArrow).copyWith(
      x: 60,
      y: 80,
      width: 400,
      height: 140,
      rotation: .5,
      delay: .7,
      duration: 3,
      sourceJson: {
        ...shape(DrawingTool.curvedArrow).sourceJson,
        'CustomUserKey': 'keep',
      },
    );
    final other = shape(DrawingTool.rectangle);
    final editor = EditorCubit(
      store,
      project: DoodleProject(
        scenes: [
          Scene(graphics: [graphic, other]),
        ],
      ),
    );
    try {
      final edited = EditableDrawing.of(graphic)!.apply(
        graphic,
        const DrawingShapeOptions(
          curvature: 1.6,
          headScale: 1.8,
          reverse: true,
        ),
      );
      expect(edited.id, graphic.id);
      expect(edited.rect, graphic.rect);
      expect(edited.rotation, graphic.rotation);
      expect(edited.delay, graphic.delay);
      expect(edited.duration, graphic.duration);
      expect(edited.sourceJson['CustomUserKey'], 'keep');
      expect(edited.svg, isNot(graphic.svg));
      editor.updateGraphic(edited);
      expect(editor.state.scene.graphics.last, same(other));
      editor.undo();
      expect(editor.state.scene.graphics.first.svg, graphic.svg);
      editor.redo();
      expect(editor.state.scene.graphics.first.svg, edited.svg);
      await editor.rebuild();
      final reopened = Graphic.fromJson(edited.toJson());
      expect(EditableDrawing.of(reopened)!.stroke.options.reverse, isTrue);
      expect(reopened.svg, edited.svg);
    } finally {
      await editor.close();
      await store.dispose();
    }
  });
  test(
    'horizontal, vertical and reverse-drag arrows remain finite after editing',
    () async {
      final store = ArtworkStore();
      try {
        for (final tool in [DrawingTool.arrow, DrawingTool.curvedArrow]) {
          for (final points in [
            [const Offset(100, 100), const Offset(700, 100)],
            [const Offset(100, 100), const Offset(100, 440)],
            [const Offset(700, 440), const Offset(100, 100)],
          ]) {
            final graphic = DrawingGeometry.graphic(
              DrawingStroke(
                tool: tool,
                style: const DrawingStyle(),
                points: points,
              ),
              name: tool.name,
            );
            final edited = EditableDrawing.of(graphic)!.apply(
              graphic,
              const DrawingShapeOptions(
                curvature: 2,
                headScale: .4,
                reverse: true,
              ),
            );
            final art = await store.load(edited);
            expect(art.metrics, isNotEmpty);
            expect(art.strokeLength.isFinite, isTrue);
            expect(art.strokeLength, greaterThan(0));
            expect(
              EditableDrawing.of(Graphic.fromJson(edited.toJson())),
              isNotNull,
            );
          }
        }
      } finally {
        await store.dispose();
      }
    },
  );
  test('edited curves preserve intermediate ink, pen placement and preview/export parity', () async {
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
    try {
      for (final tool in DrawingTool.values.where(EditableDrawing.supports)) {
        for (final configuration in [
          (0.0, 6.0),
          (1.8, 6.0),
          (0.0, 10.0),
          (1.8, 10.0),
        ]) {
          final (curvature, width) = configuration;
          final graphic = shape(
            tool,
            color: curvature == 0 ? 0xffffffff : 0xff8647c9,
          ).copyWith(rotation: .15);
          final descriptor = EditableDrawing.of(graphic)!;
          final edited = DrawingGeometry.withWidth(
            descriptor.apply(
              graphic,
              DrawingShapeOptions(
                curvature: curvature,
                headScale: 1.7,
                reverse: descriptor.isArrow,
              ),
            ),
            width,
          );
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: ProjectSettings(
                boardBackground: BoardBackground.transparent,
                strokeColor: 0xff00ff00,
                strokeWidth: 20,
              ),
              scenes: [
                Scene(graphics: [edited]),
              ],
            ),
            store,
          );
          final art = plan.segments.single.plan.graphics.single.artwork;
          expect(art.metrics, isNotEmpty, reason: '$tool $curvature');
          final renderer = DoodleRenderer(store);
          for (final time in [.2, .55, 1.0]) {
            final recorder = PictureRecorder();
            renderer.paintProject(
              Canvas(recorder),
              const Size(480, 270),
              plan,
              time,
            );
            final picture = recorder.endRecording();
            final preview = await picture.toImage(480, 270);
            picture.dispose();
            final export = await renderer.frame(plan, time, scale: .5);
            try {
              final pixels = (await export.toByteData())!.buffer.asUint8List();
              expect(
                pixels,
                orderedEquals(
                  (await preview.toByteData())!.buffer.asUint8List(),
                ),
                reason: '$tool $curvature $time',
              );
              var inkPixels = 0;
              final rgb = curvature == 0 ? [255, 255, 255] : [134, 71, 201];
              for (var i = 0; i < pixels.length; i += 4) {
                if (pixels[i] == rgb[0] &&
                    pixels[i + 1] == rgb[1] &&
                    pixels[i + 2] == rgb[2] &&
                    pixels[i + 3] > 0) {
                  inkPixels++;
                }
              }
              expect(
                inkPixels,
                greaterThan(0),
                reason: '$tool visible ink at $time',
              );
              if (time < 1) {
                var cursor = 0.0;
                Offset? tip;
                for (final (i, metric) in art.metrics.indexed) {
                  final duration = art.strokeLengths[i] / art.strokeLength;
                  final f = ((time - cursor) / duration).clamp(0.0, 1.0);
                  if (time >= cursor) {
                    tip = metric
                        .getTangentForOffset(metric.length * f)
                        ?.position;
                  }
                  cursor += duration;
                }
                final scale = ArtworkPlacement.fit(
                  art.size,
                  Size(edited.width, edited.height),
                ).scale;
                final point =
                    rotatePoint(
                      Offset(edited.x, edited.y) + tip! * scale,
                      edited.rect.center,
                      edited.rotation,
                    ) *
                    .5;
                final pixel =
                    ((point.dy + 2).floor() * 480 + (point.dx + 2).floor()) * 4;
                expect(pixels.sublist(pixel, pixel + 4), [
                  255,
                  0,
                  255,
                  255,
                ], reason: '$tool pen at $time');
              }
            } finally {
              preview.dispose();
              export.dispose();
            }
          }
        }
      }
    } finally {
      await store.dispose();
    }
  });
}
