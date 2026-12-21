import 'dart:math' as math;

/// Join unambiguous consecutive transfers within one narration cue.
final class PacketTiming {
  PacketTiming(
    this.source,
    this.target,
    this.start,
    this.limit, {
    this.travel = .92,
  });
  final String source, target;
  final double start, limit, travel;
  double get arrival => math.min(start + travel, limit);
  bool _incoming = false;
  double? _departure;
  double get end => _departure ?? arrival;

  void link(Iterable<PacketTiming> trips) {
    final next = trips
        .where(
          (p) => p.source == target && p.start >= arrival && p.limit == limit,
        )
        .singleOrNull;
    if (next == null ||
        trips.any((p) => p != this && p.target == target && p.limit == limit)) {
      return;
    }
    _departure = next.start;
    next._incoming = true;
  }

  double progress(double t) =>
      (t * (end - start) / (arrival - start)).clamp(0.0, 1.0);

  double visibility(double u) =>
      math.min(_incoming ? 1.0 : u * 7, _departure != null ? 1.0 : (1 - u) * 7);
}
