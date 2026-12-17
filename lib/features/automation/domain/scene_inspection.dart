import 'dart:math';

import '../../../core/document/domain/graphic.dart';
import '../../../core/document/domain/raster_artwork.dart';
import '../../../core/rendering/timeline.dart';

/// All times are absolute project seconds except explicitly named durations
/// and delays. Hidden layers have no planned drawing interval.
Map<String, dynamic> inspectScenePage(
  SceneSegment segment, {
  required String snapshotId,
  required int offset,
  required int limit,
  required String? nextCursor,
}) {
  final scene = segment.plan.scene;
  final origin = segment.contentStart;
  final graphics = scene.graphics;
  final visible = segment.plan.graphics;
  var visibleIndex = graphics.take(offset).where((g) => g.visible).length;
  final end = min(offset + limit, graphics.length);
  return {
    'snapshotId': snapshotId,
    'sceneId': scene.id,
    'startSeconds': segment.start,
    'contentStartSeconds': origin,
    'endSeconds': segment.end,
    'graphicCount': graphics.length,
    'cameraCount': scene.cameras.length,
    'audioCount': scene.audioClips.length,
    'graphics': [
      for (var i = offset; i < end; i++)
        _graphic(
          graphics[i],
          i,
          origin,
          graphics[i].visible ? visible[visibleIndex++] : null,
        ),
    ],
    'cameras': [
      for (final move in scene.cameras.skip(offset).take(limit))
        {
          'id': move.id,
          'enabled': move.enabled,
          'startSeconds': origin + move.start,
          'endSeconds': origin + move.end,
          'fromZoom': move.fromZoom,
          'toZoom': move.toZoom,
          'fromX': move.fromX,
          'fromY': move.fromY,
          'toX': move.toX,
          'toY': move.toY,
          'ease': move.ease.name,
        },
    ],
    'audio': [
      for (final audio in scene.audioClips.skip(offset).take(limit))
        {
          'startSeconds': origin + audio.start,
          if (audio.duration > 0) 'durationSeconds': audio.duration,
        },
    ],
    'nextCursor': ?nextCursor,
  };
}

Map<String, dynamic> _graphic(
  Graphic g,
  int index,
  double origin,
  GraphicPlan? planned,
) {
  final text = g.text;
  // Keep labels and text bounded without splitting surrogate pairs.
  const maxRunes = 1024;
  String excerpt(String s) => String.fromCharCodes(s.runes.take(maxRunes));
  final label = excerpt(g.name);
  final content = text == null ? null : excerpt(text);
  return {
    'id': g.id,
    'index': index,
    'kind': rasterArtwork(g) != null
        ? 'image'
        : text != null
        ? 'text'
        : 'svg',
    'label': label,
    'text': ?content,
    'truncated': label != g.name || content != text,
    'visible': g.visible,
    'locked': g.locked,
    if (g.groupId != null) 'groupId': g.groupId,
    'x': g.x,
    'y': g.y,
    'width': g.width,
    'height': g.height,
    'rotation': g.rotation,
    'delaySeconds': g.delay,
    'durationSeconds': g.duration,
    if (planned != null) ...{
      'startSeconds': origin + planned.start,
      'endSeconds': origin + planned.start + planned.duration,
    },
  };
}
