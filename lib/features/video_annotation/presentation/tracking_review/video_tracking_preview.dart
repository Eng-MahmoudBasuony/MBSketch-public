import '../../../../core/rendering/artwork.dart';
import '../../domain/tracking/video_tracking_review.dart';
import '../workspace/video_ink_cubit.dart';

/// One review owns its prepared preview, while borrowing artwork and document
/// history. Neither analysis nor compilation runs in playback/frame callbacks.
class VideoTrackingPreview {
  VideoTrackingPreview({required this.review, required ArtworkStore artwork})
    : ink = VideoInkCubit(artwork);
  final VideoTrackingReview review;
  final VideoInkCubit ink;
  final _jobs = <Future<void>>{};
  Future<void>? _closing;

  Future<void> refresh() {
    if (_closing != null) return Future.value();
    final snapshot = review.preview();
    final work = ink.prepare(snapshot);
    _jobs.add(work);
    return work.whenComplete(() => _jobs.remove(work));
  }

  Future<void> close() => _closing ??= _dispose();
  Future<void> _dispose() async {
    await ink.close();
    // Flutter picture/image preparation cannot be killed mid native decode.
    // Wait until stale work relinquishes its borrowed artwork store.
    await Future.wait(_jobs.toList());
  }
}
