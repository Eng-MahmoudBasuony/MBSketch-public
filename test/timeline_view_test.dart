import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/timeline_layout.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';

void main() {
  test(
    'view fit, pointer zoom, pan and boundaries keep time coordinates exact',
    () async {
      final view = TimelineViewCubit();
      view.configure(122);
      view.fit(TimelineFit.selection, 19.8, 24.4);
      final before = view.state;
      final anchor = before.start + before.span * .3;
      view.zoom(.8, fraction: .3);
      expect(view.state.fit, TimelineFit.manual);
      expect(view.state.start + view.state.span * .3, closeTo(anchor, 1e-10));
      view.pan(100000);
      expect(view.state.end, closeTo(122, 1e-10));
      view.pan(-10);
      expect(view.state.start, 0);
      view.fit(TimelineFit.scene, 4, 47);
      expect(view.state.start, 0);
      expect(view.state.end, greaterThan(47));
      final manual = view.state.copyWith(fit: TimelineFit.manual);
      expect(manual == view.state, false);
      view.zoom(
        .5,
        anchor: 22.5,
        fraction: (22.5 - view.state.start) / view.state.span,
      );
      final state = view.state;
      view.configure(122);
      expect(view.state, same(state));
      view.fit(TimelineFit.selection, 5, 5);
      expect(view.state.span, .5);
      view.configure(.01);
      expect(view.state.span, .1);
      expect(view.state.start, 0);
      await view.close();
    },
  );
  test('compiled timeline alignment includes holds, hidden content and incoming transitions', () async {
    final art = ArtworkStore();
    final project = DoodleProject(
      settings: const ProjectSettings(
        showBrand: false,
        transition: Transition.crossfade,
        transitionDuration: 2,
      ),
      scenes: [
        Scene(
          id: 'a',
          holdDuration: 3,
          graphics: [
            Graphic(visible: false, duration: 99),
            Graphic(duration: 2, delay: 1),
          ],
        ),
        Scene(
          id: 'b',
          holdDuration: 4,
          cameras: [CameraMove(start: 0, end: 5)],
        ),
        Scene(id: 'short', holdDuration: .005),
      ],
    );
    final plan = await ProjectPlan.build(project, art);
    final layout = TimelineLayout.fromPlan(plan, 13.7);
    expect(layout.cards.first.duration, 6);
    expect(
      layout.cards[1].x / layout.pixelsPerSecond,
      plan.segments[1].contentStart,
    );
    expect(layout.cards[1].duration, 9);
    for (final item in layout.cards) {
      final segment = plan.segments[item.index];
      expect(
        item.width / layout.pixelsPerSecond,
        closeTo(segment.plan.duration, 1e-12),
      );
      expect(
        (item.x + item.width) / layout.pixelsPerSecond,
        closeTo(segment.end, 1e-12),
      );
    }
    expect(layout.realWidth / layout.pixelsPerSecond, plan.duration);
    expect(layout.cards.last.width, lessThan(1));
    final veryLongView = TimelineLayout.fromPlan(plan, .000001);
    expect(
      veryLongView.tickInterval * veryLongView.pixelsPerSecond,
      greaterThanOrEqualTo(72),
    );
    expect(layout.insertionAt(layout.realWidth + 30), 3);
    expect(DoodleProject.decode(project.encode()).encode(), project.encode());
    await art.dispose();
  });
}
