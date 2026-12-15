import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/stroke_reveal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'drawn SVG uses identical preview/export frames and reveals its centerline',
    () async {
      final store = ArtworkStore();
      try {
        for (final legacy in [false, true]) {
          for (final width in [.5, 2.0, 8.0]) {
            var graphic = DrawingGeometry.graphic(
              DrawingStroke(
                tool: DrawingTool.line,
                style: const DrawingStyle(color: 0xffd32f2f, width: 4),
                points: const [Offset(20, 60), Offset(180, 60)],
              ),
              name: 'Annotation',
            );
            if (legacy) {
              graphic = graphic.copyWith(
                svg: graphic.svg!.replaceFirst(
                  ' data-mbsketch-reveal="centerline"',
                  '',
                ),
              );
            }
            expect(usesPenAlignedReveal(graphic.svg), isTrue);
            final plan = await ProjectPlan.build(
              DoodleProject(
                settings: ProjectSettings(
                  videoWidth: 200,
                  videoHeight: 120,
                  strokeWidth: width,
                ),
                scenes: [
                  Scene(graphics: [graphic]),
                ],
              ),
              store,
            );
            final renderer = DoodleRenderer(store);
            for (final time in [.25, .5, 1.0]) {
              final recorder = PictureRecorder();
              renderer.paintProject(
                Canvas(recorder),
                plan.project.settings.size,
                plan,
                time,
                hideHand: true,
              );
              final picture = recorder.endRecording();
              final preview = await picture.toImage(
                plan.project.settings.size.width.round(),
                plan.project.settings.size.height.round(),
              );
              final exported = await renderer.frame(
                plan,
                time,
                hideHand: true,
                scale: 1,
              );
              try {
                final a = (await preview.toByteData(
                  format: ImageByteFormat.rawRgba,
                ))!.buffer.asUint8List();
                final b = (await exported.toByteData(
                  format: ImageByteFormat.rawRgba,
                ))!.buffer.asUint8List();
                expect(a, orderedEquals(b));
                final behind = (60 * preview.width + 30) * 4;
                final ahead = (60 * preview.width + 160) * 4;
                expect(a[behind + 1], lessThan(255));
                if (time < 1) {
                  expect(a[ahead], 255);
                } else {
                  expect(a[ahead], 0xd3);
                  expect(a[ahead + 1], 0x2f);
                }
              } finally {
                preview.dispose();
                exported.dispose();
                picture.dispose();
              }
            }
          }
        }
      } finally {
        await store.dispose();
      }
    },
  );
  test('unrelated SVG keeps legacy reveal policy', () {
    expect(usesPenAlignedReveal(null), isFalse);
    expect(usesPenAlignedReveal('<svg><path d="M0 0L100 0"/></svg>'), isFalse);
  });
  test(
    'drafts are immutable, bounded, cancellable and scene-specific',
    () async {
      final c = DrawingCubit();
      expect(c.state.enabled, false);
      c.begin(const Offset(10, 10), 'a');
      expect(c.state.points, isEmpty);
      c.choose(DrawingTool.freehand);
      c.begin(const Offset(10, 10), 'a');
      final first = c.state;
      for (var i = 0; i < 10000; i++) {
        c.append(Offset(i.toDouble(), 20));
      }
      expect(first.points.length, 1);
      expect(c.state.points.length, lessThanOrEqualTo(DrawingCubit.maxPoints));
      expect(c.finish('b'), isNull);
      expect(c.state.points, isEmpty);
      c.begin(const Offset(5, 5), 'a');
      c.append(const Offset(30, 40));
      c.cancel();
      expect(c.finish('a'), isNull);
      c.begin(const Offset(5, 5), 'a');
      expect(c.finish('a'), isNull);
      c.configure(const DrawingStyle(width: double.nan));
      expect(c.state.style.width, 4);
      await c.close();
    },
  );

  test(
    'every tool saves real SVG with matching pen centerline and placement',
    () async {
      final store = ArtworkStore();
      try {
        for (final tool in DrawingTool.values.where(
          (v) => v != DrawingTool.select,
        )) {
          final stroke = DrawingStroke(
            tool: tool,
            style: const DrawingStyle(width: 8),
            points: [
              const Offset(70, 90),
              const Offset(100, 130),
              const Offset(180, 160),
            ],
          );
          final g = DrawingGeometry.graphic(stroke, name: tool.name);
          final a = await store.load(g);
          expect(g.svg, isNot(contains('<image')));
          expect(a.warnings, isEmpty, reason: tool.name);
          expect(a.size.width, closeTo(g.width, .001), reason: tool.name);
          expect(a.size.height, closeTo(g.height, .001), reason: tool.name);
          expect(a.metrics, isNotEmpty);
          final metric = a.metrics.first;
          final expected = DrawingGeometry.fromStroke(stroke).path
              .computeMetrics()
              .first;
          expect(
            metric.length,
            // The existing SVG parser flattens curves for pen animation.
            closeTo(expected.length, expected.length * .001),
            reason: tool.name,
          );
          final localStart = metric.getTangentForOffset(0)!.position;
          final start = expected.getTangentForOffset(0)!.position;
          expect(
            (localStart + Offset(g.x, g.y) - start).distance,
            lessThan(.02),
            reason: tool.name,
          );
          final saved = Graphic.fromJson(g.toJson());
          expect(saved.svg, g.svg);
          expect(saved.rect, g.rect);
        }
      } finally {
        await store.dispose();
      }
    },
  );

  test('committing drawing adds one undo step and preserves existing graphics and timing', () async {
    final store = ArtworkStore(), c = DrawingCubit();
    final editor = EditorCubit(store);
    final old = Graphic(
      svg: '<svg width="10" height="10"><path d="M1 1L9 9" stroke="black"/></svg>',
      delay: 2,
      duration: 3,
    );
    editor.change(
      DoodleProject(
        scenes: [
          Scene(graphics: [old]),
        ],
      ),
    );
    await editor.rebuild();
    c.choose(DrawingTool.line);
    c.begin(const Offset(20, 30), 'a');
    for (var i = 0; i < 100; i++) {
      c.append(Offset(20 + i.toDouble(), 30));
    }
    expect(editor.state.scene.graphics, [old]);
    final added = DrawingGeometry.graphic(c.finish('a')!, name: 'Line');
    editor.add(added);
    await editor.rebuild();
    expect(editor.state.scene.graphics.first, same(old));
    expect(editor.state.scene.graphics.length, 2);
    expect(editor.state.scene.graphics.first.duration, 3);
    final plan = await ProjectPlan.build(editor.state.project, store);
    expect(plan.segments.first.plan.graphics.length, 2);
    editor.undo();
    await editor.rebuild();
    expect(editor.state.scene.graphics, [old]);
    editor.redo();
    await editor.rebuild();
    expect(editor.state.scene.graphics.last.svg, added.svg);
    await c.close();
    await editor.close();
    await store.dispose();
  });
}
