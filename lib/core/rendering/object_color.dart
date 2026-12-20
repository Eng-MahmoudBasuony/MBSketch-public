import 'dart:math' as math;
import 'dart:ui';

import 'color_stroke.dart';
import 'color_sweep.dart';
import 'color_work.dart';
import 'color_schedule.dart';

const objectColorKey = 'FlutterObjectColorV1';

/// Prepared once during timeline compilation. Prefix masks are independent
/// of frame order, so scrubbing and export sample the same paint.
final class ObjectColor implements ColorMotion {
  ObjectColor._(this._passes, this._weight, this._share, this.schedule);
  final ColorSchedule? schedule;

  final List<({ColorStroke stroke, Path before, double start})> _passes;
  final double _weight, _share;

  static ObjectColor? prepare(
    Size size,
    double seconds,
    Iterable<List<Offset>> contours,
  ) => compile(
    size,
    seconds,
    contours.map((p) => ColorContour(p)),
    adaptive: false,
  );

  static ObjectColor? compile(
    Size size,
    double seconds,
    Iterable<ColorContour> contours, {
    required bool adaptive,
    bool smoothTransfers = false,
    Map<String, ColorWindow> windows = const {},
    Map<String, Offset> inkEnds = const {},
  }) {
    if (size.isEmpty || !size.isFinite) return null;
    final brush = size.shortestSide * .095;
    final ends = <String, double>{};
    final extra = windows.values.fold(0.0, (v, w) => v + w.seconds);
    final strokes = colorStrokes(
      size,
      seconds + extra,
      contours,
      adaptive: adaptive,
    );
    final passes = <({ColorStroke stroke, Path before, double start})>[];
    final board = Path()..addRect(Offset.zero & size);
    var covered = Path(), total = 0.0;
    Offset? last;
    void liftTo(Offset next) {
      final from = last;
      if (from == null) return;
      final lift = ColorStroke.transfer(
        from,
        next,
        brush,
        adaptive: adaptive,
        smoothTransfers: smoothTransfers,
      );
      if (lift == null) return;
      passes.add((stroke: lift, before: covered, start: total));
      total += lift.weight;
    }

    var finishStarted = false;
    for (final stroke in strokes.take(64)) {
      final end = stroke.sample(1);
      final region = Path.combine(PathOperation.intersect, board, end.mask);
      final fresh = Path.combine(PathOperation.difference, region, covered);
      if (fresh.getBounds().isEmpty) continue;
      // A new early pass starts at its own pen endpoint, even if the
      // previous object was painted several spoken cues earlier.
      if (!ends.containsKey(stroke.owner) &&
          inkEnds.containsKey(stroke.owner)) {
        last = inkEnds[stroke.owner];
      }
      // The preceding guide already carries the hand to the finish.
      if (smoothTransfers &&
          !finishStarted &&
          !windows.containsKey(stroke.owner)) {
        last = null;
        finishStarted = true;
      }
      liftTo(stroke.sample(0).tip);
      last = end.tip;
      passes.add((stroke: stroke, before: covered, start: total));
      total += stroke.weight;
      if (windows.containsKey(stroke.owner)) ends[stroke.owner!] = total;
      covered = Path.combine(PathOperation.union, covered, region);
    }
    if (passes.isEmpty) return null;
    final fromRight =
        smoothTransfers && finishStarted && last!.dx > size.width / 2;
    if (!smoothTransfers || finishStarted) {
      liftTo(Offset(fromRight ? size.width : 0, 0));
    }
    final share = (total / (total + size.longestSide * 1.7)).clamp(.45, .72);
    final schedule = ends.isEmpty
        ? null
        : ColorSchedule(
            windows,
            ends.map((key, value) => MapEntry(key, share * value / total)),
          );
    final remaining = 1 - (schedule?.ends.values.last ?? 0);
    final background = ColorSweep(
      size,
      seconds * (1 - share) / remaining,
      fromRight: fromRight,
    );
    passes.add((
      stroke: ColorStroke(0, background.at),
      before: covered,
      start: total,
    ));
    return ObjectColor._(passes, total, share, schedule);
  }

  @override
  ColorMark at(double progress) {
    final p = progress.clamp(0.0, 1.0);
    final cursor = p / _share * _weight;
    final pass = _passes.lastWhere((s) => s.start <= cursor);
    final t = pass.stroke.weight == 0
        ? (p - _share) / (1 - _share)
        : (cursor - pass.start) / pass.stroke.weight;
    final sample = pass.stroke.sample(
      (t - .38 * math.sin(t * 2 * math.pi) / (2 * math.pi)).clamp(0.0, 1.0),
    );
    if (sample.mask.getBounds().isEmpty) {
      return (mask: pass.before, pressure: null, tip: sample.tip);
    }
    final mask = Path.combine(PathOperation.union, pass.before, sample.mask);
    return (mask: mask, pressure: sample.pressure, tip: sample.tip);
  }
}
