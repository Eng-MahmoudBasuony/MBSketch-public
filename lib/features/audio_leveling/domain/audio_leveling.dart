import '../../../core/document/domain/project.dart';

typedef AudioLevelKey = (String sceneId, String clipId);

const defaultNarrationLufs = -16.0;
const minimumNarrationLufs = -30.0;
const maximumNarrationLufs = -10.0;
const narrationTruePeakCeiling = -1.0;
const loudnessMatchTolerance = .5;
const maximumPreparedAudioBytes = 512 * 1024 * 1024;

class NarrationEntry {
  const NarrationEntry(this.sceneId, this.sceneName, this.audio);
  final String sceneId, sceneName;
  final SceneAudioClip audio;
  AudioLevelKey get key => (sceneId, audio.id);
}

/// Stable scene grouping for a captured narration draft. This projection never
/// mutates the source entries or reorders clips within their original scene.
class NarrationGroup {
  NarrationGroup(this.sceneId, Iterable<NarrationEntry> entries)
    : entries = List.unmodifiable(entries);
  final String sceneId;
  final List<NarrationEntry> entries;
  String get sceneName => entries.first.sceneName;
}

List<NarrationGroup> groupNarrationEntries(Iterable<NarrationEntry> entries) {
  final groups = <String, List<NarrationEntry>>{};
  for (final entry in entries) {
    (groups[entry.sceneId] ??= []).add(entry);
  }
  return List.unmodifiable([
    for (final entry in groups.entries) NarrationGroup(entry.key, entry.value),
  ]);
}

List<NarrationEntry> projectNarration(DoodleProject project) =>
    List.unmodifiable([
      for (final scene in project.scenes)
        for (final audio in scene.audioClips)
          NarrationEntry(scene.id, scene.name, audio),
    ]);

class LoudnessMeasurement {
  const LoudnessMeasurement({
    this.integrated,
    this.truePeak,
    this.range = 0,
    this.threshold = -70,
  });
  final double? integrated, truePeak;
  final double range, threshold;
  bool get audible =>
      integrated != null &&
      integrated!.isFinite &&
      truePeak != null &&
      truePeak!.isFinite;
  bool matches(double target) =>
      audible &&
      (integrated! - target).abs() <= loudnessMatchTolerance &&
      truePeak! <= narrationTruePeakCeiling;
}

class PreparedAudioLevel {
  const PreparedAudioLevel(
    this.entry,
    this.output,
    this.before,
    this.after,
    this.target,
  );
  final NarrationEntry entry;
  final AudioClip output;
  final LoudnessMeasurement before, after;
  final double target;
  bool get changed => !identical(output, entry.audio.clip);
  bool get atTarget => !before.audible || after.matches(target);
}

bool validNarrationTarget(double value) =>
    value.isFinite &&
    value >= minimumNarrationLufs &&
    value <= maximumNarrationLufs;

/// Only audio payload/gain and decoded legacy duration may change. All other
/// document objects and timing are borrowed verbatim from the immutable source.
DoodleProject leveledNarrationProject(
  DoodleProject source,
  List<PreparedAudioLevel> results,
) {
  final byKey = validatePreparedNarration(projectNarration(source), results);
  if (!results.any((r) => r.changed)) return source;
  return source.copyWith(
    scenes: [
      for (final scene in source.scenes)
        if (!scene.audioClips.any(
          (c) => byKey[(scene.id, c.id)]?.changed == true,
        ))
          scene
        else
          scene.copyWith(
            audioClips: [
              for (final audio in scene.audioClips)
                if (byKey[(scene.id, audio.id)]
                    case final PreparedAudioLevel row when row.changed)
                  SceneAudioClip(
                    id: audio.id,
                    clip: row.output,
                    start: audio.start,
                    sourceDuration: row.entry.audio.sourceDuration,
                  )
                else
                  audio,
            ],
          ),
    ],
  );
}

/// Shared compatibility check for committed documents and temporary audio drafts.
/// Timing, clip identity and original payload ownership are never inferred from
/// a prepared codec result. Each owner decides its own atomic commit boundary.
Map<AudioLevelKey, PreparedAudioLevel> validatePreparedNarration(
  List<NarrationEntry> narration,
  List<PreparedAudioLevel> results,
) {
  final entries = {for (final entry in narration) entry.key: entry};
  final byKey = <AudioLevelKey, PreparedAudioLevel>{};
  for (final result in results) {
    final old = entries[result.entry.key];
    final audio = result.entry.audio;
    final output = result.output;
    if (old == null ||
        byKey.containsKey(result.entry.key) ||
        !identical(old.audio.clip, audio.clip) ||
        old.audio.start != audio.start ||
        (old.audio.sourceDuration != 0 &&
            old.audio.sourceDuration != audio.sourceDuration) ||
        !audio.sourceDuration.isFinite ||
        audio.sourceDuration <= 0 ||
        audio.duration <= 0 ||
        output.name != audio.clip.name ||
        output.trimStart != audio.clip.trimStart ||
        output.trimEnd != audio.clip.trimEnd ||
        output.drawingOnly != audio.clip.drawingOnly ||
        !output.volume.isFinite ||
        output.volume < 0 ||
        output.volume > 1 ||
        !validNarrationTarget(result.target) ||
        !result.atTarget ||
        (result.changed &&
            (output.data.isEmpty ||
                output.volume != 1 ||
                !identical(
                  output.beforeLeveling,
                  audio.clip.beforeLeveling ?? audio.clip,
                )))) {
      throw const FormatException('Invalid loudness draft.');
    }
    byKey[result.entry.key] = result;
  }
  return byKey;
}
