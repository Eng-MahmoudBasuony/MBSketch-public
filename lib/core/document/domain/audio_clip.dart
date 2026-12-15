part of 'project.dart';

class AudioClip {
  const AudioClip({
    required this.name,
    required this.data,
    this.trimStart = 0,
    this.trimEnd = 0,
    this.volume = 1,
    this.drawingOnly = false,
    this.beforeLeveling,
  });
  final String name, data;

  /// One preserved pre-processing source; processed data remains the common
  /// playback/export payload. Never nest processing backups.
  final AudioClip? beforeLeveling;
  final double trimStart, trimEnd, volume;
  final bool drawingOnly;
  Map<String, dynamic> toJson() => {
    'name': name,
    'data': data,
    'trimStart': trimStart,
    'trimEnd': trimEnd,
    'volume': volume,
    'drawingOnly': drawingOnly,
    if (beforeLeveling != null) 'beforeLeveling': beforeLeveling!.toJson(),
  };
  factory AudioClip.fromJson(Map<String, dynamic> j) => AudioClip(
    name: j['name'],
    data: j['data'],
    trimStart: number(j['trimStart']),
    trimEnd: number(j['trimEnd']),
    volume: number(j['volume'], 1),
    drawingOnly: j['drawingOnly'] == true,
    beforeLeveling: j['beforeLeveling'] is Map
        ? AudioClip.fromJson({
            ...Map<String, dynamic>.from(j['beforeLeveling']),
            'beforeLeveling': null,
          })
        : null,
  );
}

/// A placement on the scene clock; trim remains a property of its source.
class SceneAudioClip {
  const SceneAudioClip({
    required this.id,
    required this.clip,
    required this.start,
    required this.sourceDuration,
  });
  final String id;
  final AudioClip clip;
  final double start, sourceDuration;
  double get duration =>
      (clip.trimEnd > 0
          ? clip.trimEnd.clamp(0, sourceDuration)
          : sourceDuration) -
      clip.trimStart;
  SceneAudioClip copyWith({AudioClip? clip, double? start}) => SceneAudioClip(
    id: id,
    clip: clip ?? this.clip,
    start: start ?? this.start,
    sourceDuration: sourceDuration,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'clip': clip.toJson(),
    'start': start,
    'sourceDuration': sourceDuration,
  };
  factory SceneAudioClip.fromJson(Map<String, dynamic> j) => SceneAudioClip(
    id: j['id'] as String,
    clip: AudioClip.fromJson(j['clip']),
    start: number(j['start']),
    sourceDuration: number(j['sourceDuration']),
  );
}

/// Legacy files persist a scene identity and one voiceover, but no clip ID.
/// Derive that slot's runtime identity without changing its legacy JSON format
/// or any explicit modern clip identity. Hashing also keeps arbitrary scene IDs
/// safe for downstream cache keys.
String legacyVoiceoverClipId(String sceneId) =>
    'legacy-voiceover-${sha256.convert(utf8.encode(sceneId))}';
