import '../../../core/document/domain/graphic.dart';
import '../../../core/document/domain/project_json_values.dart' show freezeSource;
import '../../../core/document/domain/project.dart' show AudioClip, ProjectSettings;
import '../../../core/document/domain/element_exit.dart' show ExitMotion, ExitDirection;
import 'annotation_timing.dart';
import 'video_source.dart';
import 'tracking_path.dart';
import 'video_tracking_target.dart';

/// Existing graphic/font/SVG payload, with explicit video-clock behavior.
class VideoAnnotation {
  VideoAnnotation({
    required Graphic graphic,
    required this.timing,
    this.targetId,
    this.exitMotion = ExitMotion.fade,
    this.exitDirection = ExitDirection.right,
  }) : graphic = graphic.copyWith(
         sourceJson: freezeSource(graphic.sourceJson),
       ) {
    if (![
          graphic.x,
          graphic.y,
          graphic.width,
          graphic.height,
          graphic.rotation,
          graphic.fontSize,
        ].every((v) => v.isFinite) ||
        graphic.width <= 0 ||
        graphic.height <= 0 ||
        graphic.fontSize <= 0) {
      throw ArgumentError('Invalid annotation geometry.');
    }
    if (graphic.id.isEmpty || (targetId?.isEmpty ?? false)) {
      throw ArgumentError('Invalid annotation identity.');
    }
  }
  final Graphic graphic;
  String get id => graphic.id;
  final AnnotationTiming timing;
  final String? targetId;
  final ExitMotion exitMotion;
  final ExitDirection exitDirection;
}

class VideoAudioPlacement {
  VideoAudioPlacement({
    required this.id,
    required this.clip,
    required this.start,
    required this.sourceDuration,
  }) {
    final length =
        sourceDuration.inMicroseconds / Duration.microsecondsPerSecond;
    if (id.isEmpty ||
        start.isNegative ||
        sourceDuration <= Duration.zero ||
        ![clip.trimStart, clip.trimEnd, clip.volume].every((v) => v.isFinite) ||
        clip.trimStart < 0 ||
        clip.trimStart >= length ||
        clip.trimEnd < 0 ||
        (clip.trimEnd > 0 &&
            (clip.trimEnd <= clip.trimStart || clip.trimEnd > length)) ||
        clip.volume < 0 ||
        clip.volume > 1) {
      throw ArgumentError('Invalid audio placement.');
    }
  }
  final String id;
  final AudioClip clip;
  final Duration start, sourceDuration;
  Duration get duration => Duration(
    microseconds:
        (((clip.trimEnd > 0
                        ? clip.trimEnd
                        : sourceDuration.inMicroseconds /
                              Duration.microsecondsPerSecond) -
                    clip.trimStart) *
                Duration.microsecondsPerSecond)
            .round(),
  );
}

/// Independent document; no legacy scenes, scene transitions or document history.
/// Lists are frozen, while approved graphic and audio assets are reused by reference.
class VideoAnnotationDocument {
  factory VideoAnnotationDocument({
    required String id,
    required String title,
    required VideoSource source,
    Iterable<VideoAnnotation> annotations = const [],
    Iterable<VideoTrackingTarget> targets = const [],
    Iterable<VideoAudioPlacement> audio = const [],
    ProjectSettings drawingSettings = const ProjectSettings(),
    double originalAudioVolume = 1,
  }) => VideoAnnotationDocument._(
    id: id,
    title: title,
    source: source,
    annotations: annotations,
    targets: targets,
    audio: audio,
    drawingSettings: drawingSettings,
    originalAudioVolume: originalAudioVolume,
  );

  VideoAnnotationDocument._({
    required this.id,
    required this.title,
    required this.source,
    required Iterable<VideoAnnotation> annotations,
    required Iterable<VideoTrackingTarget> targets,
    required Iterable<VideoAudioPlacement> audio,
    required this.drawingSettings,
    required this.originalAudioVolume,
    VideoAnnotationDocument? previous,
  }) : annotations = identical(annotations, previous?.annotations)
           ? previous!.annotations
           : List.unmodifiable(annotations),
       targets = identical(targets, previous?.targets)
           ? previous!.targets
           : List.unmodifiable(targets),
       audio = identical(audio, previous?.audio)
           ? previous!.audio
           : List.unmodifiable(audio) {
    if (id.isEmpty ||
        !originalAudioVolume.isFinite ||
        originalAudioVolume < 0 ||
        originalAudioVolume > 1) {
      throw ArgumentError('Invalid video document.');
    }
    _unique(this.annotations.map((a) => a.id));
    _unique(this.targets.map((t) => t.id));
    _unique(this.audio.map((a) => a.id));
    final reusableTargets = identical(source, previous?.source)
        ? previous!._targetsById
        : const <String, VideoTrackingTarget>{};
    for (final target in this.targets) {
      // Immutable unchanged target paths were validated already. Audio, title
      // and drawing edits must not scan a long video's tracking samples again.
      if (identical(target, reusableTargets[target.id])) continue;
      if (target.identity.videoFingerprint != source.fingerprint) continue;
      if (target.anchorTime >= source.duration ||
          target.viewport.x + target.viewport.width > source.width ||
          target.viewport.y + target.viewport.height > source.height ||
          target.region.x < target.viewport.x ||
          target.region.y < target.viewport.y ||
          target.region.x + target.region.width >
              target.viewport.x + target.viewport.width ||
          target.region.y + target.region.height >
              target.viewport.y + target.viewport.height) {
        throw ArgumentError('Tracking target is outside its video viewport.');
      }
      for (final sample in target.path?.samples ?? const <TrackingSample>[]) {
        if (source.frameAt(sample.presentationTime) !=
            sample.presentationTime) {
          throw ArgumentError(
            'Tracking sample does not address a source frame.',
          );
        }
      }
    }
    final ids = this.targets.map((t) => t.id).toSet();
    if (this.annotations.any(
      (a) => a.targetId != null && !ids.contains(a.targetId),
    )) {
      throw ArgumentError('Annotation references a missing tracking target.');
    }
  }
  final String id, title;
  final VideoSource source;
  final List<VideoAnnotation> annotations;
  final List<VideoTrackingTarget> targets;
  final List<VideoAudioPlacement> audio;
  late final Map<String, VideoTrackingTarget> _targetsById = {
    for (final target in targets) target.id: target,
  };
  final ProjectSettings drawingSettings;
  final double originalAudioVolume;

  static void _unique(Iterable<String> values) {
    final seen = <String>{};
    for (final value in values) {
      if (value.isEmpty || !seen.add(value)) {
        throw ArgumentError('Duplicate or empty document identity.');
      }
    }
  }

  VideoAnnotationDocument copyWith({
    String? title,
    VideoSource? source,
    Iterable<VideoAnnotation>? annotations,
    Iterable<VideoTrackingTarget>? targets,
    Iterable<VideoAudioPlacement>? audio,
    ProjectSettings? drawingSettings,
    double? originalAudioVolume,
  }) => VideoAnnotationDocument._(
    previous: this,
    id: id,
    title: title ?? this.title,
    source: source ?? this.source,
    annotations: annotations ?? this.annotations,
    targets: targets ?? this.targets,
    audio: audio ?? this.audio,
    drawingSettings: drawingSettings ?? this.drawingSettings,
    originalAudioVolume: originalAudioVolume ?? this.originalAudioVolume,
  );

  bool sameContents(VideoAnnotationDocument other) =>
      id == other.id &&
      title == other.title &&
      identical(source, other.source) &&
      identical(drawingSettings, other.drawingSettings) &&
      originalAudioVolume == other.originalAudioVolume &&
      _same(annotations, other.annotations) &&
      _same(targets, other.targets) &&
      _same(audio, other.audio);
  static bool _same(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  List<AnnotationTimingConflict> get annotationConflicts =>
      AnnotationSchedule.conflicts(
        annotations
            .where((a) => a.graphic.visible)
            .map((a) => TimedAnnotation(id: a.id, timing: a.timing)),
        source.duration,
      );
  List<VideoAudioPlacement> get audioOverflows => List.unmodifiable(
    audio.where((a) => a.start + a.duration > source.duration),
  );
  List<VideoTrackingTarget> get incompatibleTargets => List.unmodifiable(
    targets.where((t) => t.identity.videoFingerprint != source.fingerprint),
  );
}
