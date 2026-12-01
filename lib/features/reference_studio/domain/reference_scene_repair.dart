import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/project.dart';

const referenceBoardKey = 'FlutterReferenceBoardId';

const referenceRepairKey = 'FlutterRepairReferenceArtwork';

/// Repair is explicit. Replace only matching reference artwork; retain the
/// user's scene IDs, layout, timing, transitions, audio and additional layers.
List<Scene> applyReferenceSceneResults(
  List<Scene> existing,
  List<Scene> incoming,
) {
  final result = [...existing];
  for (final scene in incoming) {
    // Batch addition is idempotent even after an explicit repair changes the
    // derived SVG revision. Legacy reference scenes encode the board in their
    // ID; preserve their manual layout and timing instead of adding a copy.
    final boardId = scene.sourceJson[referenceBoardKey];
    if (scene.sourceJson[referenceRepairKey] != true &&
        boardId is String &&
        boardId.isNotEmpty &&
        result.any(
          (s) =>
              s.sourceJson[referenceBoardKey] == boardId ||
              (s.sourceJson['FlutterVisualReference'] is String &&
                  s.id.startsWith('$boardId-')),
        )) {
      continue;
    }
    if (scene.sourceJson[referenceRepairKey] == true) {
      final replacements = {for (final g in scene.graphics) g.id: g};
      var matched = false;
      for (var i = 0; i < result.length; i++) {
        final current = result[i];
        if (!current.graphics.any(
          (g) =>
              replacements.containsKey(g.id) &&
              g.sourceJson['FlutterReferenceSource'] is Map,
        )) {
          continue;
        }
        matched = true;
        result[i] = current.copyWith(
          graphics: [
            for (final g in current.graphics)
              if (replacements.containsKey(g.id) &&
                  g.sourceJson['FlutterReferenceSource'] is Map)
                _replaceArtwork(g, replacements[g.id]!)
              else
                g,
          ],
        );
      }
      if (matched) continue;
    }
    if (!result.any((s) => s.id == scene.id)) result.add(scene);
  }
  return result;
}

Graphic _replaceArtwork(Graphic current, Graphic replacement) {
  final repair = replacement.sourceJson['FlutterReferenceCropRepair'];
  var x = current.x,
      y = current.y,
      width = current.width,
      height = current.height;
  if (repair is Map) {
    Rect read(dynamic v) => Rect.fromLTWH(
      (v[0] as num).toDouble(),
      (v[1] as num).toDouble(),
      (v[2] as num).toDouble(),
      (v[3] as num).toDouble(),
    );
    final previous = current.sourceJson['FlutterReferenceCropRepair'];
    final old = read(
      previous is Map ? previous['repaired'] : repair['original'],
    );
    final next = read(repair['repaired']);
    final sx = width / old.width, sy = height / old.height;
    final dx = (next.center.dx - old.center.dx) * sx;
    final dy = (next.center.dy - old.center.dy) * sy;
    final center =
        current.rect.center +
        Offset(
          dx * math.cos(current.rotation) - dy * math.sin(current.rotation),
          dx * math.sin(current.rotation) + dy * math.cos(current.rotation),
        );
    width = next.width * sx;
    height = next.height * sy;
    x = center.dx - width / 2;
    y = center.dy - height / 2;
  }
  return current.copyWith(
    svg: replacement.svg,
    x: x,
    y: y,
    width: width,
    height: height,
    sourceJson: {
      ...current.sourceJson,
      'FlutterReferenceSource':
          replacement.sourceJson['FlutterReferenceSource'],
      'FlutterReferenceCropRepair': ?repair,
    },
  );
}
