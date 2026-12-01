import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/preview_range_dialog.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';

void main() {
  testWidgets(
    'range endpoints remain editable when clip margins do not apply',
    (tester) async {
      final art = ArtworkStore();
      final plan = await ProjectPlan.build(
        DoodleProject(scenes: [Scene(holdDuration: 3)]),
        art,
      );
      for (final margins in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            home: PreviewRangeDialog(
              key: ValueKey(margins),
              plan: plan,
              sceneIndex: 0,
              selection: const {},
              initial: const PreviewRange(0, 3),
              showMargins: margins,
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byType(ExpansionTile),
          margins ? findsOneWidget : findsNothing,
        );
        expect(find.byType(TextFormField), findsNWidgets(2));
        expect(find.byType(RangeSlider), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      await art.dispose();
    },
  );
  test('selected range includes earlier drawing, global scene offset, margins and linked focus without changing project', () async {
    final art = ArtworkStore();
    Graphic g(String id, double delay, double duration) => Graphic(
      id: id,
      delay: delay,
      duration: duration,
      svg: '<svg width="100" height="50"><path d="M0 0L100 50"/></svg>',
      width: 100,
      height: 50,
    );
    final prior = g('prior', 0, 3), target = g('target', 1, 2);
    final scene = Scene(graphics: [prior, target]);
    final settings = ProjectSettings(
      transition: Transition.crossfade,
      transitionDuration: .5,
    );
    final focused = scene.copyWith(
      cameras: const FocusEffect(
        id: 'f',
        targetId: 'target',
        start: 6,
      ).compile(scene, settings),
    );
    final project = DoodleProject(
      settings: settings,
      scenes: [
        Scene(graphics: [g('first', 0, 2)]),
        focused,
      ],
    );
    final before = project.encode();
    final plan = await ProjectPlan.build(project, art);
    final range = PreviewRange.selected(
      plan,
      1,
      {'target'},
      before: .25,
      after: .5,
      loop: true,
    );
    expect(range.start, closeTo(plan.segments[1].contentStart + 4 - .25, 1e-9));
    expect(range.end, plan.duration);
    expect(range.loop, true);
    expect(range.before, .25);
    expect(range.after, .5);
    expect(range.copyWith(loop: false).bounded(plan.duration).before, .25);
    expect(project.encode(), before);
    final startScene = plan.segments[1].plan;
    expect(
      startScene.graphics.first.progress(
        range.start - plan.segments[1].contentStart,
      ),
      1,
    );
    expect(() => PreviewRange.selected(plan, 1, {}), throwsFormatException);
    expect(
      () => PreviewRange.selected(plan, 1, {'missing'}),
      throwsFormatException,
    );
    expect(
      () => const PreviewRange(2, 1).bounded(plan.duration),
      throwsFormatException,
    );
    expect(const PreviewRange(-1, 100).bounded(plan.duration).start, 0);
    await art.dispose();
  });
  test('instant drawing has a useful bounded window; no-duration plans report feedback', () async {
    final art = ArtworkStore();
    final target = Graphic(
      id: 'instant',
      duration: 0,
      svg: '<svg width="10" height="10"><path d="M0 0L10 10"/></svg>',
    );
    final plan = await ProjectPlan.build(
      DoodleProject(
        scenes: [
          Scene(graphics: [target], holdDuration: 1),
        ],
      ),
      art,
    );
    expect(
      PreviewRange.selected(plan, 0, {'instant'}).duration,
      closeTo(.6, 1e-9),
    );
    expect(() => const PreviewRange(0, 1).bounded(0), throwsFormatException);
    expect(const PreviewRange(1.1, 1.2).bounded(2).duration, closeTo(.1, 1e-9));
    expect(
      () => const PreviewRange(1.1, 1.19).bounded(2),
      throwsFormatException,
    );
    await art.dispose();
  });
}
