import '../../../../core/document/domain/project.dart' show AudioClip;
import '../../../../core/rendering/audio_timeline.dart';
import '../video_annotation_document.dart';
import 'video_audio_edits.dart';

/// A source video is referenced on disk; added audio retains its existing
/// embedded clip. The mixer can prepare both without inventing legacy scenes.
class VideoAudioInput {
  const VideoAudioInput({required this.region, this.externalPath});
  final AudioRegion region;
  final String? externalPath;
}

/// Existing trim, gain, narration-lane and FFmpeg mix rules are authoritative.
/// This plan is prepared after edits, never from a video-frame callback.
class VideoAudioPlan {
  VideoAudioPlan._(this.document, this.inputs);
  final VideoAnnotationDocument document;
  final List<VideoAudioInput> inputs;

  factory VideoAudioPlan.prepare(
    VideoAnnotationDocument document, {
    List<(double, double)>? drawingWindows,
  }) {
    final validation = VideoAudioEdits.validationError(
      document,
      document.audio,
    );
    if (validation != null) throw StateError(validation);
    double seconds(Duration value) =>
        value.inMicroseconds / Duration.microsecondsPerSecond;
    if (document.audio.any((audio) => audio.clip.drawingOnly) &&
        drawingWindows == null) {
      throw UnsupportedError(
        'Drawing-gated audio requires prepared ink activity.',
      );
    }
    var previousEnd = 0.0;
    for (final window in drawingWindows ?? const <(double, double)>[]) {
      if (!window.$1.isFinite ||
          !window.$2.isFinite ||
          window.$1 < previousEnd ||
          window.$2 <= window.$1 ||
          window.$2 > seconds(document.source.duration)) {
        throw ArgumentError('Invalid drawing activity windows.');
      }
      previousEnd = window.$2;
    }
    final source = document.source;
    final inputs = <VideoAudioInput>[];
    if (source.hasAudio && document.originalAudioVolume > 0) {
      if (source.firstPresentationTime.isNegative) {
        // A negative media origin requires explicitly qualified audio mapping.
        // Do not silently clamp it to zero via the legacy trim implementation.
        throw UnsupportedError(
          'Negative source audio origin is not qualified.',
        );
      }
      inputs.add(
        VideoAudioInput(
          externalPath: source.path,
          region: AudioRegion(
            AudioClip(
              name: '',
              data: '',
              volume: document.originalAudioVolume,
              trimStart: seconds(source.firstPresentationTime),
              trimEnd: seconds(source.firstPresentationTime + source.duration),
            ),
            start: 0,
            duration: seconds(source.duration),
          ),
        ),
      );
    }
    for (final audio in document.audio) {
      final start = seconds(audio.start), duration = seconds(audio.duration);
      // AudioRegion applies its envelope before delay, so absolute movie-clock
      // activity must be clipped and translated into this clip's local time.
      final localWindows = audio.clip.drawingOnly
          ? <(double, double)>[
              for (final window in drawingWindows!)
                if (window.$2 > start && window.$1 < start + duration)
                  (
                    (window.$1 > start ? window.$1 : start) - start,
                    (window.$2 < start + duration
                            ? window.$2
                            : start + duration) -
                        start,
                  ),
            ]
          : null;
      inputs.add(
        VideoAudioInput(
          region: AudioRegion(
            audio.clip,
            start: start,
            duration: duration,
            drawingWindows: localWindows == null
                ? null
                : List.unmodifiable(localWindows),
            mixGroup: audio.clip.drawingOnly
                ? '${document.id}:drawing'
                : document.id,
          ),
        ),
      );
    }
    return VideoAudioPlan._(document, List.unmodifiable(inputs));
  }

  String get filter => inputs.isEmpty
      ? throw StateError('No audio inputs to mix.')
      : audioMixFilter(inputs.map((input) => input.region).toList());
}
