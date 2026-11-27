import 'project.dart';

/// Established narration arrangement and validation, shared by document drafts.
const maxSceneAudioClips = 32;
const maxSceneAudioBytes = 64 * 1024 * 1024;

/// Opt-in ownership for partitions of one continuous narration production.
/// Legacy scenes keep their established per-scene normalization policy.
const sceneNarrationGroupKey = 'FlutterNarrationMixGroup';
const maxNarrationGroupLength = 128;
String? sceneNarrationMixGroup(Scene scene) {
  final value = scene.sourceJson[sceneNarrationGroupKey];
  return value is String &&
          value.trim().isNotEmpty &&
          value.length <= maxNarrationGroupLength
      ? 'narration:$value'
      : null;
}

List<SceneAudioClip> arrangeSceneAudio(
  List<SceneAudioClip> clips,
  bool sequential,
) {
  var cursor = 0.0;
  return List.unmodifiable(
    clips.map((c) {
      final next = sequential ? c.copyWith(start: cursor) : c;
      cursor += c.duration;
      return next;
    }),
  );
}

String? validateSceneAudio(List<SceneAudioClip> clips) {
  if (clips.length > maxSceneAudioClips) return 'Too many audio clips.';
  final ids = <String>{};
  var end = 0.0;
  final sorted = [...clips]..sort((a, b) => a.start.compareTo(b.start));
  for (final c in sorted) {
    if (c.id.isEmpty ||
        !ids.add(c.id) ||
        !c.start.isFinite ||
        c.start < 0 ||
        !c.sourceDuration.isFinite ||
        c.sourceDuration <= 0 ||
        !c.duration.isFinite ||
        c.duration <= 0 ||
        !c.clip.trimStart.isFinite ||
        c.clip.trimStart < 0 ||
        !c.clip.trimEnd.isFinite ||
        c.clip.trimEnd < 0 ||
        !c.clip.volume.isFinite ||
        c.clip.volume < 0 ||
        c.clip.volume > 1) {
      return 'Invalid audio timing.';
    }
    if (c.start < end - 1e-6) return 'Voiceover clips cannot overlap.';
    end = c.start + c.duration;
  }
  return null;
}

/// Manual shortening/overhang remains on the legacy per-scene path. Complete
/// recorded partitions opt in without changing any stored timing or metadata.
String? completeSceneNarrationGroup(Scene scene, double duration) {
  final group = sceneNarrationMixGroup(scene);
  if (group == null ||
      scene.audioClips.isEmpty ||
      validateSceneAudio(scene.audioClips) != null ||
      scene.audioClips.any(
        (placement) =>
            !placement.start.isFinite ||
            placement.start < 0 ||
            !placement.duration.isFinite ||
            placement.duration <= 0 ||
            !placement.sourceDuration.isFinite ||
            placement.sourceDuration <= 0 ||
            placement.start + placement.duration > duration + 1e-9,
      )) {
    return null;
  }
  return group;
}
