import 'dart:math' as math;
import 'dart:ui';

String technicalHex(int ink) =>
    '#${(ink & 0xffffff).toRadixString(16).padLeft(6, '0')}';

/// Flat, content-owned surface colour. Existing saved SVGs are unchanged;
/// new technical compositions avoid decorative gradients behind source text.
String technicalSurfaceSvg(
  Size size, {
  required int fill,
  required int stroke,
  double radius = 12,
  double strokeWidth = 2.4,
}) =>
    '<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}">'
    '<rect x="2" y="2" width="${size.width - 4}" height="${size.height - 4}" rx="$radius" '
    'fill="${technicalHex(fill)}" stroke="${technicalHex(stroke)}" stroke-width="$strokeWidth"/></svg>';

/// Curved/routed paths and their arrow are bounded together, so moving a source or
/// detail keeps the arrow attached without any image-specific coordinates.
({Rect bounds, String svg}) technicalConnector(
  Offset from,
  Offset to,
  int ink, {
  Offset? arrival,
  List<Offset> via = const [],
}) {
  if (from == to ||
      [
        from,
        to,
        ...via,
        ?arrival,
      ].any((p) => !p.dx.isFinite || !p.dy.isFinite) ||
      arrival == Offset.zero) {
    throw ArgumentError(
      'A connector needs finite, distinct endpoints and direction.',
    );
  }
  const wingLength = 12.0, wingAngle = .48, strokeWidth = 3.0;
  final path = Path()..moveTo(from.dx, from.dy);
  final commands = <({String op, List<Offset> points})>[];
  late final Offset approach;
  if (via.isEmpty) {
    final reach = math.max(28.0, (to.dx - from.dx).abs() * .5);
    final direction = to.dx >= from.dx ? 1.0 : -1.0;
    final a = from + Offset(reach * direction, 0);
    final b = to - (arrival ?? Offset(direction, 0)) * reach;
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy);
    commands.add((op: 'C', points: [a, b, to]));
    approach = b;
  } else {
    // Rounded waypoint routes keep the entire connector in a free corridor,
    // including cases where an annotation sits across a line-number gutter.
    const cornerRadius = 24.0;
    final points = <Offset>[from];
    for (final point in [...via, to]) {
      if ((point - points.last).distance > .001) points.add(point);
    }
    for (var i = 1; i < points.length - 1; i++) {
      final corner = points[i];
      final incoming = corner - points[i - 1];
      final outgoing = points[i + 1] - corner;
      final radius = math.min(
        cornerRadius,
        math.min(incoming.distance, outgoing.distance) / 2,
      );
      final entry = corner - incoming / incoming.distance * radius;
      final exit = corner + outgoing / outgoing.distance * radius;
      path.lineTo(entry.dx, entry.dy);
      path.quadraticBezierTo(corner.dx, corner.dy, exit.dx, exit.dy);
      commands.add((op: 'L', points: [entry]));
      commands.add((op: 'Q', points: [corner, exit]));
    }
    path.lineTo(to.dx, to.dy);
    commands.add((op: 'L', points: [to]));
    approach = points[points.length - 2];
  }
  final angle = math.atan2(to.dy - approach.dy, to.dx - approach.dx);
  final wings = [
    for (final turn in [-wingAngle, wingAngle])
      to - Offset(math.cos(angle + turn), math.sin(angle + turn)) * wingLength,
  ];
  for (final wing in wings) {
    path.moveTo(wing.dx, wing.dy);
    path.lineTo(to.dx, to.dy);
  }
  final bounds = path.getBounds().inflate(strokeWidth / 2);
  Offset local(Offset point) => point - bounds.topLeft;
  String point(Offset p) => '${local(p).dx},${local(p).dy}';
  final route = commands
      .map((c) => '${c.op}${c.points.map(point).join(' ')}')
      .join(' ');
  return (
    bounds: bounds,
    svg:
        '<svg xmlns="http://www.w3.org/2000/svg" width="${bounds.width}" height="${bounds.height}">'
        '<g fill="none" stroke="${technicalHex(ink)}" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="M${point(from)} $route"/>'
        '<polyline points="${point(wings[0])} ${point(to)} ${point(wings[1])}"/></g></svg>',
  );
}
