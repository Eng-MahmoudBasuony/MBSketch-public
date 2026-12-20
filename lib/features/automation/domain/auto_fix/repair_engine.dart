import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';
import '../quality/video_review.dart';
import 'occlusion_check.dart';
import 'repair_candidates.dart';
import 'repair_guards.dart';

typedef RepairResult = ({
  ProjectPlan plan,
  List<Map<String, Object>> changes,
  Map<String, Object> before,
  Map<String, Object> after,
});

/// Prepare a bounded immutable draft. Approval and history belong to the editor.
/// Each step must keep all previous fixes and pass the complete preflight.
Future<RepairResult> prepareRepair(
  ProjectPlan plan,
  ArtworkStore store,
  List<Map<String, dynamic>> issues,
  bool Function() current,
) async {
  final before = await reviewVideo(plan, current);
  var after = before, draft = plan;
  final protected = anchors(plan.project);
  final accepted = <RepairTarget>[];
  final changes = <Map<String, Object>>[];
  var budget = 12;
  for (final issue in issues.take(48)) {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    if (budget <= 0 || changes.length >= 6 || after['omitted'] != 0) break;
    final n = issue['scene'];
    if (n is! int || n < 1 || n > draft.segments.length) continue;
    final source = draft.segments[n - 1].plan.scene;
    final fps = plan.project.settings.videoRate.fps;
    final clock = plan.exportClock.scenes[n - 1];
    final origin = clock.contentStartFrame / fps - clock.localOffset(fps);
    final target = RepairTarget.read(draft.segments[n - 1].plan, issue, origin);
    if (target == null) continue;
    for (final candidate
        in target.candidates(plan.project.settings.size).take(3)) {
      if (budget-- <= 0) break;
      final scene = candidate.scene;
      if (!stableScene(protected, source, scene) ||
          hasUnsafeClearanceConnection([scene])) {
        continue;
      }
      final scenes = [...draft.project.scenes]..[n - 1] = scene;
      final project = draft.project.copyWith(scenes: scenes);
      final ProjectPlan next;
      try {
        next = await ProjectPlan.build(
          project,
          store,
          previous: draft,
          isCurrent: current,
        );
      } on PlanBuildCancelled {
        throw const EditFailure('STALE_CONTEXT');
      }
      if (!current()) throw const EditFailure('STALE_CONTEXT');
      if (next.duration != plan.duration ||
          next.exportClock.frameCount != plan.exportClock.frameCount) {
        continue;
      }
      final review = await reviewVideo(next, current);
      if (!safeReview(after, review)) continue;
      final improved = target.code == 'occlusion'
          ? await reducedOcclusion(
              target.plan,
              next.segments[n - 1].plan,
              target.layer,
              target.time,
              store,
              plan.project.settings,
              current,
            )
          : target.improves(
              next.segments[n - 1].plan,
              plan.project.settings.size,
              after,
              review,
            );
      if (!improved ||
          accepted.any(
            (prior) =>
                prior.sceneNumber == n &&
                !prior.preserved(
                  next.segments[n - 1].plan,
                  project.settings.size,
                ),
          )) {
        continue;
      }
      accepted.add(target);
      changes.add({
        'scene': n,
        'layer': target.layer + 1,
        'code': target.code,
        'seconds': (origin + target.comparisonTime).clamp(
          clock.contentStartFrame / fps,
          (clock.endFrame - 1) / fps,
        ),
        'action': candidate.action,
      });
      after = review;
      draft = next;
      break;
    }
  }
  return (plan: draft, changes: changes, before: before, after: after);
}
