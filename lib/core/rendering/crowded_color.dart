part of 'color_schedule.dart';

typedef _Allowance = ({
  double solo,
  double capacity,
  double threshold,
  String? deferred,
});

/// Spend any remaining deficit across the usable tails proportionally.
/// Preserve the last speech anchor, at least four frames of ink and a
/// minimum drawing duration based on the measured length of the strokes.
Map<String, ColorWindow> _redistribute(
  Map<String, ColorWindow> windows,
  Map<String, ColorGuide> guides,
  Map<String, double> targets,
  double deficit,
  double fps,
) {
  if (deficit < 1 / fps || windows.isEmpty) return windows;
  final slots = <String, _Allowance>{};
  final pending = <String>[];
  final minimum = math.max(.12, 3 / fps);
  for (final entry in guides.entries) {
    final id = entry.key, guide = entry.value;
    final target = targets[id];
    if (target == null) continue;
    final window = windows[id];
    if (window == null) {
      pending.add(id);
      continue;
    }
    final ink = guide.ink * (1 - window._anchor);
    final tail = guide.clock.active * window._tail;
    final reserve = math.max(4 / fps, math.max(.28 * tail, .40 * ink));
    final room = tail - reserve - window.seconds;
    if (room <= 0) continue;

    // Don't stretch a tiny shape to occupy an entire long cue. Use the
    // surplus for one already outlined object which couldn't fit earlier.
    final own = math.max(0.0, 1.4 * target - window.seconds);
    final solo = math.min(room, own);
    // A shared slot budgets both objects together, so a stretch allowance
    // for the current object cannot crowd out a previously deferred one.
    final spare = room + window.seconds - target;
    String? best;
    if (spare >= minimum) {
      for (final other in pending) {
        final prior = guides[other]!;
        if (prior.start + prior.clock.spans.last.end > guide.start + 1e-9) {
          continue;
        }
        if (targets[other]! * .55 > spare) continue;
        if (best == null || targets[other]! > targets[best]!) best = other;
      }
    }
    final cost = targets[best] ?? 0.0;
    final threshold = target - window.seconds + math.max(minimum, cost * .55);
    if (best != null && threshold <= deficit) {
      pending.remove(best);
      slots[id] = (
        solo: solo,
        capacity: math.min(room, target + cost - window.seconds),
        threshold: threshold,
        deferred: best,
      );
    } else {
      slots[id] = (solo: solo, capacity: solo, threshold: 0.0, deferred: null);
    }
  }
  return _distribute(slots, windows, deficit);
}

/// If a proportional share is too short for an extra object, return that
/// time to the remaining slots instead of starting an incomplete transfer.
Map<String, ColorWindow> _distribute(
  Map<String, _Allowance> slots,
  Map<String, ColorWindow> windows,
  double deficit,
) {
  final result = {...windows};
  while (slots.isNotEmpty) {
    final capacity = slots.values.fold(0.0, (sum, s) => sum + s.capacity);
    if (capacity <= 0) break;
    final ratio = math.min(1.0, deficit / capacity);
    final short = slots.entries
        .where((e) => e.value.capacity * ratio < e.value.threshold)
        .firstOrNull;
    if (short != null) {
      final solo = short.value.solo;
      slots[short.key] = (
        solo: solo,
        capacity: solo,
        threshold: 0.0,
        deferred: null,
      );
      continue;
    }
    for (final entry in slots.entries) {
      final w = windows[entry.key]!, slot = entry.value;
      result[entry.key] = ColorWindow(
        w.start,
        w.clock,
        w.seconds + slot.capacity * ratio,
        deferred: slot.deferred,
      );
    }
    break;
  }
  return result;
}

/// Bind color to its playback window without changing saved guide ownership.
Iterable<ColorContour> scheduledContours(
  List<ColorContour> contours,
  Map<String, ColorWindow> windows,
) sync* {
  if (windows.values.every((w) => w.deferred == null)) {
    for (final early in [true, false]) {
      yield* contours.where((c) => windows.containsKey(c.owner) == early);
    }
    return;
  }
  final moved = <String>{};
  for (final entry in windows.entries) {
    yield* contours.where((c) => c.owner == entry.key);
    final id = entry.value.deferred;
    if (id == null) continue;
    moved.add(id);
    for (final c in contours.where((c) => c.owner == id)) {
      yield ColorContour(
        c.points,
        owner: entry.key,
        details: c.details,
        detailLength: c.detailLength,
      );
    }
  }
  for (final c in contours) {
    if (!windows.containsKey(c.owner) && !moved.contains(c.owner)) yield c;
  }
}
