import 'graphic.dart';
export 'graphic.dart';
import 'project_json_values.dart';
import 'project_json_decode.dart';
export 'project_json_values.dart';
import 'output_variant.dart';
import 'drawing_hands.dart';
import 'custom_hand_placement.dart';
import 'graphic_connections.dart';
import 'video_format.dart';
export 'video_format.dart';
import 'board_background.dart';
export 'board_background.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:crypto/crypto.dart';

export 'text_language_fonts.dart';
export 'text_format.dart';

enum Entrance { handDrawn, fadeIn, popIn }

enum Transition { none, crossfade, wipe }

enum CameraEase { linear, easeIn, easeOut, easeInOut }

class CameraMove {
  CameraMove({
    Map<String, dynamic> sourceJson = const {},
    String? id,
    this.start = 0,
    this.end = 2,
    this.fromX = 480,
    this.fromY = 270,
    this.toX = 480,
    this.toY = 270,
    this.fromZoom = 1,
    this.toZoom = 1.5,
    this.ease = CameraEase.linear,
  }) : sourceJson = freezeSource(sourceJson),
       id = id ?? newId();
  final Map<String, dynamic> sourceJson;
  final String id;
  final double start, end, fromX, fromY, toX, toY, fromZoom, toZoom;
  final CameraEase ease;
  bool get enabled => sourceJson['FlutterFocusDisabled'] != true;
  Map<String, dynamic> toJson() => {
    ...sourceJson,
    'FlutterId': id,
    'StartTime': start,
    'EndTime': end,
    'StartFocusX': fromX,
    'StartFocusY': fromY,
    'EndFocusX': toX,
    'EndFocusY': toY,
    'StartZoom': fromZoom,
    'EndZoom': toZoom,
    'Easing': ease.index,
  };
  factory CameraMove.fromJson(Map<String, dynamic> j) => CameraMove(
    sourceJson: freezeSource(j),
    id: j['FlutterId'],
    start: number(j['StartTime']),
    end: number(j['EndTime'], 2),
    fromX: number(j['StartFocusX'], 480),
    fromY: number(j['StartFocusY'], 270),
    toX: number(j['EndFocusX'], 480),
    toY: number(j['EndFocusY'], 270),
    fromZoom: math.max(.01, number(j['StartZoom'], 1)),
    toZoom: math.max(.01, number(j['EndZoom'], 1)),
    ease: CameraEase.values[indexValue(j['Easing'], 4)],
  );
}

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

class ProjectSettings {
  const ProjectSettings({
    this.sourceJson = const {},
    this.board = 0,
    this.boardBackground = BoardBackground.board,
    this.backgroundColor = 0xffffffff,
    this.showBrand = false,
    this.brandCorner = 'bottomRight',
    this.strokeColor = 0xff000000,
    this.strokeWidth = 2,
    this.entrance = Entrance.handDrawn,
    this.revealRasterImages = false,
    this.hand = 0,
    this.customHand,
    this.customHandPlacement = CustomHandPlacement.legacy,
    this.transition = Transition.none,
    this.transitionDuration = .6,
    this.aspect = 0,
    this.videoWidth,
    this.videoHeight,
    this.videoRate = VideoRate.standard,
    this.movCodec = MovCodec.alpha,
    this.audioChannels = 2,
    this.audioSampleRate = 48000,
    this.startTimecode = '00:00:00:00',
  });
  final Map<String, dynamic> sourceJson;
  final int board, strokeColor, hand, aspect;
  final BoardBackground boardBackground;
  final int backgroundColor;
  // Snapshot branding metadata is retained for lossless project round trips.
  // It never enables a personal overlay in video preview or video export.
  final bool showBrand;
  final String brandCorner;
  bool get isTransparent => boardBackground == BoardBackground.transparent;
  final String? customHand;
  final CustomHandPlacement customHandPlacement;
  final double strokeWidth, transitionDuration;
  final Entrance entrance;
  final bool revealRasterImages;
  final Transition transition;
  final int? videoWidth, videoHeight;
  final VideoRate videoRate;
  final MovCodec movCodec;
  final int audioChannels, audioSampleRate;
  final String startTimecode;
  Size get outputSize => videoWidth != null && videoHeight != null
      ? Size(videoWidth!.toDouble(), videoHeight!.toDouble())
      : legacySize * 2;
  Size get size => videoWidth != null && videoHeight != null
      ? outputSize * (540 / math.min(videoWidth!, videoHeight!))
      : legacySize;
  Size get legacySize => switch (aspect) {
    1 => const Size(540, 960),
    2 => const Size(540, 540),
    _ => const Size(960, 540),
  };
  Color get background => switch (board) {
    1 => const Color(0xff222222),
    2 => const Color(0xff006400),
    _ => const Color(0xffffffff),
  };
  ProjectSettings copyWith({
    int? board,
    BoardBackground? boardBackground,
    int? backgroundColor,
    bool? showBrand,
    String? brandCorner,
    int? strokeColor,
    double? strokeWidth,
    Entrance? entrance,
    bool? revealRasterImages,
    int? hand,
    String? customHand,
    CustomHandPlacement? customHandPlacement,
    Transition? transition,
    double? transitionDuration,
    int? aspect,
    int? videoWidth,
    int? videoHeight,
    VideoRate? videoRate,
    MovCodec? movCodec,
    int? audioChannels,
    int? audioSampleRate,
    String? startTimecode,
  }) => ProjectSettings(
    sourceJson: freezeSource(sourceJson),
    board: board ?? this.board,
    boardBackground: boardBackground ?? this.boardBackground,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    showBrand: showBrand ?? this.showBrand,
    brandCorner: brandCorner ?? this.brandCorner,
    strokeColor: strokeColor ?? this.strokeColor,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    entrance: entrance ?? this.entrance,
    revealRasterImages: revealRasterImages ?? this.revealRasterImages,
    hand: hand ?? this.hand,
    customHand: customHand ?? this.customHand,
    customHandPlacement: customHandPlacement ?? this.customHandPlacement,
    transition: transition ?? this.transition,
    transitionDuration: transitionDuration ?? this.transitionDuration,
    aspect: aspect ?? this.aspect,
    videoWidth: videoWidth ?? (aspect == null ? this.videoWidth : null),
    videoHeight: videoHeight ?? (aspect == null ? this.videoHeight : null),
    videoRate: videoRate ?? this.videoRate,
    movCodec: movCodec ?? this.movCodec,
    audioChannels: audioChannels ?? this.audioChannels,
    audioSampleRate: audioSampleRate ?? this.audioSampleRate,
    startTimecode: startTimecode ?? this.startTimecode,
  );
  Map<String, dynamic> toJson() => {
    for (final entry in sourceJson.entries)
      if (entry.key != 'MBSketchCustomHandPlacement') entry.key: entry.value,
    'BoardType': board,
    'MBSketchBackground': boardBackground.name,
    'MBSketchBackgroundColor': backgroundColor,
    'MBSketchShowBrand': showBrand,
    'MBSketchBrandCorner': brandCorner,
    'StrokeColorHex': '#${strokeColor.toRadixString(16).padLeft(8, '0')}',
    'StrokeWidth': strokeWidth,
    'EntranceStyle': entrance.index,
    'FlutterRevealRasterImages': revealRasterImages,
    'HandStyle': hand,
    'FlutterCustomHand': customHand,
    if (customHandPlacement != CustomHandPlacement.legacy)
      'MBSketchCustomHandPlacement': customHandPlacement.toJson(),
    'SceneTransition': transition.index,
    'TransitionDurationSeconds': transitionDuration,
    'AspectRatio': aspect,
    'VideoWidth': videoWidth,
    'VideoHeight': videoHeight,
    'VideoRate': videoRate.name,
    'MovCodec': movCodec.name,
    'AudioChannels': audioChannels,
    'AudioSampleRate': audioSampleRate,
    'StartTimecode': startTimecode,
  };
  factory ProjectSettings.fromJson(Map<String, dynamic> j) => ProjectSettings(
    sourceJson: freezeSource(j),
    board: indexValue(j['BoardType'], 3),
    boardBackground: BoardBackground.parse(j['MBSketchBackground']),
    showBrand: j['MBSketchShowBrand'] == true,
    brandCorner:
        const [
          'bottomRight',
          'bottomLeft',
          'topRight',
          'topLeft',
        ].contains(j['MBSketchBrandCorner'])
        ? j['MBSketchBrandCorner'] as String
        : 'bottomRight',
    backgroundColor: j['MBSketchBackgroundColor'] is num
        ? (j['MBSketchBackgroundColor'] as num).toInt() | 0xff000000
        : 0xffffffff,
    strokeColor: parseColor(j['StrokeColorHex']),
    strokeWidth: math.max(.1, number(j['StrokeWidth'], 2)),
    entrance: Entrance.values[indexValue(j['EntranceStyle'], 3)],
    revealRasterImages: j['FlutterRevealRasterImages'] == true,
    hand: indexValue(j['HandStyle'], 6 + additionalHands.length),
    customHand: j['FlutterCustomHand'],
    customHandPlacement: CustomHandPlacement.fromJson(
      j['MBSketchCustomHandPlacement'],
    ),
    transition: Transition.values[indexValue(j['SceneTransition'], 3)],
    transitionDuration: math.max(
      .05,
      number(j['TransitionDurationSeconds'], .6),
    ),
    aspect: indexValue(j['AspectRatio'], 3),
    videoWidth: validVideoDimensions(j['VideoWidth'], j['VideoHeight'])
        ? j['VideoWidth'] as int
        : null,
    videoHeight: validVideoDimensions(j['VideoWidth'], j['VideoHeight'])
        ? j['VideoHeight'] as int
        : null,
    videoRate:
        VideoRate.values.where((v) => v.name == j['VideoRate']).firstOrNull ??
        VideoRate.standard,
    movCodec:
        MovCodec.values.where((v) => v.name == j['MovCodec']).firstOrNull ??
        MovCodec.alpha,
    audioChannels: j['AudioChannels'] == 1 ? 1 : 2,
    audioSampleRate: [44100, 48000, 96000].contains(j['AudioSampleRate'])
        ? j['AudioSampleRate'] as int
        : 48000,
    startTimecode:
        j['StartTimecode'] is String &&
            validTimecode(
              j['StartTimecode'] as String,
              VideoRate.values
                      .where((v) => v.name == j['VideoRate'])
                      .firstOrNull ??
                  VideoRate.standard,
            )
        ? j['StartTimecode'] as String
        : '00:00:00:00',
  );
}

class DoodleProject {
  DoodleProject({
    Map<String, dynamic> sourceJson = const {},
    String? id,
    this.title = 'Untitled Project',
    List<Scene>? scenes,
    ProjectSettings settings = const ProjectSettings(
      boardBackground: BoardBackground.quietPaper,
    ),
    this.music,
    List<OutputVariant> outputVariants = const [],
  }) : sourceJson = freezeSource(sourceJson),
       settings = isFrozenSource(settings.sourceJson)
           ? settings
           : settings.copyWith(),
       outputVariants = List.unmodifiable(outputVariants),
       id = id ?? newId(),
       scenes = List.unmodifiable(scenes ?? [Scene()]);
  final Map<String, dynamic> sourceJson;
  final String id, title;
  final List<Scene> scenes;
  final ProjectSettings settings;
  final AudioClip? music;
  final List<OutputVariant> outputVariants;
  DoodleProject copyWith({
    Map<String, dynamic>? sourceJson,
    String? title,
    List<Scene>? scenes,
    ProjectSettings? settings,
    AudioClip? music,
    bool clearMusic = false,
    List<OutputVariant>? outputVariants,
  }) => DoodleProject(
    sourceJson: clearMusic
        ? {...(sourceJson ?? this.sourceJson), 'AudioPath': null}
        : sourceJson ?? this.sourceJson,
    id: id,
    title: title ?? this.title,
    scenes: scenes ?? this.scenes,
    settings: settings ?? this.settings,
    music: clearMusic ? null : music ?? this.music,
    outputVariants: outputVariants ?? this.outputVariants,
  );
  Map<String, dynamic> toJson() => {
    ...sourceJson,
    'FlutterSchema': 1,
    'FlutterId': id,
    'Title': title,
    'Settings': settings.toJson(),
    'Scenes': [
      ...scenes.indexed.map(
        (entry) => {...entry.$2.toJson(), 'Index': entry.$1 + 1},
      ),
      {
        'Name': '+',
        'Index': scenes.length + 1,
        'Graphics': [],
        'CameraEffects': [],
      },
    ],
    if (outputVariants.isNotEmpty ||
        sourceJson.containsKey('FlutterOutputVariants'))
      'FlutterOutputVariants': outputVariants.map((v) => v.toJson()).toList(),
    'FlutterMusic': music?.toJson(),
    if (music != null) ...{
      'AudioVolume': music!.volume * 100,
      'AudioTrimStart': music!.trimStart,
      'AudioTrimEnd': music!.trimEnd,
    },
  };
  String encode() => jsonEncode(toJson());
  factory DoodleProject.decode(String data) =>
      DoodleProject.fromJson(decodeProjectJson(data) as Map<String, dynamic>);

  /// Decode an already parsed document without another JSON string round trip.
  factory DoodleProject.fromJson(Map<String, dynamic> j) {
    if (j['Scenes'] is! List) {
      throw const FormatException('This is not an MBSketch project.');
    }
    if (number(j['FlutterSchema'], 1) > 1) {
      throw const FormatException('This project requires a newer version.');
    }
    final scenes = (j['Scenes'] as List)
        .where((s) => s['Name'] != '+')
        .map((s) => Scene.fromJson(Map<String, dynamic>.from(s)))
        .toList();
    return DoodleProject(
      sourceJson: freezeSource(j),
      id: j['FlutterId'],
      title: j['Title'] ?? 'Untitled Project',
      scenes: scenes.isEmpty ? [Scene()] : scenes,
      settings: ProjectSettings.fromJson(
        Map<String, dynamic>.from(j['Settings'] ?? {}),
      ),
      outputVariants: (j['FlutterOutputVariants'] as List? ?? [])
          .map((v) => OutputVariant.fromJson(Map<String, dynamic>.from(v)))
          .toList(),
      music: j['FlutterMusic'] == null
          ? null
          : AudioClip.fromJson(j['FlutterMusic']),
    );
  }
}

bool validVideoDimensions(dynamic w, dynamic h) =>
    w is int &&
    h is int &&
    w >= 64 &&
    h >= 64 &&
    w <= 8192 &&
    h <= 8192 &&
    w.isEven &&
    h.isEven &&
    w * h <= 33554432;
