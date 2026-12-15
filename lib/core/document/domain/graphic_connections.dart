import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'project.dart';
import 'connection_clearance.dart';

part 'clearance_connection.dart';

/// Resolve explicitly attached connectors when immutable scenes are rebuilt.
/// Ordinary imported drawings never enter this path.
List<Graphic> resolveGraphicConnections(List<Graphic> graphics) {
  if (!graphics.any((g) => g.sourceJson['FlutterConnection'] is Map)) {
    return graphics;
  }
  final byId = {for (final g in graphics) g.id: g};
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
    final a = _anchor(from, to.rect.center), b = _anchor(to, from.rect.center);
    final horizontal = (b.dx - a.dx).abs() > (b.dy - a.dy).abs();
    final c1 = horizontal
        ? Offset((a.dx + b.dx) / 2, a.dy)
        : Offset(a.dx, (a.dy + b.dy) / 2);
    final c2 = horizontal
        ? Offset((a.dx + b.dx) / 2, b.dy)
        : Offset(b.dx, (a.dy + b.dy) / 2);
    final boundsPoints = [a, c1, c2, b];
    var d =
        'M${a.dx} ${a.dy} C${c1.dx} ${c1.dy} ${c2.dx} ${c2.dy} ${b.dx} ${b.dy}';
    if (link['arrow'] == true && (b - c2).distance > .01) {
      final v = (b - c2) / (b - c2).distance;
      final normal = Offset(-v.dy, v.dx);
      final left = b - v * 9 + normal * 4, right = b - v * 9 - normal * 4;
      boundsPoints.addAll([left, right]);
      d += ' M${left.dx} ${left.dy} L${b.dx} ${b.dy} L${right.dx} ${right.dy}';
    }
    final rect = _connectionBounds(boundsPoints).inflate(1.25);
    final rawStroke = link['stroke'];
    final stroke =
        rawStroke is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(rawStroke)
        ? rawStroke
        : '#222222';
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}" viewBox="${rect.left} ${rect.top} ${rect.width} ${rect.height}"><path d="$d" stroke="$stroke" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>';
    output.add(
      g.copyWith(
        svg: svg,
        x: rect.left,
        y: rect.top,
        width: rect.width,
        height: rect.height,
        rotation: 0,
      ),
    );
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

/// These axis-aligned cubic controls lie between their endpoints, so native
/// Path.getBounds is the control-point envelope, including the arrow head.
/// Preserve its float32 coordinate precision without creating a dart:ui Path:
/// project decoding must also work on the background isolate.
Rect _connectionBounds(List<Offset> points) {
  final coordinates = Float32List.fromList([
    for (final point in points) ...[point.dx, point.dy],
  ]);
  var left = coordinates[0], right = left;
  var top = coordinates[1], bottom = top;
  for (var index = 2; index < coordinates.length; index += 2) {
    left = math.min(left, coordinates[index]);
    right = math.max(right, coordinates[index]);
    top = math.min(top, coordinates[index + 1]);
    bottom = math.max(bottom, coordinates[index + 1]);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

Offset _anchor(Graphic g, Offset toward) {
  final angle = g.rotation;
  Offset rotate(Offset p, double a) => Offset(
    p.dx * math.cos(a) - p.dy * math.sin(a),
    p.dx * math.sin(a) + p.dy * math.cos(a),
  );
  final aspect = g.sourceJson['StudioNaturalAspect'];
  var width = g.width, height = g.height;
  if (aspect is num && aspect.isFinite && aspect > 0) {
    width = math.min(g.width, g.height * aspect);
    height = width / aspect;
  }
  final delta = rotate(toward - g.rect.center, -angle);
  if (delta.distance < .001) return g.rect.center;
  final scale = math.min(
    delta.dx.abs() < .001 ? double.infinity : width / 2 / delta.dx.abs(),
    delta.dy.abs() < .001 ? double.infinity : height / 2 / delta.dy.abs(),
  );
  return g.rect.center + rotate(delta * scale, angle);
}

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
