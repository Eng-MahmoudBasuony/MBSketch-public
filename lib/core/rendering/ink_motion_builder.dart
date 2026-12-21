part of 'contour_ink.dart';

/// One distance clock for both visible marks and pen-up travel.
class InkMotionBuilder {
  final _runs = <_Run>[];
  double _clock = 0;
  Offset? _last;

  void add(
    PathMetric line,
    double width, {
    List<Offset>? samples,
    Path? glyph,
    int? color,
    bool reverse = false,
    bool tap = false,
    double? seconds,
    double? transferSeconds,
  }) {
    if (line.length <= 0) return;
    // Keep the exact source endpoints for sampled contours. Rounding
    // through PathMetric can subtly shift the timing of neighboring strokes.
    final start = samples?.first ?? line.getTangentForOffset(0)!.position;
    final gap = _last == null ? 0.0 : (_last! - start).distance;
    _clock += transferSeconds ?? math.sqrt(gap * width) * 1.65;
    final duration = seconds ?? line.length;
    _runs.add((
      line: line,
      width: width,
      stops: samples == null ? const [0.0, 1.0] : _turns(samples, width),
      start: _clock,
      end: _clock + duration,
      reverse: reverse,
      tap: tap,
      duration: duration,
      glyph: glyph,
      color: color,
    ));
    _clock += duration;
    _last = samples?.last ?? line.getTangentForOffset(line.length)!.position;
  }

  InkMotion? build() =>
      _runs.isEmpty ? null : InkMotion._(List.unmodifiable(_runs), _clock);
}

// Detect meaningful turns across a nib-width neighborhood. Samples are
// uniformly spaced along the original contour. Keep distances in the same
// polyline metric used for both trimming ink and locating the nib.
List<double> _turns(List<Offset> points, double width) {
  final lengths = [0.0];
  for (int i = 1; i < points.length; i++) {
    lengths.add(lengths.last + (points[i] - points[i - 1]).distance);
  }
  if (lengths.last == 0) return const [0.0, 1.0];
  final stops = [0.0];
  final step = math.max(
    1,
    (width * (points.length - 1) / lengths.last).round(),
  );
  double cosine(int i) {
    if (i < step || i + step >= points.length) return 1;
    final a = points[i] - points[i - step], b = points[i + step] - points[i];
    final product = a.distance * b.distance;
    return product == 0 ? 1 : (a.dx * b.dx + a.dy * b.dy) / product;
  }

  for (int i = step; i < points.length - step; i++) {
    if (lengths[i] - stops.last * lengths.last < width * 2 ||
        lengths.last - lengths[i] < width * 2) {
      continue;
    }
    // The first sample that crosses the threshold is usually before the apex.
    final turn = cosine(i);
    if (turn < .75 && turn <= cosine(i - 1) && turn < cosine(i + 1)) {
      stops.add(lengths[i] / lengths.last);
    }
  }
  return stops..add(1);
}
