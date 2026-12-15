import 'package:flutter/foundation.dart' show listEquals;

import '../../../../core/document/domain/project.dart';
import '../../../reference_studio/domain/animation/artwork_separation_policy.dart';
import '../../../reference_studio/domain/artwork_completion_policy.dart';

/// Returns null if IDs collide. Invalid separation paths throw FormatException.
Scene? separatedDraft(
  Scene scene,
  String graphicId,
  List<ArtworkSeparationPart> parts,
) {
  final original = scene.graphics.where((g) => g.id == graphicId).toList();
  if (original.length != 1 ||
      scene.graphics.map((g) => g.id).toSet().length != scene.graphics.length) {
    return null;
  }

  final separated = separateArtwork(original.single, parts);
  final untouched = scene.graphics
      .where((g) => g.id != graphicId)
      .map((g) => g.id)
      .toSet();
  if (separated.any((g) => untouched.contains(g.id))) return null;

  return replaceSeparatedArtwork(scene, graphicId, separated);
}

/// Null rejects the draft. Returning the input scene preserves history for
/// an unchanged completion.
Scene? completedDraft(Scene scene, Map<String, Graphic> replacements) {
  if (replacements.isEmpty) return null;
  final graphics = scene.graphics;
  final ids = graphics.map((g) => g.id).toSet();
  if (ids.length != graphics.length || !ids.containsAll(replacements.keys)) {
    return null;
  }
  for (final g in graphics) {
    final replacement = replacements[g.id];
    if (replacement != null &&
        (g.locked ||
            !g.visible ||
            replacement.id != g.id ||
            replacement.svg == null ||
            replacement.svg!.isEmpty ||
            replacement.sourceJson['FlutterReferenceSource'] is! Map)) {
      return null;
    }
  }
  if (graphics.every((g) {
    final replacement = replacements[g.id];
    if (replacement == null) return true;
    final before = g.sourceJson['FlutterReferenceSource'];
    final after = replacement.sourceJson['FlutterReferenceSource'];
    return replacement.svg == g.svg &&
        before is Map &&
        after is Map &&
        before['png'] == after['png'] &&
        before['crop'] is List &&
        after['crop'] is List &&
        listEquals(before['crop'] as List, after['crop'] as List);
  })) {
    return scene;
  }

  return replaceCompletedArtwork(scene, replacements);
}
