import 'dart:math' as math;

import '../../../core/rendering/timeline.dart';
import '../../focus/domain/focus_effect.dart';

/// Temporary playback bounds; never serialized into the document or exporter.
class PreviewRange {
  const PreviewRange(
    this.start,
    this.end, {
    this.loop = false,
    this.before = .5,
    this.after = .5,
  });
  final double start, end;
  final bool loop;
  final double before, after;
  PreviewRange copyWith({double? start, double? end, bool? loop}) =>
      PreviewRange(
        start ?? this.start,
        end ?? this.end,
        loop: loop ?? this.loop,
        before: before,
        after: after,
      );
  double get duration => end - start;
  PreviewRange bounded(double duration) {
    if (!duration.isFinite ||
        duration <= 0 ||
        !start.isFinite ||
        !end.isFinite) {
      throw const FormatException('No playable segment is available.');
    }
    final a = start.clamp(0.0, duration).toDouble(),
        b = end.clamp(0.0, duration).toDouble();
    if (b - a < .1 - 1e-9) {
      throw const FormatException('Preview end must follow its start.');
    }
    return copyWith(start: a, end: b);
  }

  static PreviewRange selected(
    ProjectPlan plan,
    int sceneIndex,
    Set<String> ids, {
    double before = .5,
    double after = .5,
    bool loop = false,
  }) {
    if (ids.isEmpty || sceneIndex < 0 || sceneIndex >= plan.segments.length) {
      throw const FormatException('Select a visible element to preview.');
    }
    final scene = plan.segments[sceneIndex];
    final graphics = scene.plan.graphics
        .where((g) => ids.contains(g.graphic.id))
        .toList();
    if (graphics.isEmpty) {
      throw const FormatException('Select a visible element to preview.');
    }
    if (!before.isFinite || before < 0 || !after.isFinite || after < 0) {
      throw const FormatException('Invalid preview margin.');
    }
    var a = graphics.map((g) => g.start).reduce(math.min),
        b = graphics
            .map((g) => math.min(g.playbackEnd, scene.plan.duration))
            .reduce(math.max);
    for (final camera in scene.plan.scene.cameras) {
      final focus = FocusEffect.of(camera);
      if (focus != null && focus.targetIds.any(ids.contains)) {
        a = math.min(a, focus.start);
        b = math.max(b, focus.end);
      }
    }
    if (b <= a) b = a + .1;
    return PreviewRange(
      scene.contentStart + a - before,
      scene.contentStart + b + after,
      loop: loop,
      before: before,
      after: after,
    ).bounded(plan.duration);
  }
}
