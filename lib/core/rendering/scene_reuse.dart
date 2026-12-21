part of 'timeline.dart';

GraphicPlan? Function(Graphic) _reusableLayer(
  ScenePlan? previous,
  ArtworkStore store,
) {
  final byGraphic = {
    for (final g in previous?.graphics ?? <GraphicPlan>[]) g.graphic: g,
  };
  final byId = <String, GraphicPlan>{};
  final ambiguous = <String>{};
  for (final g in previous?.graphics ?? <GraphicPlan>[]) {
    if (byId.containsKey(g.graphic.id)) ambiguous.add(g.graphic.id);
    byId[g.graphic.id] = g;
  }
  return (Graphic graphic) {
    final exact = byGraphic[graphic];
    if (exact != null) return exact;
    final candidate = ambiguous.contains(graphic.id) ? null : byId[graphic.id];
    return candidate != null &&
            store.key(candidate.graphic) == store.key(graphic)
        ? candidate
        : null;
  };
}

/// A superseded editor build stops at the next bounded batch boundary.
class PlanBuildCancelled implements Exception {
  const PlanBuildCancelled();
}

void _checkBuild(bool Function()? isCurrent) {
  if (isCurrent != null && !isCurrent()) throw const PlanBuildCancelled();
}

bool _sameHand(ProjectSettings? prior, ProjectSettings current) =>
    prior?.hand == current.hand &&
    prior?.customHand == current.customHand &&
    prior?.customHandPlacement == current.customHandPlacement;

bool _canReuse(
  ProjectPlan? prior,
  ArtworkStore store,
  ProjectSettings current,
) {
  if (prior == null || !identical(prior._store, store)) return false;
  final settings = prior.project.settings;
  return settings.entrance == current.entrance &&
      settings.videoRate == current.videoRate &&
      settings.size == current.size;
}
