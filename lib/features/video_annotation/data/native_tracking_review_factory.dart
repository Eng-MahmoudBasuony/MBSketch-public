import '../domain/contracts/tracking_engine.dart';
import '../domain/tracking/verified_tracking_engine.dart';
import '../domain/sessions/video_document_cubit.dart';
import '../domain/contracts/video_inspector.dart';
import '../domain/video_target_draft.dart';
import '../domain/tracking/video_tracking_review.dart';
import 'native_tracking_engine.dart';

/// Desktop composition only. Native source inspection and analysis are owned
/// per operation; the review borrows the factory's executable and inspector.
class NativeTrackingReviewFactory {
  NativeTrackingReviewFactory({
    required this.executable,
    required this.inspector,
  });
  final String executable;
  final VideoInspector inspector;

  VideoTrackingReview newTarget(
    VideoDocumentCubit owner,
    VideoTargetDraft draft,
  ) {
    late final VideoTrackingReview review;
    review = VideoTrackingReview.newTarget(
      owner: owner,
      engine: _engine(() => review),
      draft: draft,
    );
    return review;
  }

  VideoTrackingReview existingTarget(
    VideoDocumentCubit owner,
    String targetId,
  ) {
    late final VideoTrackingReview review;
    review = VideoTrackingReview.existingTarget(
      owner: owner,
      engine: _engine(() => review),
      targetId: targetId,
    );
    return review;
  }

  TrackingEngine _engine(VideoTrackingReview Function() review) =>
      VerifiedTrackingEngine(
        inspector: inspector,
        resolveSource: (_) => review().currentSource,
        engine: NativeTrackingEngine(
          executable: executable,
          resolveInput: (request) async {
            final current = review();
            final anchor = current.analysisAnchor(request);
            return NativeTrackingInput(
              videoPath: current.currentSource.path,
              identity: request.identity,
              target: anchor.region,
              viewport: anchor.viewport,
              anchorTransform: anchor.transform,
            );
          },
        ),
      );
}
