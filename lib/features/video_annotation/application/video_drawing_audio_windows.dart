import '../../../core/rendering/renderer.dart';
import '../domain/tracking_path.dart';
import '../domain/video_annotation_document.dart';
import 'video_ink_plan.dart';

/// One workspace retains only its latest prepared activity. Metadata and audio
/// edits share the immutable windows; changed drawing or tracking invalidates it.
class PreparedVideoDrawingAudio {
  PreparedVideoDrawingAudio._(this.document, this.windows);
  final VideoAnnotationDocument document;
  final List<(double, double)> windows;
  factory PreparedVideoDrawingAudio.prepare(
    VideoInkPlan ink, {
    PreparedVideoDrawingAudio? previous,
  }) {
    final current = ink.document, old = previous?.document;
    final reusable =
        old != null &&
        identical(current.source, old.source) &&
        identical(current.annotations, old.annotations) &&
        identical(current.targets, old.targets) &&
        identical(current.drawingSettings, old.drawingSettings);
    return PreparedVideoDrawingAudio._(
      current,
      reusable ? previous!.windows : videoDrawingAudioWindows(ink),
    );
  }
}

/// Prepared drawing activity on the single movie clock. Lost/unanalysed targets
/// contribute no sound; held VFR images retain their interval until the next PTS.
/// This runs after ink compilation, never from a frame or audio callback.
List<(double, double)> videoDrawingAudioWindows(VideoInkPlan ink) {
  final intervals = <(double, double)>[];
  final source = ink.document.source;
  double seconds(Duration time) =>
      time.inMicroseconds / Duration.microsecondsPerSecond;
  for (final item in ink.ink) {
    final activity = DoodleRenderer.drawingInterval(
      ink.coordinates.settings,
      item.plan,
    );
    if (activity == null) continue;
    final start = activity.start;
    final end = activity.end < seconds(source.duration)
        ? activity.end
        : seconds(source.duration);
    if (end <= start) continue;
    final target = item.target;
    if (target == null) {
      intervals.add((start, end));
      continue;
    }
    final path = target.path;
    if (path == null ||
        target.identity.videoFingerprint != source.fingerprint) {
      continue;
    }
    for (final sample in path.samples) {
      if (sample.status != TrackingStatus.valid) continue;
      final index = source.frameIndexAt(sample.presentationTime);
      final from = seconds(sample.presentationTime);
      final to = seconds(
        index + 1 < source.frameTimes.length
            ? source.frameTimes[index + 1]
            : source.duration,
      );
      final clippedStart = from > start ? from : start;
      final clippedEnd = to < end ? to : end;
      if (clippedEnd > clippedStart) intervals.add((clippedStart, clippedEnd));
    }
  }
  intervals.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(double, double)>[];
  for (final interval in intervals) {
    if (merged.isEmpty || interval.$1 > merged.last.$2) {
      merged.add(interval);
    } else if (interval.$2 > merged.last.$2) {
      merged[merged.length - 1] = (merged.last.$1, interval.$2);
    }
  }
  return List.unmodifiable(merged);
}
