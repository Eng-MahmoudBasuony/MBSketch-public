import 'dart:math' as math;

import '../../../../../core/rendering/timeline.dart';
import '../../../../segment_preview/domain/preview_range.dart';

/// Converts elapsed ticker time into project time. The window retains the
/// ticker, audio player and the single observable playhead shared with painters.
class PreviewPlaybackClock {
  double _anchor = 0;
  int? _audioPhase;

  void begin(ProjectPlan plan, double position) {
    _anchor = position;
    _audioPhase = _phaseAt(plan, position);
  }

  // Seeking synchronizes the player separately. Preserve the previous phase
  // until the first tick following a manual seek or resume.
  void reanchor(double position) => _anchor = position;

  ({double position, bool restart, bool finished}) advance(
    Duration elapsed,
    double duration,
    PreviewRange? range,
  ) {
    final end = range?.end ?? duration;
    final next = math.min(
      end,
      _anchor + elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    );
    if (range != null && range.loop && next >= end) {
      return (position: range.start, restart: true, finished: false);
    }
    return (position: next, restart: false, finished: next >= end);
  }

  bool enteredAudioPhase(ProjectPlan plan, double position) {
    final phase = _phaseAt(plan, position);
    if (phase == _audioPhase) return false;
    _audioPhase = phase;
    return true;
  }

  // Each scene has separate transition and content phases.
  int _phaseAt(ProjectPlan plan, double position) {
    final index = plan.indexAt(position);
    return index * 2 + (position >= plan.segments[index].contentStart ? 1 : 0);
  }
}
