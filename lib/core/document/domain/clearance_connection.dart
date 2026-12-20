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

  final reservations = _reservations(resolved, link);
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
    unavailablePorts: reservations.ports,
    reservedStrokes: reservations.strokes,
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
  return _connectionInk(graphic, link, points, strokeWidth);
}
