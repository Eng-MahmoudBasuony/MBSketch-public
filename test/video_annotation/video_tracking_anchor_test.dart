import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking/video_tracking_review.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_tracking_review_test.dart' show ReviewEngine;

void main() {
  test('partial native ROI uses current zoom/translation; loss needs an explicit manual anchor', () async {
    final owner = VideoDocumentCubit(fixture.fixture());
    final review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: ReviewEngine(),
      targetId: 'target',
    );
    addTearDown(() async {
      await review.close();
      await owner.close();
    });
    final identity = review.target.identity;
    final zoom = review.analysisAnchor(
      TrackingRequest(
        identity: identity,
        start: fixture.ms(40),
        end: fixture.ms(2000),
      ),
    );
    expect(zoom.region.toCoordinates(), [140, 230, 360, 48]);
    expect(zoom.transform, FrameTransform(1.2, 0, 20, 0, 1.2, -10));
    final lost = TrackingRequest(
      identity: identity,
      start: fixture.ms(90),
      end: fixture.ms(2000),
    );
    expect(() => review.analysisAnchor(lost), throwsStateError);
    review.correct(
      TrackingSample(
        presentationTime: fixture.ms(90),
        status: TrackingStatus.valid,
        transform: FrameTransform(1, 0, 10, 0, 1, -20),
        origin: TrackingSampleOrigin.manual,
      ),
    );
    expect(review.analysisAnchor(lost).region.toCoordinates(), [
      110,
      180,
      300,
      40,
    ]);
    expect(owner.state.revision, 0);
    final unchanged = review.analysisAnchor(
      TrackingRequest(
        identity: identity,
        start: Duration.zero,
        end: fixture.ms(2000),
      ),
    );
    expect(unchanged.region.toCoordinates(), [100, 200, 300, 40]);
    expect(review.analysis.state.path!.validSampleCount, 3);
  });
}
