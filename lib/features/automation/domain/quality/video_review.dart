import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/rendering/stroke_forecast.dart';
import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';

part 'composition_review.dart';
part 'timing_review.dart';
part 'hand_review.dart';

/// Review the same immutable plan used by approval and export. Findings are
/// advisory and never become document metadata or change a drawing clock.
Future<Map<String, Object>> reviewVideo(
  ProjectPlan plan,
  bool Function() current,
) async {
  final results = _Findings();
  for (final (index, segment) in plan.segments.indexed) {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final scene = segment.plan;
    final clock = plan.exportClock.scenes[index];
    final fps = plan.project.settings.videoRate.fps;
    final review = _SceneReview(
      scene,
      plan.project.settings.size,
      fps,
      index + 1,
      clock.contentStartFrame / fps - clock.localOffset(fps),
      results,
    );
    review.composition();
    review.timing();
    if (plan.project.settings.hand != 4) {
      await review.hand(clock.contentFrames, clock.localOffset(fps), current);
    }
    await Future<void>.delayed(Duration.zero);
  }
  if (!current()) throw const EditFailure('STALE_CONTEXT');
  return results.report(plan.segments.length);
}

final class _SceneReview {
  _SceneReview(
    this.plan,
    this.size,
    this.fps,
    this.number,
    this.start,
    this.results,
  );
  final ScenePlan plan;
  final Size size;
  final double fps, start;
  final int number;
  final _Findings results;

  void flag(
    String category,
    String code,
    double time, {
    int? layer,
    int? other,
    int? clip,
  }) {
    results.add({
      'scene': number,
      'category': category,
      'code': code,
      'seconds': (math.max(0.0, start + time) * 1000).round() / 1000,
      if (layer != null) 'layer': layer + 1,
      if (other != null) 'otherLayer': other + 1,
      if (clip != null) 'clip': clip + 1,
    });
  }
}

final class _Findings {
  final counts = {'composition': 0, 'timing': 0, 'hand': 0};
  final issues = <Map<String, Object>>[];
  int total = 0, samples = 0, tracked = 0, untracked = 0;
  void add(Map<String, Object> issue) {
    total++;
    counts[issue['category'] as String] = counts[issue['category']]! + 1;
    if (issues.length < 48) issues.add(issue);
  }

  Map<String, Object> report(int scenes) => {
    'status': total > 0
        ? 'warnings'
        : untracked > 0
        ? 'partial'
        : 'clear',
    'scenes': scenes,
    'counts': counts,
    'issues': issues,
    'omitted': total - issues.length,
    'handSamples': samples,
    'trackedLayers': tracked,
    'untrackedLayers': untracked,
  };
}
