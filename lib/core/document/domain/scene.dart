part of 'project.dart';

class Scene {
  Scene({
    Map<String, dynamic> sourceJson = const {},
    String? id,
    this.name = '1',
    List<Graphic> graphics = const [],
    List<CameraMove> cameras = const [],
    this.transitionOverride = 0,
    double holdDuration = 0,
    AudioClip? voiceover,
    List<SceneAudioClip>? audioClips,
    this.audioSequential = true,
  }) : sourceJson = freezeSource(sourceJson),
       audioClips = List.unmodifiable(
         audioClips ??
             (voiceover == null
                 ? []
                 : [
                     SceneAudioClip(
                       id: newId(),
                       clip: voiceover,
                       start: 0,
                       sourceDuration: 0,
                     ),
                   ]),
       ),
       holdDuration = number(holdDuration).clamp(0, 3600),
       id = id ?? newId(),
       graphics = List.unmodifiable(resolveGraphicConnections(graphics)),
       cameras = List.unmodifiable(cameras);
  final Map<String, dynamic> sourceJson;
  final String id, name;
  final List<Graphic> graphics;
  final List<CameraMove> cameras;
  final int transitionOverride;

  /// Extra still time after graphics and camera motion finish, in seconds.
  final double holdDuration;
  final List<SceneAudioClip> audioClips;
  final bool audioSequential;
  AudioClip? get voiceover => audioClips.isEmpty ? null : audioClips.first.clip;
  Scene copyWith({
    Map<String, dynamic>? sourceJson,
    String? id,
    String? name,
    List<Graphic>? graphics,
    List<CameraMove>? cameras,
    int? transitionOverride,
    double? holdDuration,
    AudioClip? voiceover,
    bool clearVoice = false,
    List<SceneAudioClip>? audioClips,
    bool? audioSequential,
  }) => Scene(
    sourceJson: clearVoice
        ? {...(sourceJson ?? this.sourceJson), 'VoiceoverPath': null}
        : sourceJson ?? this.sourceJson,
    id: id ?? this.id,
    name: name ?? this.name,
    graphics: graphics ?? this.graphics,
    cameras: cameras ?? this.cameras,
    transitionOverride: transitionOverride ?? this.transitionOverride,
    holdDuration: holdDuration ?? this.holdDuration,
    audioClips: clearVoice
        ? []
        : audioClips ??
              (voiceover == null
                  ? this.audioClips
                  : this.audioClips.isEmpty
                  ? [
                      SceneAudioClip(
                        id: newId(),
                        clip: voiceover,
                        start: 0,
                        sourceDuration: 0,
                      ),
                    ]
                  : [
                      this.audioClips.first.copyWith(clip: voiceover),
                      ...this.audioClips.skip(1),
                    ]),
    audioSequential: audioSequential ?? this.audioSequential,
  );
  bool get _legacyAudio =>
      audioClips.length <= 1 &&
      (audioClips.isEmpty ||
          (audioClips.single.sourceDuration == 0 &&
              audioClips.single.start == 0));
  Map<String, dynamic> toJson() => {
    ...sourceJson,
    'FlutterId': id,
    'Name': name,
    'Graphics': graphics.map((g) => g.toJson()).toList(),
    'CameraEffects': cameras.map((c) => c.toJson()).toList(),
    'TransitionOverride': transitionOverride,
    'FlutterHoldDuration': holdDuration,
    'FlutterVoiceover': _legacyAudio ? voiceover?.toJson() : null,
    'FlutterAudioClips': _legacyAudio
        ? null
        : audioClips.map((c) => c.toJson()).toList(),
    'FlutterAudioSequential': audioSequential,
    if (voiceover != null) ...{
      'VoiceoverTrimStart': voiceover!.trimStart,
      'VoiceoverTrimEnd': voiceover!.trimEnd,
    },
  };
  factory Scene.fromJson(Map<String, dynamic> j) {
    final sceneId = j['FlutterId'];
    final voiceover = j['FlutterVoiceover'] == null
        ? null
        : AudioClip.fromJson(j['FlutterVoiceover']);
    final rawClips = j['FlutterAudioClips'] as List?;
    final clips =
        rawClips
            ?.map((c) => SceneAudioClip.fromJson(Map<String, dynamic>.from(c)))
            .toList() ??
        (voiceover != null && sceneId is String && sceneId.isNotEmpty
            ? [
                SceneAudioClip(
                  id: legacyVoiceoverClipId(sceneId),
                  clip: voiceover,
                  start: 0,
                  sourceDuration: 0,
                ),
              ]
            : null);
    return Scene(
      sourceJson: freezeSource(j),
      id: j['FlutterId'],
      name: j['Name'] ?? 'Scene',
      graphics: (j['Graphics'] as List? ?? [])
          .map((g) => Graphic.fromJson(Map<String, dynamic>.from(g)))
          .toList(),
      cameras: (j['CameraEffects'] as List? ?? [])
          .map((c) => CameraMove.fromJson(Map<String, dynamic>.from(c)))
          .toList(),
      transitionOverride: indexValue(j['TransitionOverride'], 4),
      holdDuration: number(j['FlutterHoldDuration']),
      audioClips: clips,
      audioSequential: j['FlutterAudioSequential'] != false,
      voiceover: voiceover,
    );
  }
}
