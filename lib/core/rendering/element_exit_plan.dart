import 'dart:ui';

import '../document/domain/element_exit.dart';

/// Strategies operate on already-normalized progress; scheduling is independent.
abstract interface class ExitMotionStrategy {
  double opacity(double progress);
  void transform(
    Canvas canvas,
    Rect bounds,
    double progress,
    ExitDirection direction,
  );
}

class FadeExit implements ExitMotionStrategy {
  const FadeExit();
  @override
  double opacity(double progress) => 1 - progress;
  @override
  void transform(
    Canvas canvas,
    Rect bounds,
    double progress,
    ExitDirection direction,
  ) {}
}

class ShrinkExit extends FadeExit {
  const ShrinkExit();
  @override
  void transform(
    Canvas canvas,
    Rect bounds,
    double progress,
    ExitDirection direction,
  ) {
    canvas.translate(bounds.center.dx, bounds.center.dy);
    canvas.scale(1 - progress * .2);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
  }
}

class SlideExit extends FadeExit {
  const SlideExit();
  static const travelFraction = .25;
  @override
  void transform(
    Canvas canvas,
    Rect bounds,
    double progress,
    ExitDirection direction,
  ) {
    final distance = progress * travelFraction;
    switch (direction) {
      case ExitDirection.left:
        canvas.translate(-bounds.width * distance, 0);
      case ExitDirection.right:
        canvas.translate(bounds.width * distance, 0);
      case ExitDirection.up:
        canvas.translate(0, -bounds.height * distance);
      case ExitDirection.down:
        canvas.translate(0, bounds.height * distance);
    }
  }
}

class ElementExitPlan {
  ElementExitPlan(this.settings, double drawEnd)
    : start = drawEnd + settings.hold,
      strategy = switch (settings.motion) {
        ExitMotion.fade => const FadeExit(),
        ExitMotion.shrink => const ShrinkExit(),
        ExitMotion.slide => const SlideExit(),
      };
  final ElementExitSettings settings;
  final double start;
  final ExitMotionStrategy strategy;
  double get end => start + settings.duration;
  double progress(double time) => time < start
      ? 0
      : settings.duration == 0
      ? 1
      : ((time - start) / settings.duration).clamp(0.0, 1.0);
  double easedProgress(double time) {
    final p = progress(time);
    return p * p * (3 - 2 * p);
  }
}
