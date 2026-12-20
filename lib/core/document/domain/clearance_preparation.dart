part of 'graphic_connections.dart';

Map<String, Graphic> _prepareClearance(
  List<Graphic> graphics,
  Map<String, Graphic> byId,
) {
  // Port ownership is spatial preparation, independent of the committed pen
  // order. Speech synchronization may reorder reveals or remap copied IDs;
  // neither operation may silently change already-reviewed connector SVGs.
  final clearanceLinks = graphics.where((g) {
    final link = g.sourceJson['FlutterConnection'];
    return link is Map &&
        isClearanceConnectionRouting(link['routing']) &&
        byId.containsKey(link['from']) &&
        byId.containsKey(link['to']) &&
        link['from'] != link['to'];
  }).toList()..sort((a, b) => _compareEndpointGeometry(a, b, byId));
  final prepared = <String, Graphic>{};
  final reserved = <Graphic>[];
  var attempts = 0;
  bool prepare(List<Graphic> scope, int index) {
    if (index == scope.length) return true;
    final g = scope[index];
    final link = g.sourceJson['FlutterConnection'] as Map;
    final alternatives = link['routing'] == separatedConnectionRouting
        ? maxClearanceRouteAlternatives
        : 1;
    for (var choice = 0; choice < alternatives; choice++) {
      if (++attempts > maxClearanceJointAttempts) return false;
      final routed = _clearanceConnection(
        g,
        byId[link['from']]!,
        byId[link['to']]!,
        graphics,
        reserved,
        link,
        alternative: choice,
      );
      prepared[g.id] = routed;
      if ((routed.sourceJson['FlutterConnection'] as Map)['routeValid'] !=
          true) {
        continue;
      }
      reserved.add(routed);
      if (prepare(scope, index + 1)) return true;
      reserved.removeLast();
    }
    return false;
  }

  // Existing v1 routes keep their established order and geometry. New v2
  // routes reserve them, rather than altering an old saved route implicitly.
  for (final g in clearanceLinks.where(
    (g) =>
        (g.sourceJson['FlutterConnection'] as Map)['routing'] ==
        clearanceConnectionRouting,
  )) {
    final link = g.sourceJson['FlutterConnection'] as Map;
    final routed = _clearanceConnection(
      g,
      byId[link['from']]!,
      byId[link['to']]!,
      graphics,
      reserved,
      link,
    );
    prepared[g.id] = routed;
    reserved.add(routed);
  }
  final scopes = <({Rect bounds, List<Graphic> links})>[];
  for (final g in clearanceLinks.where(
    (g) =>
        (g.sourceJson['FlutterConnection'] as Map)['routing'] ==
        separatedConnectionRouting,
  )) {
    final box = (g.sourceJson['FlutterConnection'] as Map)['bounds'];
    final bounds =
        box is List &&
            box.length == 4 &&
            box.every((v) => v is num && v.isFinite)
        ? Rect.fromLTWH(
            (box[0] as num).toDouble(),
            (box[1] as num).toDouble(),
            (box[2] as num).toDouble(),
            (box[3] as num).toDouble(),
          )
        : Rect.zero;
    var combined = bounds;
    final links = <Graphic>[g];
    // Routes in disjoint bounds cannot affect one another. Keep their finite
    // candidate sets and backtracking budgets local; overlapping bounds merge.
    for (var i = 0; i < scopes.length;) {
      if (combined.overlaps(scopes[i].bounds)) {
        combined = combined.expandToInclude(scopes[i].bounds);
        links.addAll(scopes.removeAt(i).links);
        i = 0;
      } else {
        i++;
      }
    }
    links.sort((a, b) => _compareEndpointGeometry(a, b, byId));
    scopes.add((bounds: combined, links: links));
  }
  for (final scope in scopes) {
    final offsets = {
      for (final graphic in scope.links)
        (graphic.sourceJson['FlutterConnection']
                as Map)[clearancePreparationOrderKey] ??
            0,
    };
    if (offsets.length == 1 &&
        offsets.single is int &&
        (offsets.single as int) > 0 &&
        (offsets.single as int) < scope.links.length) {
      final offset = (offsets.single as int) % scope.links.length;
      final ordered = [
        ...scope.links.skip(offset),
        ...scope.links.take(offset),
      ];
      scope.links.setAll(0, ordered);
    }
    attempts = 0;
    if (scopes.length <= maxClearanceRoutingScopes && prepare(scope.links, 0)) {
      continue;
    }
    for (final g in scope.links) {
      final link = g.sourceJson['FlutterConnection'] as Map;
      prepared[g.id] = g.copyWith(
        sourceJson: {
          ...g.sourceJson,
          'FlutterConnection': {...link, 'routeValid': false},
        },
      );
    }
  }
  return prepared;
}
