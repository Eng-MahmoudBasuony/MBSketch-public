part of 'graphic_connections.dart';

Graphic _curvedConnection(Graphic g, Graphic from, Graphic to, Map link) {
  final transfer = link[boardArrowKey] == true;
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
    final length = transfer ? math.min(18.0, (b - a).distance * .2) : 9.0;
    final wing = transfer ? length * .54 : 4.0;
    final left = b - v * length + normal * wing,
        right = b - v * length - normal * wing;
    boundsPoints.addAll([left, right]);
    d += ' M${left.dx} ${left.dy} L${b.dx} ${b.dy} L${right.dx} ${right.dy}';
  }
  final width = transfer ? 4.0 : 2.5;
  final reveal = transfer ? ' data-mbsketch-reveal="centerline"' : '';
  final rect = _connectionBounds(boundsPoints).inflate(width / 2);
  final rawStroke = link['stroke'];
  final stroke =
      rawStroke is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(rawStroke)
      ? rawStroke
      : '#222222';
  final svg =
      '<svg xmlns="http://www.w3.org/2000/svg"$reveal width="${rect.width}" height="${rect.height}" viewBox="${rect.left} ${rect.top} ${rect.width} ${rect.height}"><path d="$d" stroke="$stroke" stroke-width="$width" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>';
  return g.copyWith(
    svg: svg,
    x: rect.left,
    y: rect.top,
    width: rect.width,
    height: rect.height,
    rotation: 0,
  );
}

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
