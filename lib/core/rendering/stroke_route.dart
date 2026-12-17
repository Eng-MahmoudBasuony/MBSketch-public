import 'dart:ui';

/// Stable one-based source contour IDs. A negative ID draws from the end.
/// These affect reveal only. SVG paint order remains untouched.
const strokeRouteAttribute = 'data-mbsketch-strokes-v1';
const maxRoutedStrokes = 256;

bool validStrokeRoute(List<int> order, int count) =>
    count > 0 &&
    count <= maxRoutedStrokes &&
    order.length == count &&
    order.every((id) => id.abs() >= 1 && id.abs() <= count) &&
    order.map((id) => id.abs()).toSet().length == count;

List<int>? readStrokeRoute(String? value, int count) {
  if (value == null || value.length > 1536) return null;
  final ids = value.split(',').map((s) => int.tryParse(s) ?? 0).toList();
  return validStrokeRoute(ids, count) ? List.unmodifiable(ids) : null;
}

class PenStroke {
  const PenStroke(this.id, this.start, this.end, this.length, this.closed);
  final int id;
  final Offset start, end;
  final double length;
  final bool closed;
  PenStroke get reversed => PenStroke(-id, end, start, length, closed);
  PenStroke scaled(double factor) =>
      PenStroke(id, start * factor, end * factor, length * factor, closed);
}

double penTravel(List<PenStroke> strokes) {
  double total = 0;
  for (var i = 1; i < strokes.length; i++) {
    total += (strokes[i - 1].end - strokes[i].start).distance;
  }
  return total;
}

/// Prefer large closed contours for illustrations. For ordinary pen paths
/// preserve the opening stroke. Never increase the distance traveled in air.
List<PenStroke> optimizeTravel(
  List<PenStroke> strokes, {
  bool outlinesFirst = false,
}) {
  if (strokes.length < 2 || strokes.length > maxRoutedStrokes) return strokes;
  // Keep explicit routes untouched until the user asks for optimization.
  // A structural pass avoids jumping to lettering while the outline is open.
  if (outlinesFirst) {
    PenStroke longer(PenStroke a, PenStroke b) => a.length >= b.length ? a : b;
    final largest = strokes.reduce(longer);
    bool structural(PenStroke s) => s.closed && s.length >= largest.length / 3;
    final frame = strokes.where(structural).toList();
    if (frame.isNotEmpty && frame.length < strokes.length) {
      final candidate = [frame.reduce(longer)];
      frame.remove(candidate.first);
      _appendNearest(candidate, frame);
      _appendNearest(candidate, strokes.where((s) => !structural(s)).toList());
      final saving = penTravel(strokes) - penTravel(candidate);
      if (saving > 1e-6) return candidate;
      if (saving.abs() <= 1e-6) return strokes;
    }
  }
  final result = [strokes.first];
  _appendNearest(result, strokes.skip(1).toList());
  return penTravel(result) + 1e-6 < penTravel(strokes) ? result : strokes;
}

void _appendNearest(List<PenStroke> result, List<PenStroke> remaining) {
  while (remaining.isNotEmpty) {
    final tip = result.last.end;
    var best = double.infinity, index = 0;
    var reverse = false;
    for (final (i, s) in remaining.indexed) {
      final forward = (tip - s.start).distanceSquared,
          back = (tip - s.end).distanceSquared;
      if (forward < best) {
        best = forward;
        index = i;
        reverse = false;
      }
      if (!s.closed && back < best) {
        best = back;
        index = i;
        reverse = true;
      }
    }
    final next = remaining.removeAt(index);
    result.add(reverse ? next.reversed : next);
  }
}

List<PenStroke> centerlineStrokes(List<PathMetric> metrics, String? route) {
  if (metrics.isEmpty || metrics.length > maxRoutedStrokes) return const [];
  final order =
      readStrokeRoute(route, metrics.length) ??
      List.generate(metrics.length, (i) => i + 1);
  final result = <PenStroke>[];
  for (final id in order) {
    final m = metrics[id.abs() - 1];
    final start = m.getTangentForOffset(0),
        end = m.getTangentForOffset(m.length);
    if (start == null || end == null) return const [];
    final stroke = PenStroke(
      id.abs(),
      start.position,
      end.position,
      m.length,
      m.isClosed,
    );
    result.add(id < 0 ? stroke.reversed : stroke);
  }
  return List.unmodifiable(result);
}
