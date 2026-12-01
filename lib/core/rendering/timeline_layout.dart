import 'dart:math' as math;

import '../document/domain/project.dart';
import 'timeline.dart';

class TimelineCard {
  const TimelineCard(
    this.index,
    this.x,
    this.width,
    this.duration,
    this.gap,
    this.transition,
  );
  final int index;
  final double x, width, duration, gap;
  final Transition transition;
}

class TimelineLayout {
  TimelineLayout(DoodleProject project, double zoom)
    : pixelsPerSecond = 40 * zoom.clamp(.25, 4).toDouble() {
    final minimum = math.max(40.0, 160 * zoom.clamp(.25, 4).toDouble());
    var x = 0.0;
    for (final (index, scene) in project.scenes.indexed) {
      // The original navigational timeline includes hidden graphics in its estimate.
      var cursor = 0.0, graphics = 0.0;
      for (final g in scene.graphics) {
        final end = cursor + g.delay + g.duration;
        cursor = end;
        graphics = math.max(graphics, end);
      }
      final camera = scene.cameras.fold(0.0, (end, c) => math.max(end, c.end));
      final duration = math.max(graphics, camera),
          w = math.max(minimum, duration * pixelsPerSecond);
      final transition = index + 1 == project.scenes.length
          ? Transition.none
          : scene.transitionOverride == 0
          ? project.settings.transition
          : Transition.values[scene.transitionOverride - 1];
      final gap = transition == Transition.none
          ? 6.0
          : math.max(
              20.0,
              project.settings.transitionDuration * pixelsPerSecond,
            );
      cards.add(TimelineCard(index, x, w, duration, gap, transition));
      x += w + gap;
    }
    realWidth = cards.isEmpty ? minimum : cards.last.x + cards.last.width;
    addX = x;
    addWidth = minimum;
    width = x + minimum + 6;
  }

  /// Accurate display layout from the same compiled timeline as playback.
  TimelineLayout.fromPlan(ProjectPlan plan, double scale)
    : pixelsPerSecond = scale {
    for (final (index, segment) in plan.segments.indexed) {
      final next = index + 1 < plan.segments.length
          ? plan.segments[index + 1]
          : null;
      cards.add(
        TimelineCard(
          index,
          segment.contentStart * scale,
          segment.plan.duration * scale,
          segment.plan.duration,
          (next?.transitionDuration ?? 0) * scale,
          next?.transition ?? Transition.none,
        ),
      );
    }
    realWidth = plan.duration * scale;
    addX = realWidth + 6;
    addWidth = 48;
    width = addX + addWidth + 6;
  }
  final double pixelsPerSecond;
  final List<TimelineCard> cards = [];
  late final double realWidth, width, addX, addWidth;

  /// Insertion slots are between scenes, including before first/after last.
  int insertionAt(double x) {
    for (final card in cards) {
      if (x < card.x + card.width / 2) return card.index;
    }
    return cards.length;
  }

  double insertionX(int slot) => slot == 0
      ? 0
      : slot >= cards.length
      ? realWidth
      : cards[slot].x - cards[slot - 1].gap / 2;
  double get tickInterval =>
      <double>[
        0.1,
        .2,
        .5,
        1.0,
        2,
        5,
        10,
        15,
        30,
        60,
        120,
        300,
        600,
        1200,
        1800,
        3600,
        7200,
        14400,
        43200,
        86400,
      ].firstWhere(
        (s) => s * pixelsPerSecond >= 72,
        orElse: () => (72 / pixelsPerSecond / 86400).ceil() * 86400,
      );
}
