import '../../../core/document/domain/project.dart' show SceneAudioClip;
import '../../audio_leveling/domain/audio_leveling.dart';
import '../domain/video_annotation_document.dart';
import 'video_audio_edits.dart';

List<NarrationEntry> videoNarrationEntries(
  VideoAnnotationDocument document,
  List<VideoAudioPlacement> audio,
) => List.unmodifiable([
  for (final item in audio)
    NarrationEntry(
      document.id,
      document.title,
      SceneAudioClip(
        id: item.id,
        clip: item.clip,
        start: item.start.inMicroseconds / Duration.microsecondsPerSecond,
        sourceDuration:
            item.sourceDuration.inMicroseconds / Duration.microsecondsPerSecond,
      ),
    ),
]);

/// Reuses the same prepared-payload compatibility rules as the drawing editor,
/// preserving exact rational video placement and decoded source duration.
List<VideoAudioPlacement> leveledVideoNarration(
  VideoAnnotationDocument document,
  List<VideoAudioPlacement> audio,
  List<PreparedAudioLevel> results,
) {
  final byKey = validatePreparedNarration(
    videoNarrationEntries(document, audio),
    results,
  );
  if (!results.any((row) => row.changed)) return audio;
  final next = [
    for (final item in audio)
      if (byKey[(document.id, item.id)] case final PreparedAudioLevel row
          when row.changed)
        VideoAudioPlacement(
          id: item.id,
          clip: row.output,
          start: item.start,
          sourceDuration: item.sourceDuration,
        )
      else
        item,
  ];
  final error = VideoAudioEdits.validationError(document, next);
  if (error != null) throw FormatException(error);
  return List.unmodifiable(next);
}
