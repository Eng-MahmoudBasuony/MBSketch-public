import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'stroke_reveal.dart';

/// Visible portions of routed SVG outlines. Coordinates enter in preview
/// pixels and leave in artwork units. The source picture still owns all color.
class ContourInk {
  ContourInk(this._pixels, this._width, this._scale);
  final Uint8List _pixels;
  final int _width;
  final double _scale;
  final _covered = <int>{};
  final _motion = InkMotionBuilder();
  bool _unsupported = false;

  void trace(int color, double width, Iterable<Offset> samples) {
    final radius = width * _scale / 2;
    // Subpixel artwork cannot be separated reliably in this preview.
    if (radius < 1 || radius > 24) {
      _unsupported = true;
      return;
    }
    final run = <Offset>[];
    final visited = <int>[];
    final pending = <int>[];
    void finish() {
      if (run.length >= 2) {
        final path = Path()..addPolygon(run, false);
        final line = path.computeMetrics().firstOrNull;
        // Ignore isolated hits where a hidden edge crosses visible ink.
        if (line != null && line.length >= width * 1.5) {
          visited.addAll(pending);
          _motion.add(line, width, samples: run);
        }
      }
      run.clear();
      pending.clear();
    }

    for (final p in samples) {
      final x = p.dx.floor(), y = p.dy.floor();
      final index = y * _width + x;
      final i = index * 4;
      if (x < 0 ||
          x >= _width ||
          y < 0 ||
          i + 3 >= _pixels.length ||
          _covered.contains(index) ||
          _pixels[i + 3] < 220 ||
          (_pixels[i] - (color >> 16)).abs() > 32 ||
          (_pixels[i + 1] - ((color >> 8) & 255)).abs() > 32 ||
          (_pixels[i + 2] - (color & 255)).abs() > 32) {
        finish();
        continue;
      }
      run.add(p / _scale);
      pending.add(index);
    }
    finish();
    // Mark after finishing the contour so neighboring samples don't erase it.
    final r = (radius * .5).floor().clamp(1, 4);
    for (final index in visited) {
      for (int dy = -r; dy <= r; dy++) {
        for (int dx = -r; dx <= r; dx++) {
          _covered.add(index + dy * _width + dx);
        }
      }
    }
  }

  /// Drop the preview and scratch storage before caching the plan.
  InkMotion? build() => _unsupported ? null : _motion.build();
}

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
  }) {
    if (line.length <= 0) return;
    // Keep the exact source endpoints for sampled contours. Rounding
    // through PathMetric can subtly shift the timing of neighboring strokes.
    final start = samples?.first ?? line.getTangentForOffset(0)!.position;
    final gap = _last == null ? 0.0 : (_last! - start).distance;
    _clock += math.sqrt(gap * width) * 1.65;
    _runs.add((
      line: line,
      width: width,
      stops: samples == null ? const [0.0, 1.0] : _turns(samples, width),
      start: _clock,
      end: _clock + line.length,
      glyph: glyph,
      color: color,
    ));
    _clock += line.length;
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

typedef _Run = ({
  Path? glyph,
  int? color,
  List<double> stops,
  PathMetric line,
  double width,
  double start,
  double end,
});

class InkMotion {
  InkMotion._(this._runs, this._length);
  final List<_Run> _runs;
  final double _length;

  Offset at(double progress, [Canvas? canvas, Color? color]) {
    final time = progress.clamp(0.0, 1.0) * _length;
    final fill = Paint()..color = color ?? const Color(0xff000000);
    final paint = Paint()
      ..color = fill.color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset? tip;
    double previousEnd = 0;
    for (var index = 0; index < _runs.length; index++) {
      final run = _runs[index];
      final glyph = run.glyph;
      if (canvas != null) {
        final ink = run.color == null
            ? color ?? const Color(0xff000000)
            : Color(run.color!);
        fill.color = ink;
        paint.color = ink;
      }
      if (glyph != null) {
        // Settle a completed letter once, including its counters. Never
        // composite its guide again or reveal an adjacent glyph.
        var last = index;
        while (last + 1 < _runs.length &&
            identical(_runs[last + 1].glyph, glyph)) {
          last++;
        }
        if (time >= _runs[last].end) {
          canvas?.drawPath(glyph, fill);
          final stroke = _runs[last];
          tip = stroke.line.getTangentForOffset(stroke.line.length)!.position;
          previousEnd = stroke.end;
          index = last;
          continue;
        }
      }
      final line = run.line;
      if (time < run.start) {
        final next = line.getTangentForOffset(0)!.position;
        final t = (time - previousEnd) / (run.start - previousEnd);
        final u = t * t * (3 - 2 * t);
        final lift = math.min((next - tip!).distance * .09, run.width * 3);
        return Offset.lerp(tip, next, u)! - Offset(0, 4 * u * (1 - u) * lift);
      }
      final t = ((time - run.start) / line.length).clamp(0.0, 1.0);
      var p = 1.0;
      if (t < 1) {
        // Brake at corners and accelerate on straight sections.
        final i = run.stops.indexWhere((stop) => stop > t);
        final from = run.stops[i - 1], span = run.stops[i] - from;
        final u = (t - from) / span;
        p = from + span * u * (.38 + .62 * u * (3 - 2 * u));
      }
      if (p > 0 && canvas != null) {
        if (glyph != null) {
          canvas.save();
          canvas.clipPath(glyph);
        }
        canvas.drawPath(
          revealCenterline(line, p),
          paint..strokeWidth = run.width,
        );
        if (glyph != null) canvas.restore();
      }
      tip = line.getTangentForOffset(line.length * p)!.position;
      if (time <= run.end) return tip;
      previousEnd = run.end;
    }
    return tip!;
  }
}
