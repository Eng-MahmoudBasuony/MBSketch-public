import 'dart:math' as math;

const _frameArithmeticTolerance = 1e-7;

/// Legacy midpoint-to-even frame rounding, shared by all export consumers.
int referenceRound(double value) {
  final lower = value.floor(), fraction = value - value.floor();
  if (fraction == .5) return lower.isEven ? lower : lower + 1;
  return value.round();
}

class ExportClockInput {
  const ExportClockInput(this.duration, this.transition, this.narrationGroup);
  final double duration, transition;

  /// Only a validated, complete narration placement opts into a continuous run.
  final String? narrationGroup;
}

class ExportSceneClock {
  const ExportSceneClock({
    required this.startFrame,
    required this.transitionFrames,
    required this.contentFrames,
    required this.narrationStart,
    required this.continuousNarration,
  });
  final int startFrame, transitionFrames, contentFrames;
  final double narrationStart;
  final bool continuousNarration;
  int get contentStartFrame => startFrame + transitionFrames;
  int get endFrame => contentStartFrame + contentFrames;
  double localOffset(double fps) =>
      continuousNarration ? contentStartFrame / fps - narrationStart : 0;
}

/// Immutable prepared frame/audio clock. Legacy scenes keep independent frame
/// rounding. One contiguous narration run rounds its internal cumulative
/// boundaries, then ceilings its final boundary so no source sample is capped.
class ExportClock {
  ExportClock._(this.scenes, this.frameCount);
  factory ExportClock(List<ExportClockInput> inputs, double fps) {
    if (!fps.isFinite ||
        fps <= 0 ||
        inputs.any(
          (s) =>
              !s.duration.isFinite ||
              s.duration < 0 ||
              !s.transition.isFinite ||
              s.transition < 0,
        )) {
      throw ArgumentError('Export clock requires finite nonnegative timing.');
    }
    final result = <ExportSceneClock>[];
    var cursor = 0, index = 0;
    while (index < inputs.length) {
      final first = inputs[index];
      final transition = first.transition > 0
          ? math.max(1, referenceRound(first.transition * fps))
          : 0;
      // Below one frame, distinct visual scenes cannot share a meaningful
      // continuous frame clock. Keep their established minimum-frame fallback.
      final group = first.duration * fps + _frameArithmeticTolerance >= 1
          ? first.narrationGroup
          : null;
      if (group == null) {
        final row = ExportSceneClock(
          startFrame: cursor,
          transitionFrames: transition,
          contentFrames: math.max(1, referenceRound(first.duration * fps)),
          narrationStart: (cursor + transition) / fps,
          continuousNarration: false,
        );
        result.add(row);
        cursor = row.endFrame;
        index++;
        continue;
      }
      var end = index + 1;
      while (end < inputs.length &&
          inputs[end].narrationGroup == group &&
          inputs[end].transition == 0 &&
          inputs[end].duration * fps + _frameArithmeticTolerance >= 1) {
        end++;
      }
      final anchor = cursor + transition;
      var duration = 0.0, boundary = 0;
      for (var current = index; current < end; current++) {
        final elapsed = duration;
        duration += inputs[current].duration;
        // A floating-point sum can sit just above an exact integer frame. This
        // tolerance is far below a 48 kHz sample; it never removes a real sample.
        final target = current == end - 1
            ? (duration * fps - _frameArithmeticTolerance).ceil()
            : referenceRound(duration * fps);
        final nextBoundary = math.max(boundary + 1, target);
        final row = ExportSceneClock(
          startFrame: cursor,
          transitionFrames: current == index ? transition : 0,
          contentFrames: nextBoundary - boundary,
          narrationStart: anchor / fps + elapsed,
          continuousNarration: true,
        );
        result.add(row);
        cursor = row.endFrame;
        boundary = nextBoundary;
      }
      index = end;
    }
    return ExportClock._(
      List.unmodifiable(result),
      cursor + referenceRound(fps * .5),
    );
  }
  final List<ExportSceneClock> scenes;
  final int frameCount;
}
