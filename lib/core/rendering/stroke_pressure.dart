part of 'contour_ink.dart';

/// Shared by the pressure sampler and the visible reveal. Stops are already
/// expressed in drawing order, including reversed SVG contours.
extension _StrokeClock on _Run {
  double fractionAt(double time) {
    final t = ((time - start) / duration).clamp(0.0, 1.0);
    if (t >= 1) return 1;
    final i = stops.indexWhere((stop) => stop > t);
    final from = stops[i - 1], span = stops[i] - from;
    final u = (t - from) / span;
    return from + span * u * (.38 + .62 * u * (3 - 2 * u));
  }
}

/// Estimate contact from the source path, independent of zoom, resolution
/// and playback frame rate. Pen-up travel never contributes pressure.
extension StrokePressure on InkMotion {
  double pressureAt(double progress, {double rotation = 0}) {
    final time = progress.clamp(0.0, 1.0) * _length;
    final run = _runs[_firstEndingAt(time)];
    if (time <= run.start || time >= run.end) return 0;
    return _contact(run, run.fractionAt(time), rotation);
  }

  /// Integrate each contact separately. Even a dot entirely between two
  /// wrist samples contributes its share. Lifted time contributes zero.
  double averagePressure(double from, double to, {double rotation = 0}) {
    final begin = from.clamp(0.0, 1.0) * _length;
    final end = to.clamp(0.0, 1.0) * _length;
    if (end <= begin) return pressureAt(to, rotation: rotation);
    var load = 0.0;
    for (var i = _firstEndingAt(begin); i < _runs.length; i++) {
      final run = _runs[i];
      if (run.start >= end) break;
      final start = math.max(begin, run.start);
      final span = math.min(end, run.end) - start;
      if (span <= 0) continue;
      // Short intervals need one sample. Longer ones include the attack,
      // steady portion and release in the same eased clock as the ink.
      final count = (span / run.duration * 6).ceil().clamp(1, 6);
      for (var j = 0; j < count; j++) {
        final time = start + span * (j + .5) / count;
        load += _contact(run, run.fractionAt(time), rotation) * span / count;
      }
    }
    return (load / (end - begin)).clamp(0.0, 1.0);
  }

  int _firstEndingAt(double time) {
    var low = 0, high = _runs.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (_runs[mid].end < time) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  double _contact(_Run run, double p, double rotation) {
    final length = run.line.length;
    final width = run.width.abs().clamp(length * .01, length);
    // Dots and short accents have no steady drag phase.
    final tap = 1 - _ease((length / width - 1) / 2);
    final window = (width * 1.5).clamp(length * .035, length * .2);
    final position = length * (run.reverse ? 1 - p : p);
    Offset tangent(double distance) {
      final offset = distance.clamp(0.0, length);
      final v = run.line.getTangentForOffset(offset)?.vector ?? Offset.zero;
      return run.reverse ? -v : v;
    }

    final a = tangent(position - window), b = tangent(position + window);
    final bend = ((1 - a.dx * b.dx - a.dy * b.dy) / 2).clamp(0.0, 1.0);
    final direction = rotateVector((a + b) / 2, rotation);
    // Pulling down against the nib loads it more than an upward return.
    final pull = .19 * direction.dy - .06 * direction.dx;
    final drag = (.62 + pull) * (1 - .55 * bend);
    final attack = _ease(p / .16), release = _ease((1 - p) / .23);
    final dab = .83 * math.sin(math.pi * p);
    return (1 - tap) * drag * attack * release + tap * dab;
  }

  double _ease(double value) {
    final t = value.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
}
