import 'dart:convert';
import 'dart:ui';

import 'package:crypto/crypto.dart';

/// Persisted presentation overrides. Artwork, narration and drawing order remain
/// owned by the source document; an output never contains duplicate assets.
class OutputVariant {
  OutputVariant({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.sourceRevision,
    required List<OutputScene> scenes,
  }) : scenes = List.unmodifiable(scenes);
  final String id, name, sourceRevision;
  final int width, height;
  final List<OutputScene> scenes;
  Size get size => Size(width.toDouble(), height.toDouble());
  OutputVariant renamed(String value) => OutputVariant(
    id: id,
    name: value,
    width: width,
    height: height,
    sourceRevision: sourceRevision,
    scenes: scenes,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'width': width,
    'height': height,
    'sourceRevision': sourceRevision,
    'scenes': scenes.map((s) => s.toJson()).toList(),
  };
  factory OutputVariant.fromJson(Map<String, dynamic> j) => OutputVariant(
    id: j['id'] as String,
    name: j['name'] as String,
    width: j['width'] as int,
    height: j['height'] as int,
    sourceRevision: j['sourceRevision'] as String,
    scenes: (j['scenes'] as List)
        .map((s) => OutputScene.fromJson(Map<String, dynamic>.from(s)))
        .toList(),
  );
}

class OutputScene {
  OutputScene({
    required this.sceneId,
    required List<OutputPlacement> placements,
    List<OutputCamera> cameras = const [],
  }) : placements = List.unmodifiable(placements),
       cameras = List.unmodifiable(cameras);
  final String sceneId;
  final List<OutputPlacement> placements;
  final List<OutputCamera> cameras;
  Map<String, dynamic> toJson() => {
    'sceneId': sceneId,
    'placements': placements.map((p) => p.toJson()).toList(),
    'cameras': cameras.map((c) => c.toJson()).toList(),
  };
  factory OutputScene.fromJson(Map<String, dynamic> j) => OutputScene(
    sceneId: j['sceneId'] as String,
    cameras: (j['cameras'] as List? ?? [])
        .map((c) => OutputCamera.fromJson(Map<String, dynamic>.from(c)))
        .toList(),
    placements: (j['placements'] as List)
        .map((p) => OutputPlacement.fromJson(Map<String, dynamic>.from(p)))
        .toList(),
  );
}

class OutputPlacement {
  const OutputPlacement({
    required this.graphicId,
    required this.x,
    required this.y,
    required this.scale,
    required this.rotation,
  });
  final String graphicId;
  final double x, y, scale, rotation;
  Map<String, dynamic> toJson() => {
    'graphicId': graphicId,
    'x': x,
    'y': y,
    'scale': scale,
    'rotation': rotation,
  };
  factory OutputPlacement.fromJson(Map<String, dynamic> j) => OutputPlacement(
    graphicId: j['graphicId'] as String,
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    scale: (j['scale'] as num).toDouble(),
    rotation: (j['rotation'] as num).toDouble(),
  );
}

/// Composition identity excludes shared narration/music and display titles.
/// Current plans use drawing reveal timing, never inferred word alignment.
String outputSourceRevision(Map<String, dynamic> json) {
  final composition = Map<String, dynamic>.from(json)
    ..remove('FlutterOutputVariants')
    ..remove('Title')
    ..remove('FlutterMusic')
    ..remove('AudioVolume')
    ..remove('AudioTrimStart')
    ..remove('AudioTrimEnd');
  composition['Scenes'] = [
    for (final scene in json['Scenes'] as List? ?? const [])
      Map<String, dynamic>.from(scene as Map)
        ..remove('FlutterVoiceover')
        ..remove('FlutterAudioClips')
        ..remove('FlutterAudioSequential')
        ..remove('VoiceoverTrimStart')
        ..remove('VoiceoverTrimEnd'),
  ];
  return sha256.convert(utf8.encode(jsonEncode(composition))).toString();
}

class OutputCamera {
  const OutputCamera({
    required this.start,
    required this.end,
    required this.fromX,
    required this.fromY,
    required this.toX,
    required this.toY,
    required this.fromZoom,
    required this.toZoom,
  });
  final double start, end, fromX, fromY, toX, toY, fromZoom, toZoom;
  Map<String, dynamic> toJson() => {
    'start': start,
    'end': end,
    'fromX': fromX,
    'fromY': fromY,
    'toX': toX,
    'toY': toY,
    'fromZoom': fromZoom,
    'toZoom': toZoom,
  };
  factory OutputCamera.fromJson(Map<String, dynamic> j) => OutputCamera(
    start: (j['start'] as num).toDouble(),
    end: (j['end'] as num).toDouble(),
    fromX: (j['fromX'] as num).toDouble(),
    fromY: (j['fromY'] as num).toDouble(),
    toX: (j['toX'] as num).toDouble(),
    toY: (j['toY'] as num).toDouble(),
    fromZoom: (j['fromZoom'] as num).toDouble(),
    toZoom: (j['toZoom'] as num).toDouble(),
  );
}
