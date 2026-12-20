import 'dart:math' as math;
import 'dart:ui';

import 'color_work.dart';
import 'voice_clock.dart';

part 'crowded_color.dart';

typedef ColorGuide = ({double start, VoiceClock clock, double ink});
const crowdedColorKey = 'FlutterCrowdedColorV1';
const narratedColorKey = 'FlutterNarratedColorV1';

/// A guide can lend only the unanchored tail after its last spoken cue.
final class ColorWindow {
  const ColorWindow(this.start, this.clock, this.seconds, {this.deferred});
  final String? deferred;
  final double start, seconds;
  final VoiceClock clock;
  double get _anchor => clock.knots.lastOrNull?.progress ?? 0;
  double get _tail => 1 - (clock.knots.lastOrNull?.time ?? 0);
  double get _cut => 1 - (1 - _anchor) * seconds / (clock.active * _tail);

  double ink(double p) {
    if (p <= _anchor) return p;
    return _anchor +
        (1 - _anchor) * ((p - _anchor) / (_cut - _anchor)).clamp(0.0, 1.0);
  }

  double color(double time) =>
      ((clock.progress(time - start) - _cut) / (1 - _cut)).clamp(0.0, 1.0);
}

/// Keep start times and silences fixed. Limit acceleration of the final
/// stroke and leave short or already rushed ink passages alone.
Map<String, ColorWindow> allocateColor(
  Size size,
  double finishSeconds,
  List<ColorContour> contours,
  Map<String, ColorGuide> guides,
  double fps, {
  bool crowded = false,
}) {
  final wanted = suggestedColorSeconds(size, contours);
  if (wanted <= finishSeconds) return const {};
  final brush = size.shortestSide * .095;
  final weights = <String, double>{};
  for (final c in contours) {
    if (c.owner == null || c.length < brush * .2) continue;
    weights.update(
      c.owner!,
      (w) => w + c.work(brush),
      ifAbsent: () => c.work(brush),
    );
  }
  final total = weights.values.fold(0.0, (sum, w) => sum + w);
  final targets = <String, double>{};
  final windows = <String, ColorWindow>{};
  var budget = wanted - finishSeconds;
  for (final entry in guides.entries) {
    final g = entry.value, clock = g.clock;
    final weight = weights[entry.key];
    if (weight == null) continue;
    final tail = clock.active * (1 - (clock.knots.lastOrNull?.time ?? 0));
    final reserve = math.max(
      4 / fps,
      math.max(
        .58 * tail,
        .36 * g.ink * (1 - (clock.knots.lastOrNull?.progress ?? 0)),
      ),
    );
    final target = .10 + (wanted - .55) * weight / total;
    targets[entry.key] = target;
    final seconds = math.min(budget, math.min(target, tail - reserve));
    if (seconds < math.max(.12, 3 / fps)) continue;
    windows[entry.key] = ColorWindow(g.start, clock, seconds);
    budget -= seconds;
  }
  return crowded
      ? _redistribute(windows, guides, targets, budget, fps)
      : windows;
}

/// Map the guide clocks to the corresponding disjoint prefix of the brush
/// route. Unscheduled strokes and the background stay in the finish layer.
final class ColorSchedule {
  ColorSchedule(this.windows, this.ends);
  final Map<String, ColorWindow> windows;
  final Map<String, double> ends;

  double progress(double time, double finishProgress) {
    var previous = 0.0;
    for (final e in ends.entries) {
      final fraction = windows[e.key]!.color(time);
      if (fraction < 1) return previous + (e.value - previous) * fraction;
      previous = e.value;
    }
    return previous + (1 - previous) * finishProgress;
  }

  bool moving(double time) {
    for (final id in ends.keys) {
      final p = windows[id]!.color(time);
      if (p < 1) return p > 0;
    }
    return false;
  }

  double ink(String id, double progress) =>
      ends.containsKey(id) ? windows[id]!.ink(progress) : progress;

  double lag(double p) {
    var from = 0.0;
    for (final end in ends.values) {
      if (p <= end) return .11 * (p - from) * (end - p) / (end - from);
      from = end;
    }
    return .11 * (p - from) * (1 - p) / (1 - from);
  }
}
