import '../../../core/document/domain/project.dart' show SceneAudioClip;
import '../../../core/document/domain/scene_audio_rules.dart';
import '../domain/video_annotation_document.dart';

/// Audio document intents retain annotation/target identity and never decode
/// media. Preparation belongs to the borrowed mixer after a committed edit.
class VideoAudioEdits {
  static VideoAnnotationDocument originalVolume(
    VideoAnnotationDocument document,
    double volume,
  ) {
    validateVolume(volume);
    return volume == document.originalAudioVolume
        ? document
        : document.copyWith(originalAudioVolume: volume);
  }

  static void validateVolume(double volume) {
    if (!volume.isFinite || volume < 0 || volume > 1) {
      throw ArgumentError.value(volume, 'volume');
    }
  }

  static VideoAnnotationDocument add(
    VideoAnnotationDocument document,
    VideoAudioPlacement placement,
  ) {
    if (document.audio.any((item) => item.id == placement.id)) {
      throw StateError('Audio identity already exists.');
    }
    final audio = [...document.audio, placement];
    final error = validationError(document, audio);
    if (error != null) throw ArgumentError(error);
    return document.copyWith(audio: audio);
  }

  static VideoAnnotationDocument replace(
    VideoAnnotationDocument document,
    VideoAudioPlacement placement,
  ) {
    final previous = document.audio.where((item) => item.id == placement.id);
    if (previous.isEmpty) throw StateError('Audio placement no longer exists.');
    if (samePlacement(previous.single, placement)) return document;
    final audio = [
      for (final item in document.audio)
        item.id == placement.id ? placement : item,
    ];
    final error = validationError(document, audio);
    if (error != null) throw ArgumentError(error);
    return document.copyWith(audio: audio);
  }

  static VideoAnnotationDocument remove(
    VideoAnnotationDocument document,
    String id,
  ) => document.audio.any((item) => item.id == id)
      ? document.copyWith(audio: document.audio.where((item) => item.id != id))
      : document;

  static bool samePlacement(VideoAudioPlacement a, VideoAudioPlacement b) =>
      a.id == b.id &&
      a.start == b.start &&
      a.sourceDuration == b.sourceDuration &&
      (identical(a.clip, b.clip) ||
          (a.clip.name == b.clip.name &&
              a.clip.data == b.clip.data &&
              a.clip.trimStart == b.clip.trimStart &&
              a.clip.trimEnd == b.clip.trimEnd &&
              a.clip.volume == b.clip.volume &&
              a.clip.drawingOnly == b.clip.drawingOnly &&
              identical(a.clip.beforeLeveling, b.clip.beforeLeveling)));

  /// The same conflict result drives draft feedback and committed intents.
  static String? validationError(
    VideoAnnotationDocument document,
    List<VideoAudioPlacement> audio,
  ) {
    final clips = [
      for (final placement in audio)
        SceneAudioClip(
          id: placement.id,
          clip: placement.clip,
          start:
              placement.start.inMicroseconds / Duration.microsecondsPerSecond,
          sourceDuration:
              placement.sourceDuration.inMicroseconds /
              Duration.microsecondsPerSecond,
        ),
    ];
    String? error;
    if (clips.every((c) => !c.clip.drawingOnly)) {
      // Preserve the established narration-only validation path and messages.
      error = validateSceneAudio(clips);
    } else if (clips.length > maxSceneAudioClips) {
      error = 'Too many audio clips.';
    } else if (clips.map((c) => c.id).toSet().length != clips.length) {
      error = 'Invalid audio timing.';
    } else {
      // Narration and drawing sound are independent lanes, like legacy music
      // and voiceover. Clips within either lane retain shared validation.
      error = validateSceneAudio(
        clips.where((c) => !c.clip.drawingOnly).toList(),
      );
      if (error == null) {
        error = validateSceneAudio(
          clips.where((c) => c.clip.drawingOnly).toList(),
        );
        if (error == 'Voiceover clips cannot overlap.') {
          error = 'Drawing sound clips cannot overlap.';
        }
      }
    }
    if (error != null) return error;
    return audio.any(
          (item) => item.start + item.duration > document.source.duration,
        )
        ? 'Audio extends beyond the source video.'
        : null;
  }
}
