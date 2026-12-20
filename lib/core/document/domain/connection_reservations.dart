part of 'graphic_connections.dart';

({List<Offset> ports, List<Rect> strokes}) _reservations(
  List<Graphic> resolved,
  Map link,
) {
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
  return (ports: unavailablePorts, strokes: reservedStrokes);
}
