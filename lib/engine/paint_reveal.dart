import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'paint_writing.dart';

/// Bounded, source-resolution reveal masks. Every painted pixel belongs to one
/// step, so original fills/texture are revealed rather than replaced by outlines.
/// The pen follows the same contour samples that seed the reveal regions.
class PaintReveal {
  PaintReveal(this.masks, this.points, this.surface, this.hasInk);
  final Path surface;
  final bool hasInk;
  final List<Path> masks;
  final List<Offset> points;
  static const steps = 160;

  static Map<String, Object> samples(
    List<Path> paths,
    Size size, {
    List<PaintWritingLine> writing = const [],
  }) {
    final metrics = paths.expand((p) => p.computeMetrics()).toList();
    // Trace output order is implementation dependent. Keep neighbouring
    // contours together with a stable spatial order without changing geometry.
    final bounds = [
      for (final m in metrics) m.extractPath(0, m.length).getBounds(),
    ];
    final bands = <Rect>[];
    final byTop = [...bounds]..sort((a, b) => a.top.compareTo(b.top));
    for (final bounds in byTop) {
      if (bands.isEmpty || bounds.top > bands.last.bottom + 4) {
        bands.add(bounds);
      } else {
        bands[bands.length - 1] = bands.last.expandToInclude(bounds);
      }
    }
    int row(Rect b) =>
        bands.indexWhere((r) => b.top <= r.bottom && b.bottom >= r.top);
    final spatial =
        [for (var i = 0; i < metrics.length; i++) (metrics[i], bounds[i])]
          ..sort((a, b) {
            final band = row(a.$2).compareTo(row(b.$2));
            return band == 0 ? a.$2.left.compareTo(b.$2.left) : band;
          });
    final writingOrder = orderPaintWriting(
      [for (final item in spatial) item.$2],
      size,
      writing,
    );
    final ordered = [
      for (final index in writingOrder.order)
        (
          spatial[index].$1,
          spatial[index].$2,
          writingOrder.rtl.contains(index),
        ),
    ];
    final total = ordered.fold(0.0, (v, m) => v + m.$1.length);
    final seeds = <double>[];
    final points = List<Offset>.filled(steps, size.center(Offset.zero));
    var cursor = 0.0;
    for (final item in ordered) {
      final m = item.$1;
      final count = math.max(1, (m.length / 2).ceil());
      final rtl = item.$3;
      var origin = 0.0, edge = rtl ? double.negativeInfinity : double.infinity;
      if (m.isClosed) {
        for (var i = 0; i < count; i++) {
          final distance = m.length * i / count;
          final point = m.getTangentForOffset(distance)?.position;
          if (point != null && (rtl ? point.dx > edge : point.dx < edge)) {
            edge = point.dx;
            origin = distance;
          }
        }
      }
      double distance(double offset) =>
          m.isClosed && m.length > 0 ? (origin + offset) % m.length : offset;
      for (var i = 0; i <= count; i++) {
        final offset = m.length * i / count;
        final point = m.getTangentForOffset(distance(offset))?.position;
        if (point == null) continue;
        final step = total == 0
            ? 0
            : ((cursor + offset) / total * steps).floor().clamp(0, steps - 1);
        seeds.addAll([point.dx, point.dy, step.toDouble()]);
      }
      for (var step = 0; step < steps; step++) {
        final position = total * step / (steps - 1) - cursor;
        if (position >= 0 && position <= m.length) {
          points[step] =
              m.getTangentForOffset(distance(position))?.position ??
              points[step];
        }
      }
      cursor += m.length;
    }
    return {'seeds': seeds, 'points': points};
  }

  static PaintReveal fromData(Map<String, Object> data) {
    final width = data['width'] as int, height = data['height'] as int;
    final labels = data['labels'] as Int16List;
    final masks = List.generate(steps, (_) => Path());
    final surface = Path();
    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        final label = labels[y * width + x], start = x++;
        while (x < width && labels[y * width + x] == label) {
          x++;
        }
        if (label == -1) continue;
        final path = label == -2 ? surface : masks[label];
        path.addRect(
          Rect.fromLTRB(start.toDouble(), y.toDouble(), x.toDouble(), y + 1.0),
        );
      }
    }
    return PaintReveal(
      masks,
      data['points'] as List<Offset>,
      surface,
      labels.any((v) => v >= 0),
    );
  }

  Offset point(double progress) =>
      points[(progress * (steps - 1)).round().clamp(0, steps - 1)];

  void paintMask(Canvas canvas, double progress, {double fillProgress = 0}) {
    final paint = Paint()..isAntiAlias = false;
    if (fillProgress > 0) {
      canvas.drawPath(
        surface,
        Paint()
          ..isAntiAlias = false
          ..color = Color.fromRGBO(0, 0, 0, fillProgress),
      );
    }
    final count = (progress * steps).ceil().clamp(0, steps);
    for (var i = 0; i < count; i++) {
      canvas.drawPath(masks[i], paint);
    }
  }
}

/// Run the pixel partition off the UI isolate. A multi-source distance flood
/// attaches ink pixels to nearby contour samples, including
/// disconnected dots. No pixels outside the approved source are introduced.
Map<String, Object> buildPaintReveal(Map<String, Object> input) {
  final width = input['width'] as int, height = input['height'] as int;
  final pixels = input['pixels'] as Uint8List;
  final seeds = input['seeds'] as List<double>;
  final labels = Int16List(width * height)..fillRange(0, width * height, -1);
  final queue = Int32List(labels.length);
  var head = 0, tail = 0;
  for (var i = 0; i < seeds.length; i += 3) {
    final x = seeds[i].round().clamp(0, width - 1),
        y = seeds[i + 1].round().clamp(0, height - 1);
    final n = y * width + x;
    if (labels[n] >= 0) continue;
    labels[n] = seeds[i + 2].round();
    queue[tail++] = n;
  }
  while (head < tail) {
    final n = queue[head++], x = n % width, y = n ~/ width;
    for (final next in [
      if (x > 0) n - 1,
      if (x + 1 < width) n + 1,
      if (y > 0) n - width,
      if (y + 1 < height) n + width,
    ]) {
      if (labels[next] >= 0) continue;
      labels[next] = labels[n];
      queue[tail++] = next;
    }
  }
  for (var n = 0; n < labels.length; n++) {
    final i = n * 4;
    if (pixels[i + 3] == 0) {
      labels[n] = -1;
    } else if (input['allPaintIsInk'] != true &&
        .2126 * pixels[i] +
                .7152 * pixels[i + 1] +
                .0722 * pixels[i + 2] +
                255 -
                pixels[i + 3] >=
            145) {
      labels[n] = -2; // intact highlight/surface, ink follows its own path
    } else if (labels[n] < 0) {
      labels[n] = ((n % width) / width * PaintReveal.steps).floor();
    }
  }
  return {...input, 'labels': labels};
}
