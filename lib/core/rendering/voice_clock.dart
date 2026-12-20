/// Local speech intervals measured in seconds from a layer's start.
/// Never decode audio while rendering or trust malformed project metadata.
const voiceClockKey = 'FlutterVoiceClockV1';

typedef VoiceSpan = ({double start, double end});

final class VoiceClock {
  VoiceClock._(this.spans, this.active, this.knots);
  final List<({double time, double progress})> knots;
  final List<VoiceSpan> spans;
  final double active;

  static VoiceClock? read(Object? raw, double duration) {
    if (raw is! Map || raw['spans'] is! List) return null;
    final values = raw['spans'] as List;
    if (values.isEmpty || values.length > 512) return null;
    final spans = <VoiceSpan>[];
    var total = 0.0, previous = 0.0;
    for (final pair in values) {
      if (pair is! List || pair.length != 2) return null;
      final a = pair.first, b = pair.last;
      if (a is! num ||
          b is! num ||
          !a.isFinite ||
          !b.isFinite ||
          a < previous ||
          b <= a ||
          b > duration + 1e-6) {
        return null;
      }
      spans.add((start: a.toDouble(), end: b.toDouble()));
      total += b - a;
      previous = b.toDouble();
    }
    if (spans.first.start != 0 || (previous - duration).abs() > 1e-6) {
      return null;
    }
    final knots = <({double time, double progress})>[];
    final points = raw['strokes'];
    if (points != null) {
      if (points is! List || points.length > 128) return null;
      for (final pair in points) {
        if (pair is! List || pair.length != 2) return null;
        final t = pair.first, p = pair.last;
        if (t is! num ||
            p is! num ||
            !t.isFinite ||
            !p.isFinite ||
            t >= 1 ||
            p >= 1 ||
            t <= (knots.lastOrNull?.time ?? 0) ||
            p <= (knots.lastOrNull?.progress ?? 0)) {
          return null;
        }
        knots.add((time: t.toDouble(), progress: p.toDouble()));
      }
    }
    return VoiceClock._(
      List.unmodifiable(spans),
      total,
      List.unmodifiable(knots),
    );
  }

  double spokenAt(double elapsed) {
    var spoken = 0.0;
    for (final span in spans) {
      if (elapsed <= span.start) break;
      spoken += elapsed < span.end
          ? elapsed - span.start
          : span.end - span.start;
      if (elapsed < span.end) break;
    }
    return spoken;
  }

  double progress(double elapsed) {
    final t = (spokenAt(elapsed) / active).clamp(0.0, 1.0);
    if (knots.isEmpty || t == 1) return t;
    var x = 0.0, y = 0.0;
    for (final k in knots) {
      if (t <= k.time) return y + (k.progress - y) * (t - x) / (k.time - x);
      x = k.time;
      y = k.progress;
    }
    return y + (1 - y) * (t - x) / (1 - x);
  }
}
