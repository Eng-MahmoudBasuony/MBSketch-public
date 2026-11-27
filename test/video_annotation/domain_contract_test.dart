import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';

Duration us(int value) => Duration(microseconds: value);
TrackingSample valid(int time, {bool manual = false}) => TrackingSample(
  presentationTime: us(time),
  status: TrackingStatus.valid,
  transform: FrameTransform.identity,
  origin: manual ? TrackingSampleOrigin.manual : TrackingSampleOrigin.analysis,
);

void main() {
  final identity = TrackingIdentity(
    targetId: 'target-a',
    videoFingerprint: 'source-a',
    targetRevision: 2,
  );
  test(
    'VFR lookup uses exact displayed PTS and never bridges cuts or gaps',
    () {
      final input = [
        valid(0),
        valid(13333),
        TrackingSample(presentationTime: us(40000), status: TrackingStatus.cut),
      ];
      final path = TrackingPath(identity: identity, samples: input);
      input.clear();
      expect(path.samples, hasLength(3));
      expect(path.sampleAtFrame(us(13333)), same(path.samples[1]));
      expect(path.sampleAtFrame(us(33333)), isNull);
      expect(path.sampleAtFrame(us(40000))!.transform, isNull);
      expect(path.sampleAtFrame(us(40001)), isNull);
      expect(() => path.samples.clear(), throwsUnsupportedError);
      expect(
        () => TrackingPath(identity: identity, samples: [valid(1), valid(1)]),
        throwsArgumentError,
      );
      expect(
        () => TrackingPath(identity: identity, samples: [valid(2), valid(1)]),
        throwsArgumentError,
      );
    },
  );
  test(
    'partial analysis preserves manual corrections and rejects stale sources',
    () {
      final correction = valid(20, manual: true);
      final before = valid(0), after = valid(40);
      final path = TrackingPath(
        identity: identity,
        samples: [before, valid(10), correction, valid(30), after],
      );
      final updated = path.replaceAnalysis(
        resultIdentity: identity,
        start: us(10),
        end: us(40),
        replacements: [valid(10), valid(20), valid(35)],
      );
      expect(updated.samples.map((s) => s.presentationTime.inMicroseconds), [
        0,
        10,
        20,
        35,
        40,
      ]);
      expect(updated.samples[0], same(before));
      expect(updated.samples[2], same(correction));
      expect(updated.samples.last, same(after));
      expect(path.samples, hasLength(5));
      for (final stale in [
        TrackingIdentity(
          targetId: 'target-a',
          videoFingerprint: 'source-b',
          targetRevision: 2,
        ),
        TrackingIdentity(
          targetId: 'target-a',
          videoFingerprint: 'source-a',
          targetRevision: 3,
        ),
      ]) {
        expect(
          () => path.replaceAnalysis(
            resultIdentity: stale,
            start: us(10),
            end: us(40),
            replacements: [],
          ),
          throwsStateError,
        );
      }
      expect(
        () => path.replaceAnalysis(
          resultIdentity: identity,
          start: us(10),
          end: us(40),
          replacements: [valid(40)],
        ),
        throwsArgumentError,
      );
    },
  );
  test(
    'invalid observations never expose transforms; nonfinite matrices rejected',
    () {
      expect(
        () => TrackingSample(
          presentationTime: us(0),
          status: TrackingStatus.lost,
          transform: FrameTransform.identity,
        ),
        throwsArgumentError,
      );
      expect(
        () => TrackingSample(
          presentationTime: us(-1),
          status: TrackingStatus.valid,
          transform: FrameTransform.identity,
        ),
        throwsArgumentError,
      );
      expect(
        () => FrameTransform(double.nan, 0, 0, 0, 1, 0),
        throwsArgumentError,
      );
      expect(() => FrameTransform(0, 0, 0, 0, 0, 0), throwsArgumentError);
      expect(FrameTransform(2, 0, 3, 0, 2, -4).map(5, 6), (x: 13.0, y: 8.0));
    },
  );
  test('timing reports overflow and overlapping drawing without moving annotations', () {
    final a = TimedAnnotation(
      id: 'a',
      timing: AnnotationTiming(
        start: us(0),
        drawDuration: us(10),
        hold: us(50),
      ),
    );
    final b = TimedAnnotation(
      id: 'b',
      timing: AnnotationTiming(start: us(10), drawDuration: us(20)),
    );
    final c = TimedAnnotation(
      id: 'c',
      timing: AnnotationTiming(start: us(15), drawDuration: us(20)),
    );
    final conflicts = AnnotationSchedule.conflicts([a, b, c], us(40));
    expect(conflicts.map((c) => c.kind), [
      AnnotationConflictKind.exceedsVideo,
      AnnotationConflictKind.simultaneousHand,
    ]);
    expect(conflicts.last.annotationIds, ['b', 'c']);
    expect(a.timing.start, us(0));
    expect(b.timing.revealAt(us(20)), .5);
    expect(b.timing.revealAt(us(0)), 0);
    expect(b.timing.revealAt(us(40)), 1);
    expect(b.timing.visibleAt(us(100)), isTrue);
    expect(a.timing.visibleAt(us(60)), isFalse);
    expect(
      () => AnnotationSchedule.conflicts([a, a], us(40)),
      throwsArgumentError,
    );
    expect(
      () => AnnotationTiming(start: us(0), drawDuration: Duration.zero),
      throwsArgumentError,
    );
    expect(
      () => AnnotationTiming(
        start: us(0),
        drawDuration: us(1),
        exitDuration: us(1),
      ),
      throwsArgumentError,
    );
  });
}
