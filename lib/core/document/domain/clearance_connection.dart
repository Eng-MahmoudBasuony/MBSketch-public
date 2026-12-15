part of 'graphic_connections.dart';

/// A failed opt-in route retains the exact graphic and is rejected by the
/// document commit boundary. It must not silently drop ink or use an unsafe
/// legacy curve when a user moves a new diagram endpoint into an obstruction.
/// Explicit endpoint deletion keeps the existing attached-connector policy.
Graphic _clearanceConnection(
  Graphic graphic,
  Graphic from,
  Graphic to,
  List<Graphic> graphics,
  List<Graphic> resolved,
  Map link, {
  int alternative = 0,
}) {
  Graphic rejected() => graphic.copyWith(
    sourceJson: {
      ...graphic.sourceJson,
      'FlutterConnection': {...link, 'routeValid': false},
    },
  );
  final gap = link['gap'],
      strokeWidth = link['strokeWidth'],
      box = link['bounds'];
  if (gap is! num ||
      strokeWidth is! num ||
      !gap.isFinite ||
      !strokeWidth.isFinite ||
      strokeWidth <= 0 ||
      gap < strokeWidth * clearanceMinimumGapInStrokes ||
      box is! List ||
      box.length != 4 ||
      box.any((v) => v is! num || !v.isFinite)) {
    return rejected();
  }
  Rect obstacle(Graphic g) {
    final center = g.rect.center;
    final cosine = math.cos(g.rotation).abs(),
        sine = math.sin(g.rotation).abs();
    return Rect.fromCenter(
      center: center,
      width: g.width * cosine + g.height * sine,
      height: g.width * sine + g.height * cosine,
    );
  }

  // Recompute reservations in sequence; saved ports are never treated as
  // current geometry after a move, import or Undo/Redo.
  final unavailablePorts = <Offset>[];
  for (final prior in resolved) {
    final connection = prior.sourceJson['FlutterConnection'];
    if (connection is! Map ||
        !isClearanceConnectionRouting(connection['routing']) ||
        connection['routeValid'] != true) {
      continue;
    }
    for (final key in ['resolvedFromPort', 'resolvedToPort']) {
      final value = connection[key];
      if (value is List &&
          value.length == 2 &&
          value.every((v) => v is num && v.isFinite)) {
        unavailablePorts.add(
          Offset((value[0] as num).toDouble(), (value[1] as num).toDouble()),
        );
      }
    }
  }
  int portsPerSide(String id) {
    final degree = graphics.where((g) {
      final connection = g.sourceJson['FlutterConnection'];
      return connection is Map &&
          isClearanceConnectionRouting(connection['routing']) &&
          (connection['from'] == id || connection['to'] == id);
    }).length;
    return link['portPolicy'] == perEdgeClearancePorts
        ? degree.clamp(1, maxClearancePortsPerSide)
        : (degree / 4).ceil().clamp(1, maxClearancePortsPerSide);
  }

  final reservedStrokes = <Rect>[];
  if (link['routing'] == separatedConnectionRouting) {
    for (final prior in resolved) {
      final previous = prior.sourceJson['FlutterConnection'];
      final raw = previous is Map ? previous['resolvedPath'] : null;
      final legacyPath = RegExp(r'<path d="([^"]+)"')
          .firstMatch(prior.svg ?? '')?[1]
          ?.split(' M')
          .first;
      final legacyPoints = legacyPath == null
          ? <List<double>>[]
          : [
              for (final match in RegExp(
                r'[ML]([-\d.e+]+) ([-\d.e+]+)',
              ).allMatches(legacyPath))
                [double.parse(match[1]!), double.parse(match[2]!)],
            ];
      final saved = raw is List ? raw : legacyPoints;
      if (saved.length < 2) continue;
      final points = [
        for (final p in saved)
          Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ];
      final priorWidth = (previous['strokeWidth'] as num).toDouble();
      for (var i = 1; i < points.length; i++) {
        reservedStrokes.add(
          Rect.fromPoints(points[i - 1], points[i]).inflate(priorWidth / 2),
        );
      }
      // Reserve the whole arrow head as well as its centerline.
      reservedStrokes.add(
        Rect.fromCenter(
          center: points.last,
          width: priorWidth * clearanceHeadLengthInStrokes * 2,
          height: priorWidth * clearanceHeadLengthInStrokes * 2,
        ),
      );
    }
  }
  final obstacles = [
    for (final g in graphics)
      if (g.visible &&
          !g.isGeneratedSpeechEmphasis &&
          g.sourceJson['FlutterConnection'] is! Map)
        obstacle(g),
  ];
  if (link['routing'] == separatedConnectionRouting &&
      link[clearancePreparationOrderKey] is int &&
      (link[clearancePreparationOrderKey] as int) > 0) {
    // Candidate ties must not depend on pen order after speech timing changes.
    // Older routes without this opt-in retain their established geometry.
    obstacles.sort((a, b) {
      for (final compare in [
        a.top.compareTo(b.top),
        a.left.compareTo(b.left),
        a.width.compareTo(b.width),
        a.height.compareTo(b.height),
      ]) {
        if (compare != 0) return compare;
      }
      return 0;
    });
  }
  List<Offset>? route({bool allPorts = false}) => routeWithClearance(
    from: obstacle(from),
    to: obstacle(to),
    obstacles: obstacles,
    bounds: Rect.fromLTWH(
      (box[0] as num).toDouble(),
      (box[1] as num).toDouble(),
      (box[2] as num).toDouble(),
      (box[3] as num).toDouble(),
    ).deflate(strokeWidth.toDouble() * clearanceEndpointRunInStrokes),
    clearance: gap.toDouble(),
    endpointRun: strokeWidth.toDouble() * clearanceEndpointRunInStrokes,
    unavailablePorts: unavailablePorts,
    reservedStrokes: reservedStrokes,
    alternative: alternative,
    portSpacing: strokeWidth.toDouble() * clearancePortSeparationInStrokes,
    fromPortsPerSide: allPorts
        ? maxClearancePortsPerSide
        : portsPerSide(from.id),
    toPortsPerSide: allPorts ? maxClearancePortsPerSide : portsPerSide(to.id),
    allowExtendedDetours: link['portPolicy'] == perEdgeClearancePorts,
  );
  var points = route();
  if (points == null && link['portPolicy'] == perEdgeClearancePorts) {
    // Nearby captions may block central ports even at degree one. Expand the
    // same bounded candidate set only after the usual preparation fails.
    points = route(allPorts: true);
  }
  if (points == null) return rejected();
  final tip = points.last, before = points[points.length - 2];
  final direction = (tip - before) / (tip - before).distance;
  final normal = Offset(-direction.dy, direction.dx);
  final wings = [
    tip -
        direction * strokeWidth.toDouble() * clearanceHeadLengthInStrokes +
        normal * strokeWidth.toDouble() * clearanceHeadHalfWidthInStrokes,
    tip -
        direction * strokeWidth.toDouble() * clearanceHeadLengthInStrokes -
        normal * strokeWidth.toDouble() * clearanceHeadHalfWidthInStrokes,
  ];
  final allPoints = [...points, if (link['arrow'] == true) ...wings];
  final bounds = _connectionBounds(allPoints)
      .inflate(strokeWidth.toDouble() / 2);
  final path = StringBuffer('M${points.first.dx} ${points.first.dy}');
  for (final point in points.skip(1)) {
    path.write(' L${point.dx} ${point.dy}');
  }
  if (link['arrow'] == true) {
    path.write(
      ' M${wings[0].dx} ${wings[0].dy} L${tip.dx} ${tip.dy} L${wings[1].dx} ${wings[1].dy}',
    );
  }
  final rawStroke = link['stroke'];
  final stroke =
      rawStroke is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(rawStroke)
      ? rawStroke
      : '#222222';
  return graphic.copyWith(
    svg:
        '<svg xmlns="http://www.w3.org/2000/svg" width="${bounds.width}" height="${bounds.height}" viewBox="${bounds.left} ${bounds.top} ${bounds.width} ${bounds.height}"><path d="$path" stroke="$stroke" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>',
    x: bounds.left,
    y: bounds.top,
    width: bounds.width,
    height: bounds.height,
    rotation: 0,
    sourceJson: {
      ...graphic.sourceJson,
      'FlutterConnection': {
        ...link,
        'routeValid': true,
        if (link['routing'] == separatedConnectionRouting)
          'resolvedPath': [
            for (final p in points) [p.dx, p.dy],
          ],
        'resolvedFromPort': [points.first.dx, points.first.dy],
        'resolvedToPort': [points.last.dx, points.last.dy],
      },
    },
  );
}
