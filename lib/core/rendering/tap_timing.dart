part of 'contour_ink.dart';

extension TapTiming on InkMotion {
  /// Give sub-frame dots a visible contact sample, independent of frame phase.
  /// Share the remaining budget proportionally between strokes and lifts.
  /// Leave crowded lines alone if that would rush the rest of the word.
  InkMotion holdTaps(double frames) {
    if (!hasTaps || frames <= 0 || !frames.isFinite) return this;
    final minimum = 1.15 * _length / frames;
    final taps = _runs.where((r) => r.tap);
    final count = taps.length;
    if (count == 0) return this;
    final original = taps.fold(0.0, (sum, r) => sum + r.duration);
    final budget = taps.fold(
      0.0,
      (sum, r) => sum + math.max(minimum, r.duration),
    );
    final remaining = _length - original;
    if (remaining <= 0 || original == budget) return this;
    final ratio = (_length - budget) / remaining;
    if (ratio < .75) return this;
    final runs = <_Run>[];
    var offset = 0.0;
    for (final r in _runs) {
      final start = r.start * ratio + offset;
      final scaled = r.duration * ratio;
      final duration = r.tap ? math.max(minimum, r.duration) : scaled;
      offset += duration - scaled;
      runs.add((
        start: start,
        end: start + duration,
        duration: duration,
        tap: r.tap,
        glyph: r.glyph,
        line: r.line,
        stops: r.stops,
        width: r.width,
        reverse: r.reverse,
        color: r.color,
      ));
    }
    return InkMotion._(List.unmodifiable(runs), runs.last.end, _lift);
  }

  bool touchingTap(double progress) {
    final time = progress.clamp(0.0, 1.0) * _length;
    final r = _runs[_firstEndingAt(time)];
    return r.tap && time > r.start && time <= r.end;
  }
}
