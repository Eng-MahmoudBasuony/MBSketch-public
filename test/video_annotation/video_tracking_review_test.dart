import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking/video_tracking_review.dart';
import 'package:mbsketch/features/video_annotation/domain/video_target_draft.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';

import 'video_document_test.dart' as fixture;
import 'tracking_session_test.dart' show PendingEngine;

class ReviewEngine implements TrackingEngine {
  @override
  TrackingOperation begin(TrackingRequest request) => _Operation(request);
}

class _Operation implements TrackingOperation {
  _Operation(this.request);
  final TrackingRequest request;
  @override
  Future<TrackingPath> get result async => TrackingPath(
    identity: request.identity,
    samples: [
      for (final time in [0, 13000, 41000, 75000])
        if (fixture.us(time) >= request.start && fixture.us(time) < request.end)
          TrackingSample(
            presentationTime: fixture.us(time),
            status: TrackingStatus.valid,
            transform: time == 0
                ? FrameTransform.identity
                : FrameTransform(1, 0, 1, 0, 1, 2),
          ),
    ],
  );
  @override
  void cancel() {}
}

TrackingSample correction(int time, double x) => TrackingSample(
  presentationTime: fixture.us(time),
  status: TrackingStatus.valid,
  transform: FrameTransform(1, 0, x, 0, 1, 0),
  origin: TrackingSampleOrigin.manual,
);
void main() {
  test('new target anchor correction survives preview and partial reanalysis with one Undo', () async {
    final original = fixture.document();
    final owner = VideoDocumentCubit(original);
    final draft = VideoTargetDraft(
      document: original,
      targetId: 'new-target',
      displayedFrame: Duration.zero,
      region: TrackingRegion(20, 20, 30, 20),
      viewport: TrackingRegion(0, 0, 100, 100),
    );
    final review = VideoTrackingReview.newTarget(
      owner: owner,
      engine: ReviewEngine(),
      draft: draft,
    );
    addTearDown(() async {
      await review.close();
      await owner.close();
    });
    await review.analyze(Duration.zero, fixture.us(100000));
    review.correctRegion(Duration.zero, TrackingRegion(25, 22, 33, 22));
    final corrected = review.preview().targets.last.path!.sampleAtFrame(
      Duration.zero,
    )!;
    expect(corrected.origin, TrackingSampleOrigin.manual);
    expect(corrected.transform, isNot(FrameTransform.identity));
    final anchor = review.analysisAnchor(
      TrackingRequest(
        identity: draft.target.identity,
        start: Duration.zero,
        end: fixture.us(41000),
      ),
    );
    expect(anchor.transform, corrected.transform);
    final unrelated = review.analysis.state.path!.sampleAtFrame(
      fixture.us(75000),
    );
    await review.analyze(Duration.zero, fixture.us(41000));
    final preview = review.preview();
    expect(
      preview.targets.last.path!.sampleAtFrame(Duration.zero),
      same(corrected),
    );
    expect(
      preview.targets.last.path!.sampleAtFrame(fixture.us(75000)),
      same(unrelated),
    );
    expect(owner.state.revision, 0);
    expect(preview.annotations, original.annotations);
    expect(review.apply(), isTrue);
    final applied = owner.state.document;
    owner.undo();
    expect(owner.state.document, same(original));
    owner.redo();
    expect(owner.state.document, same(applied));
  });
  test('multiple reviewed intervals and manual corrections apply together once; unrelated edits survive', () async {
    final owner = VideoDocumentCubit(fixture.document());
    final review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: ReviewEngine(),
      targetId: 'target',
    );
    addTearDown(() async {
      await review.close();
      await owner.close();
    });
    await review.analyze(fixture.us(0), fixture.us(41000));
    review.correct(correction(13000, 4));
    await review.analyze(fixture.us(41000), fixture.us(100000));
    expect(owner.state.revision, 0);
    owner.correctTracking('target', correction(75000, 8));
    owner.commit(owner.state.document.copyWith(title: 'unrelated'));
    final before = owner.state.document;
    final preview = review.preview();
    expect(preview.targets.single.path!.samples.length, 4);
    expect(
      preview.targets.single.path!
          .sampleAtFrame(fixture.us(13000))!
          .transform!
          .tx,
      4,
    );
    expect(
      preview.targets.single.path!
          .sampleAtFrame(fixture.us(75000))!
          .transform!
          .tx,
      8,
    );
    expect(owner.state.document, same(before));
    expect(review.apply(), isTrue);
    expect(owner.state.document.title, 'unrelated');
    owner.undo();
    expect(owner.state.document, same(before));
    expect(() => review.apply(), throwsStateError);
  });
  test('concurrent correction at same frame rejects draft without overwriting committed history', () async {
    final owner = VideoDocumentCubit(fixture.document());
    final review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: ReviewEngine(),
      targetId: 'target',
    );
    addTearDown(() async {
      await review.close();
      await owner.close();
    });
    await review.analyze(fixture.us(0), fixture.us(100000));
    review.correct(correction(13000, 4));
    owner.correctTracking('target', correction(13000, 9));
    final before = owner.state.document;
    expect(() => review.apply(), throwsStateError);
    expect(owner.state.document, same(before));
  });
  test('direct analysis cancellation cannot clear a reviewed interval or adopt a late result', () async {
    final engine = PendingEngine();
    final owner = VideoDocumentCubit(fixture.document());
    final review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: engine,
      targetId: 'target',
    );
    addTearDown(() async {
      await review.close();
      await owner.close();
    });
    final work = review.analyze(fixture.us(0), fixture.us(41000));
    review.analysis.cancelAnalysis();
    engine.jobs.single.completer.complete(
      TrackingPath(
        identity: fixture.targetIdentity,
        samples: [fixture.sample(0)],
      ),
    );
    await work;
    expect(() => review.preview(), throwsStateError);
    expect(owner.state.revision, 0);
  });
  test('cancel review leaves document and borrowed owner available; indexed input validation', () async {
    final owner = VideoDocumentCubit(fixture.document());
    final review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: ReviewEngine(),
      targetId: 'target',
    );
    addTearDown(owner.close);
    await expectLater(
      review.analyze(fixture.us(12000), fixture.us(75000)),
      throwsArgumentError,
    );
    await review.analyze(fixture.us(0), fixture.us(100000));
    expect(() => review.correct(correction(12000, 4)), throwsArgumentError);
    await review.close();
    await review.close();
    expect(owner.isClosed, isFalse);
    expect(owner.state.revision, 0);
    expect(() => review.preview(), throwsStateError);
  });
}
