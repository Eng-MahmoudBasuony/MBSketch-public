// ArcToBezier geometry adapted from .NET Foundation WPF (MIT).
// License: docs/licenses/WPF-MIT.txt.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Control triples in SVG coordinates. WPF's arc conversion uses float32.
List<List<Offset>> wpfArcCubics(
  Offset start,
  Offset end,
  double rx,
  double ry,
  double rotation,
  bool large,
  bool sweep,
) {
  final storage = Float32List(1);
  double f(double x) {
    storage[0] = x;
    return storage[0];
  }

  double add(double a, double b) => f(a + b);
  double mul(double a, double b) => f(a * b);
  Offset point(double x, double y) => Offset(f(x), f(y));
  Offset sum(Offset a, Offset b) => point(a.dx + b.dx, a.dy + b.dy);
  Offset diff(Offset a, Offset b) => point(a.dx - b.dx, a.dy - b.dy);
  start = point(start.dx, start.dy);
  end = point(end.dx, end.dy);
  rx = f(rx.abs());
  ry = f(ry.abs());
  rotation = f(rotation);
  var x = mul(.5, f(end.dx - start.dx)), y = mul(.5, f(end.dy - start.dy));
  var chord = add(mul(x, x), mul(y, y));
  if (chord < 1e-12) return [];
  if (mul(rx, rx) <= mul(chord, 1e-12) || mul(ry, ry) <= mul(chord, 1e-12)) {
    return [];
  }
  var c = 1.0, s = 0.0;
  if (rotation.abs() >= 1e-6) {
    final angle = mul(-rotation, f(math.pi / 180));
    c = f(math.cos(angle));
    s = f(math.sin(angle));
    final temp = f(mul(x, c) - mul(y, s));
    y = add(mul(x, s), mul(y, c));
    x = temp;
  }
  x = f(x / rx);
  y = f(y / ry);
  chord = add(mul(x, x), mul(y, y));
  var cx = 0.0, cy = 0.0;
  if (chord > 1) {
    final scale = f(math.sqrt(chord));
    rx = mul(rx, scale);
    ry = mul(ry, scale);
    x = f(x / scale);
    y = f(y / scale);
  } else {
    final scale = f(math.sqrt(f(f(1 - chord) / chord)));
    cx = mul(large != sweep ? -scale : scale, y);
    cy = mul(large != sweep ? scale : -scale, x);
  }
  var p = point(-x - cx, -y - cy);
  final q = point(x - cx, y - cy);
  final a = mul(c, rx), b = mul(-s, rx), d = mul(s, ry), e = mul(c, ry);
  final tx = add(mul(.5, add(end.dx, start.dx)), add(mul(a, cx), mul(d, cy)));
  final ty = add(mul(.5, add(end.dy, start.dy)), add(mul(b, cx), mul(e, cy)));
  Offset world(Offset p) => point(
    add(add(mul(a, p.dx), mul(d, p.dy)), tx),
    add(add(mul(b, p.dx), mul(e, p.dy)), ty),
  );
  var cosine = add(mul(p.dx, q.dx), mul(p.dy, q.dy));
  var sine = f(mul(p.dx, q.dy) - mul(p.dy, q.dx));
  final pieces = cosine >= 0 ? (large ? 4 : 1) : (large ? 3 : 2);
  if (pieces > 1) {
    var angle = f(math.atan2(sine, cosine));
    if (sweep && angle < 0) angle = add(angle, f(2 * math.pi));
    if (!sweep && angle > 0) angle = f(angle - f(2 * math.pi));
    angle = f(angle / pieces);
    cosine = f(math.cos(angle));
    sine = f(math.sin(angle));
  }
  final half = (1 + cosine) / 2;
  var distance = half >= 1
      ? 0.0
      : f(4 / 3 * (1 - math.sqrt(half)) / math.sqrt(1 - half));
  if (!sweep) distance = -distance;
  Offset tangent(Offset p) => point(mul(-distance, p.dy), mul(distance, p.dx));
  final result = <List<Offset>>[];
  for (var i = 0; i < pieces; i++) {
    final next = i == pieces - 1
        ? q
        : point(
            f(mul(p.dx, cosine) - mul(p.dy, sine)),
            add(mul(p.dx, sine), mul(p.dy, cosine)),
          );
    result.add([
      world(sum(p, tangent(p))),
      world(diff(next, tangent(next))),
      i == pieces - 1 ? end : world(next),
    ]);
    p = next;
  }
  return result;
}
