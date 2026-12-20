import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'board_action.dart';
import 'project.dart';
import 'connection_clearance.dart';

part 'clearance_connection.dart';
part 'connection_reservations.dart';
part 'connection_ink.dart';
part 'clearance_preparation.dart';
part 'curved_connection.dart';

/// Resolve explicitly attached connectors when immutable scenes are rebuilt.
/// Ordinary imported drawings never enter this path.
List<Graphic> resolveGraphicConnections(List<Graphic> graphics) {
  if (!graphics.any((g) => g.sourceJson['FlutterConnection'] is Map)) {
    return graphics;
  }
  final byId = {for (final g in graphics) g.id: g};
  final prepared = _prepareClearance(graphics, byId);
  final output = <Graphic>[];
  for (final g in graphics) {
    final link = g.sourceJson['FlutterConnection'];
    if (link is! Map || link['from'] is! String || link['to'] is! String) {
      output.add(g);
      continue;
    }
    final from = byId[link['from']], to = byId[link['to']];
    if (from == null || to == null || from.id == to.id) continue;
    if (isClearanceConnectionRouting(link['routing'])) {
      output.add(prepared[g.id]!);
      continue;
    }
    output.add(_curvedConnection(g, from, to, link));
  }
  return output;
}

/// Candidate spatial ownership rotations for one new shared routing scope.
/// The shortest relationships are the most locally constrained; try their
/// geometric start first without changing committed drawing/layer order.
List<int> clearancePreparationCandidates(List<Graphic> graphics) {
  final byId = {for (final g in graphics) g.id: g};
  final links = graphics.where((g) {
    final link = g.sourceJson['FlutterConnection'];
    return link is Map &&
        link['routing'] == separatedConnectionRouting &&
        byId.containsKey(link['from']) &&
        byId.containsKey(link['to']);
  }).toList()..sort((a, b) => _compareEndpointGeometry(a, b, byId));
  final offsets = List<int>.generate(links.length, (i) => i);
  double distance(int index) {
    final link = links[index].sourceJson['FlutterConnection'] as Map;
    return (byId[link['from']]!.rect.center - byId[link['to']]!.rect.center)
        .distanceSquared;
  }

  offsets.sort((a, b) {
    final order = distance(a).compareTo(distance(b));
    return order == 0 ? a.compareTo(b) : order;
  });
  return List.unmodifiable(
    offsets.where((i) => i != 0).take(maxClearancePreparationCandidates),
  );
}

int _compareEndpointGeometry(Graphic a, Graphic b, Map<String, Graphic> byId) {
  final first = a.sourceJson['FlutterConnection'] as Map;
  final second = b.sourceJson['FlutterConnection'] as Map;
  for (final endpoint in ['from', 'to']) {
    final left = byId[first[endpoint]]!, right = byId[second[endpoint]]!;
    final one = [left.y, left.x, left.width, left.height, left.rotation];
    final two = [right.y, right.x, right.width, right.height, right.rotation];
    for (var i = 0; i < one.length; i++) {
      final comparison = one[i].compareTo(two[i]);
      if (comparison != 0) return comparison;
    }
  }
  return a.id.compareTo(b.id);
}

bool hasUnsafeClearanceConnection(Iterable<Scene> scenes) => scenes.any(
  (scene) => scene.graphics.any((graphic) {
    final link = graphic.sourceJson['FlutterConnection'];
    return link is Map &&
        isClearanceConnectionRouting(link['routing']) &&
        link['routeValid'] != true;
  }),
);

Map<String, dynamic> remapGraphicConnections(
  Graphic graphic,
  Map<String, String> ids,
) {
  final source = {...graphic.sourceJson};
  final link = source['FlutterConnection'];
  if (link is Map) {
    if (ids.containsKey(link['from']) && ids.containsKey(link['to'])) {
      source['FlutterConnection'] = {
        ...link,
        'from': ids[link['from']],
        'to': ids[link['to']],
      };
    } else {
      // Copying just a connector makes an ordinary independently editable SVG.
      source.remove('FlutterConnection');
    }
  }
  return source;
}
