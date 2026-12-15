part of 'project.dart';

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
