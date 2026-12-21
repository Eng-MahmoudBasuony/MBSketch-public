import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/explanatory_motion.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/explanation/motion_choreography.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  MotionChoreography planner([List<CameraMove> cameras = const []]) =>
      MotionChoreography(ScenePlan(Scene(cameras: cameras), [], 10));

  test(
    'a reveal waits for overlapping camera moves and ignores disabled moves',
    () {
      final plan = planner([
        CameraMove(start: 4.5, end: 5.2),
        CameraMove(start: 3.8, end: 4.7),
        CameraMove(
          start: 5,
          end: 6,
          sourceJson: {'FlutterFocusDisabled': true},
        ),
      ]);
      MotionWindow schedule(Map event, double limit) => plan.schedule(
        kind: ExplanatoryMotion.rainfall,
        earliest: 2,
        handEnd: 4,
        limit: limit,
        fullTurn: false,
        event: event,
        events: [event],
      );
      final timed = schedule({'choreography': 1}, 6.25);
      expect(timed.start, 5.25);
      expect(timed.cycles, closeTo(1.35, .001));
      expect(schedule({}, 6.25).start, 2);
      expect(schedule({'choreography': 1}, 5.35).start, 2);
    },
  );

  test('a slight zoom can accompany an orbit but a pan takes priority', () {
    double start(CameraMove move) {
      return planner([move])
          .schedule(
            kind: ExplanatoryMotion.orbit,
            earliest: 4.18,
            handEnd: 4,
            limit: 8,
            fullTurn: true,
            event: {'choreography': 1},
            events: [],
          )
          .start;
    }

    expect(start(CameraMove(start: 4, end: 5, toZoom: 1.026)), 4.18);
    expect(start(CameraMove(start: 4, end: 5, toZoom: 1, toX: 560)), 5.05);
  });

  test('queue order follows dependencies even for reverse metadata order', () {
    final plan = planner();
    final first = {
      'kind': 'packet',
      'from': 'a',
      'to': 'b',
      'last': 'x',
      'choreography': 1,
    };
    final second = {...first, 'from': 'b', 'to': 'c'};
    MotionWindow leg(Map e, double limit) => plan.schedule(
      kind: ExplanatoryMotion.packet,
      earliest: e == first ? 3 : 7.12,
      handEnd: 7,
      limit: limit,
      fullTurn: false,
      event: e,
      events: [second, first],
    );
    final a = leg(first, 8.18), b = leg(second, 8.18);
    expect(a.start, greaterThan(7));
    expect(b.start - (a.start + a.travel), closeTo(.16, 1e-6));
    expect(b.start + b.travel, closeTo(8.18, 1e-6));
    expect(leg(first, 7.65).start, 3);
    expect(leg(second, 7.65).start, 7.12);
  });
}
