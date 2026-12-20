part of 'project.dart';

const _penInkKey = 'MBSketchPenInkV1';
const _retainInkKey = 'MBSketchRetainPressureInk';

extension _ProjectSettingsJson on ProjectSettings {
  Map<String, dynamic> encodeSettings() => {
    for (final entry in sourceJson.entries)
      if (entry.key != 'MBSketchCustomHandPlacement' &&
          entry.key != _penInkKey &&
          entry.key != _retainInkKey)
        entry.key: entry.value,
    if (penInk != defaultPenInk)
      _penInkKey: {'style': penInk.style.name, 'strength': penInk.strength},
    if (retainPressureInk) _retainInkKey: true,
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
}

ProjectSettings _decodeSettings(Map<String, dynamic> j) => ProjectSettings(
  sourceJson: freezeSource(j),
  penInk: decodePenInk(j[_penInkKey]),
  retainPressureInk: j[_retainInkKey] == true,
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
  transitionDuration: math.max(.05, number(j['TransitionDurationSeconds'], .6)),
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
