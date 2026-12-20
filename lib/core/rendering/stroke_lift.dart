part of 'contour_ink.dart';

const strokeLiftKey = 'MBSketchStrokeLiftV1';

extension _StrokeTip on _Run {
  Offset point(double fraction) => line
      .getTangentForOffset(line.length * (reverse ? 1 - fraction : fraction))!
      .position;
}

extension StrokeLift on InkMotion {
  bool inFlight(double progress) {
    final time = progress.clamp(0.0, 1.0) * _length;
    return time < _runs[_firstEndingAt(time)].start;
  }

  // Seek directly to the current stroke. Only a gap needs two endpoints.
  Offset _sampleTip(double time) {
    final index = _firstEndingAt(time);
    final run = _runs[index];
    if (time < run.start) return _between(index, time, false);
    if (!_lift &&
        run.glyph != null &&
        time == run.end &&
        (index + 1 == _runs.length ||
            !identical(run.glyph, _runs[index + 1].glyph))) {
      return run.line.getTangentForOffset(run.line.length)!.position;
    }
    return run.point(run.fractionAt(time));
  }

  Offset _between(int index, double time, bool retainPressure) {
    final previous = _runs[index - 1], next = _runs[index];
    final t = (time - previous.end) / (next.start - previous.end);
    final to = next.point(0);
    if (_lift) {
      final from = previous.point(1);
      final u = transferProgress(t);
      // Scale the arch by nib width. Tiny gaps stay close to the surface.
      final height = math.min((to - from).distance * .12, next.width * 3);
      final arch = liftArch(u);
      return Offset.lerp(from, to, u)! - Offset(0, height * arch);
    }
    final settled =
        !retainPressure &&
        previous.glyph != null &&
        !identical(previous.glyph, next.glyph);
    final from = settled
        ? previous.line.getTangentForOffset(previous.line.length)!.position
        : previous.point(previous.fractionAt(time));
    final u = t * t * (3 - 2 * t);
    final lift = math.min((to - from).distance * .09, next.width * 3);
    return Offset.lerp(from, to, u)! - Offset(0, 4 * u * (1 - u) * lift);
  }
}
