import 'pen_ink.dart';
export 'pen_ink.dart';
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

part 'camera_move.dart';
part 'audio_clip.dart';
part 'scene.dart';
part 'project_settings.dart';
part 'project_settings_json.dart';

enum Entrance { handDrawn, fadeIn, popIn }

enum Transition { none, crossfade, wipe }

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
