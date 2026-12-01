import 'dart:math' as math;

import 'timeline.dart';
import '../document/domain/export_clock.dart';
export '../document/domain/export_clock.dart' show referenceRound;

/// Export samples each scene separately at 30 fps, using .NET
/// midpoint-to-even rounding, then holds its last sampled state for 0.5 seconds.
class ExportSample {
  const ExportSample(
    this.time, {
    this.hideHand = false,
    this.sceneIndex,
    this.sceneTime,
    this.transitionSegmentIndex,
    this.transitionProgress,
  });
  final double time;
  final bool hideHand;
  final int? sceneIndex, transitionSegmentIndex;
  final double? sceneTime, transitionProgress;
}

int exportSceneFrameCount(SceneSegment segment, [double fps = 30]) =>
    math.max(1, referenceRound(segment.plan.duration * fps));

/// Preview retains continuous motion, but resolves the last scene-frame window
/// to the completed picture just like exportSamples. Otherwise a hard cut can
/// skip the only instant at which the final graphic's fills become visible.
double scenePreviewTime(
  SceneSegment segment,
  double localTime,
  double fps, {
  int? frameCount,
  double localOffset = 0,
}) {
  final t = localTime.clamp(0.0, segment.plan.duration);
  final lastFrameStart =
      ((frameCount ?? exportSceneFrameCount(segment, fps)) - 1) / fps +
      localOffset;
  return t >= lastFrameStart - 1e-9 ? segment.plan.duration : t;
}

int exportTransitionFrameCount(SceneSegment segment, [double fps = 30]) =>
    segment.transitionDuration > 0
    ? math.max(1, referenceRound(segment.transitionDuration * fps))
    : 0;

/// Count without allocating per-frame samples (audio needs only the clock).
int exportFrameCount(ProjectPlan plan) => plan.exportClock.frameCount;

List<ExportSample> exportSamples(ProjectPlan plan) {
  final fps = plan.project.settings.videoRate.fps;
  final samples = <ExportSample>[];
  for (final (sceneIndex, segment) in plan.segments.indexed) {
    final clock = plan.exportClock.scenes[sceneIndex];
    if (segment.transitionDuration > 0) {
      final count = clock.transitionFrames;
      for (var i = 0; i < count; i++) {
        final previous = plan.segments[sceneIndex - 1];
        // A transition starts from the completed outgoing scene. The original
        // WPF loop retained its last pre-end sample and could omit the final
        // fraction of the last graphic.
        final lastSceneTime = previous.plan.duration;
        samples.add(
          ExportSample(
            segment.start + i / fps,
            sceneIndex: sceneIndex - 1,
            sceneTime: lastSceneTime,
            transitionSegmentIndex: sceneIndex,
            transitionProgress: (i / fps / segment.transitionDuration).clamp(
              0,
              1,
            ),
          ),
        );
      }
    }
    final count = clock.contentFrames;
    for (var i = 0; i < count; i++) {
      samples.add(
        ExportSample(
          segment.contentStart +
              (i / fps + clock.localOffset(fps)).clamp(
                0.0,
                segment.plan.duration,
              ),
          sceneIndex: sceneIndex,
          // Sample the exact completed state in the scene's final frame. This
          // keeps the frame count and video duration stable while ensuring the
          // final stroke is present before a transition or terminal hold.
          sceneTime: i == count - 1
              ? segment.plan.duration
              : (i / fps + clock.localOffset(fps)).clamp(
                  0.0,
                  segment.plan.duration,
                ),
        ),
      );
    }
  }
  final last = samples.lastOrNull ?? const ExportSample(0);
  samples.addAll(
    List.generate(
      exportFrameCount(plan) - samples.length,
      (_) => ExportSample(
        last.time,
        hideHand: true,
        sceneIndex: last.sceneIndex,
        sceneTime: last.sceneTime,
      ),
    ),
  );
  return List.unmodifiable(samples);
}
