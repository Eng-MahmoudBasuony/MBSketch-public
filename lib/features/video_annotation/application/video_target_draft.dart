import '../domain/tracking_path.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_region.dart';
import '../domain/video_annotation_document.dart';
import '../domain/video_source.dart';
import '../domain/video_tracking_target.dart';

/// A target/optional annotation link prepared against an exact displayed frame.
/// Analysis and preview do not mutate history. Applying retains intervening
/// unrelated edits but rejects a changed source or edited link destination.
class VideoTargetDraft {
  VideoTargetDraft({
    required VideoAnnotationDocument document,
    required String targetId,
    required Duration displayedFrame,
    required TrackingRegion region,
    required TrackingRegion viewport,
    String? annotationId,
  }) : documentId = document.id,
       source = document.source,
       annotation = annotationId == null
           ? null
           : document.annotations.where((a) => a.id == annotationId).single,
       target = VideoTrackingTarget(
         identity: TrackingIdentity(
           videoFingerprint: document.source.fingerprint,
           targetId: targetId,
           targetRevision: 0,
         ),
         anchorTime: displayedFrame,
         region: region,
         viewport: viewport,
       ) {
    if (source.frameAt(displayedFrame) != displayedFrame ||
        displayedFrame >= source.duration ||
        document.targets.any((existing) => existing.id == targetId) ||
        (annotation?.graphic.locked ?? false)) {
      throw ArgumentError('Invalid target draft context.');
    }
    if (annotation?.targetId != null) {
      throw UnsupportedError(
        'Rebinding tracked artwork requires an explicit coordinate conversion.',
      );
    }
    // Reuse the document's geometry/identity rules; no second viewport policy.
    document.copyWith(targets: [...document.targets, target]);
  }
  final String documentId;
  final VideoSource source;
  final VideoTrackingTarget target;
  final VideoAnnotation? annotation;

  VideoAnnotationDocument preview(
    VideoAnnotationDocument current,
    TrackingPath path,
  ) {
    if (current.id != documentId ||
        !identical(current.source, source) ||
        current.targets.any((existing) => existing.id == target.id) ||
        path.identity != target.identity) {
      throw StateError('Target draft belongs to a changed document or source.');
    }
    final previous = annotation;
    if (previous != null &&
        !current.annotations.any((a) => identical(a, previous))) {
      throw StateError('Target link destination changed during analysis.');
    }
    final anchorSample = path.sampleAtFrame(target.anchorTime);
    if (anchorSample?.status != TrackingStatus.valid ||
        (anchorSample?.origin != TrackingSampleOrigin.manual &&
            anchorSample?.transform != FrameTransform.identity)) {
      throw StateError('A target draft requires a valid anchor sample.');
    }
    // The initial analysis anchors artwork in the selected source coordinates.
    // An explicit manual correction may move that anchor without rebasing the
    // artwork or accepting an unexplained transform from an analysis worker.
    return current.copyWith(
      targets: [...current.targets, target.withPath(path)],
      annotations: previous == null
          ? current.annotations
          : [
              for (final item in current.annotations)
                identical(item, previous)
                    ? VideoAnnotation(
                        graphic: item.graphic,
                        timing: item.timing,
                        targetId: target.id,
                        exitMotion: item.exitMotion,
                        exitDirection: item.exitDirection,
                      )
                    : item,
            ],
    );
  }
}
