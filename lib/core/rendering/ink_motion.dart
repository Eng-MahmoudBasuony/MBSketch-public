part of 'contour_ink.dart';

typedef _Run = ({
  Path? glyph,
  int? color,
  List<double> stops,
  PathMetric line,
  double width,
  bool reverse,
  bool tap,
  double duration,
  double start,
  double end,
});

class InkMotion {
  InkMotion._(this._runs, this._length, [this._lift = false]);
  final bool _lift;
  late final InkMotion lifted = _lift
      ? this
      : InkMotion._(_runs, _length, true);
  final List<_Run> _runs;
  final double _length;

  late final bool hasTaps = _runs.any((run) => run.tap);

  /// Includes the approach and departure, even if a tap falls between frames.
  bool nearTap(double progress) {
    final t = progress.clamp(0.0, 1.0) * _length;
    final i = _firstEndingAt(t);
    return _runs[i].tap || (i > 0 && t < _runs[i].start && _runs[i - 1].tap);
  }

  double? strokeStart(int number) => number > 0 && number <= _runs.length
      ? _runs[number - 1].start / _length
      : null;

  Offset at(double progress, [Canvas? canvas, Color? color]) =>
      _at(progress, canvas, color, null, false, defaultPenInk);

  Offset paintAt(
    Canvas canvas,
    double progress,
    Color color, {
    double? pressureRotation,
    bool retainPressure = false,
    PenInk penInk = defaultPenInk,
  }) => _at(progress, canvas, color, pressureRotation, retainPressure, penInk);

  Offset _at(
    double progress,
    Canvas? canvas,
    Color? color,
    double? pressureRotation,
    bool retainPressure,
    PenInk penInk, [
    RetainedInkCache? cache,
  ]) {
    final time = progress.clamp(0.0, 1.0) * _length;
    if (canvas == null) return _sampleTip(time);
    final fill = Paint()..color = color ?? const Color(0xff000000);
    final paint = Paint()
      ..color = fill.color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (var index = 0; index < _runs.length; index++) {
      final run = _runs[index];
      final glyph = run.glyph;
      final ink = run.color == null
          ? color ?? const Color(0xff000000)
          : Color(run.color!);
      fill.color = ink;
      paint.color = ink;
      if (glyph != null && !retainPressure) {
        // Settle a completed letter once, including its counters. Never
        // composite its guide again or reveal an adjacent glyph.
        var last = index;
        while (last + 1 < _runs.length &&
            identical(_runs[last + 1].glyph, glyph)) {
          last++;
        }
        if (time >= _runs[last].end) {
          canvas.drawPath(glyph, fill);
          // The following stroke can belong to a different letter.
          if (_lift && time == _runs[last].end) return _runs[last].point(1);
          index = last;
          continue;
        }
      }
      final line = run.line;
      if (time < run.start) return _between(index, time, retainPressure);
      final p = run.fractionAt(time);
      if (p > 0) {
        if (glyph != null) {
          canvas.save();
          canvas.clipPath(glyph);
        }
        if ((retainPressure || (pressureRotation != null && p < 1)) &&
            run.width > 0) {
          void paintPressure(Canvas target) => _paintPressureInk(
            target,
            run,
            p,
            fill.color,
            pressureRotation ?? 0,
            retain: retainPressure,
            penInk: retainPressure ? penInk : defaultPenInk,
          );
          if (cache != null && p == 1) {
            cache._paintStroke(canvas, index, paintPressure);
          } else {
            paintPressure(canvas);
          }
        } else {
          canvas.drawPath(
            revealCenterline(line, p, reverse: run.reverse),
            paint..strokeWidth = run.width,
          );
        }
        if (glyph != null) canvas.restore();
      }
      if (time <= run.end) return run.point(p);
    }
    final last = _runs.last;
    return _lift || retainPressure || last.glyph == null
        ? last.point(1)
        : last.line.getTangentForOffset(last.line.length)!.position;
  }
}
