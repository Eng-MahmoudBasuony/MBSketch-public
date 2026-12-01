import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'direct preview preserves selection and works at minimum zoom $direction',
      (tester) async {
        final art = ArtworkStore();
        final project = DoodleProject(
          scenes: [
            Scene(id: 'first'),
            Scene(id: 'second'),
          ],
        );
        var selected = -1, previewed = -1;
        Offset? menuPoint;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: SizedBox(
                  height: 180,
                  child: TimelineStrip(
                    project: project,
                    plan: null,
                    renderer: DoodleRenderer(art),
                    zoom: .25,
                    selected: 0,
                    onSelect: (i) => selected = i,
                    onPreview: (i) => previewed = i,
                    onMenu: (_, point) => menuPoint = point,
                    onCamera: (_, _) {},
                    onAudio: (_) {},
                    onMusic: () {},
                    onAdd: () {},
                    onReorder: (_, _) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('scene-preview-second')));
        await tester.pump();
        expect(previewed, 1);
        expect(selected, -1);
        expect(menuPoint, isNull);
        final card = find.byKey(const ValueKey('timeline-scene-first'));
        final point = tester.getTopLeft(card) + const Offset(25, 8);
        await tester.tapAt(point, buttons: 2);
        await tester.pump();
        expect(menuPoint, point);
        menuPoint = null;
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(point);
        await tester.pumpAndSettle();
        expect(menuPoint, point);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await art.dispose();
      },
    );
  }

  testWidgets(
    'thumbnails tolerate a newer scene list while the plan rebuilds',
    (tester) async {
      final art = ArtworkStore();
      final original = DoodleProject(
        settings: const ProjectSettings(showBrand: false),
        scenes: [
          Scene(id: 'a'),
          Scene(id: 'b'),
        ],
      );
      final oldPlan = await ProjectPlan.build(original, art);
      final changed = original.copyWith(
        scenes: [
          original.scenes[1],
          original.scenes[0],
          Scene(id: 'new'),
        ],
      );
      Future<void> show(ProjectPlan plan) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 180,
              child: TimelineStrip(
                project: changed,
                plan: plan,
                renderer: DoodleRenderer(art),
                zoom: 1,
                selected: 2,
                onSelect: (_) {},
                onMenu: (_, _) {},
                onCamera: (_, _) {},
                onAudio: (_) {},
                onMusic: () {},
                onAdd: () {},
                onReorder: (_, _) {},
              ),
            ),
          ),
        ),
      );
      await show(oldPlan);
      expect(tester.takeException(), isNull);
      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<ScenePainter>()
          .toList();
      expect(painters.map((p) => p.editorSceneId), ['b', 'a', 'new']);
      final newPlan = await ProjectPlan.build(changed, art);
      await show(newPlan);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await art.dispose();
    },
  );
  testWidgets('long scene thumbnails preserve the board aspect ratio', (
    tester,
  ) async {
    final art = ArtworkStore();
    final project = DoodleProject(
      scenes: [
        Scene(cameras: [CameraMove(end: 60)]),
      ],
    );
    final plan = await ProjectPlan.build(project, art);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 180,
            child: TimelineStrip(
              project: project,
              plan: plan,
              renderer: DoodleRenderer(art),
              zoom: 1,
              selected: 0,
              onSelect: (_) {},
              onMenu: (_, _) {},
              onCamera: (_, _) {},
              onAudio: (_) {},
              onMusic: () {},
              onAdd: () {},
              onReorder: (_, _) {},
            ),
          ),
        ),
      ),
    );
    final canvas = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is ScenePainter,
    );
    expect(canvas, findsOneWidget);
    expect(tester.getSize(canvas).aspectRatio, closeTo(16 / 9, 1e-8));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await art.dispose();
  });
}
