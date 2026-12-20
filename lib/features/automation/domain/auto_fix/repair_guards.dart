import 'package:collection/collection.dart';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';

/// A change to an original carried forward in later scenes would make the
/// object jump at the cut. Keep both ends of every such link fixed.
Set<String> anchors(DoodleProject project) => {
  for (final scene in project.scenes)
    for (final g in scene.graphics)
      if (g.sourceJson[boardKeepKey] case final String id) id,
};

bool stableScene(Set<String> anchors, Scene source, Scene candidate) {
  if (source.graphics.length != candidate.graphics.length) return false;
  for (final (i, g) in source.graphics.indexed) {
    final next = candidate.graphics[i];
    if (g.id != next.id ||
        g.duration != next.duration ||
        g.delay != next.delay) {
      return false;
    }
    if ((g.locked || g.carried || anchors.contains(g.id)) &&
        !identical(g, next) &&
        !const DeepCollectionEquality().equals(g.toJson(), next.toJson())) {
      return false;
    }
  }
  return true;
}

bool safeReview(Map<String, Object> before, Map<String, Object> after) {
  if (after['omitted'] != 0 ||
      (after['untrackedLayers'] as int) > (before['untrackedLayers'] as int)) {
    return false;
  }
  final remaining = [...before['issues'] as List];
  for (final issue in after['issues'] as List) {
    final index = remaining.indexWhere(
      (prior) => const [
        'scene',
        'layer',
        'otherLayer',
        'clip',
        'code',
      ].every((key) => prior[key] == issue[key]),
    );
    if (index < 0) return false;
    remaining.removeAt(index);
  }
  return true;
}
