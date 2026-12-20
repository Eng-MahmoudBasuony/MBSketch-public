import 'dart:ui';

import '../../../../core/document/domain/connection_clearance.dart';
import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/document/domain/project.dart';
import '../direction/composition_score.dart';

Iterable<Scene> routeArrow(Scene scene, Graphic target, Size size) sync* {
  bool edge(Graphic g) {
    final link = g.sourceJson['FlutterConnection'];
    return link is Map && link['routing'] == separatedConnectionRouting;
  }

  if (!edge(target) || scene.graphics.any((g) => edge(g) && g.locked)) return;
  int points(Graphic g) =>
      (g.sourceJson['FlutterConnection']['resolvedPath'] as List?)?.length ?? 0;
  final base = CompositionScore.measure(scene, size);
  for (final order in clearancePreparationCandidates(scene.graphics).take(3)) {
    Graphic update(Graphic g) => !edge(g)
        ? g
        : g.copyWith(
            sourceJson: {
              ...g.sourceJson,
              'FlutterConnection': {
                ...g.sourceJson['FlutterConnection'] as Map,
                clearancePreparationOrderKey: order,
              },
            },
          );
    final next = scene.copyWith(graphics: scene.graphics.map(update).toList());
    if (hasUnsafeClearanceConnection([next])) continue;
    final changed = next.graphics.where((g) => g.id == target.id).singleOrNull;
    if (changed == null || points(changed) >= points(target)) continue;
    final result = CompositionScore.measure(next, size);
    if (result.bends < base.bends && result.cost(size) < base.cost(size)) {
      yield next;
    }
  }
}
