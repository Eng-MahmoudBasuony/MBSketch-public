import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';

typedef FittedTimelineScale = ({double span, double? viewport});

/// Captures scene identity and the geometry a drop slot was measured against.
/// Panning stays valid, but a new plan, scene order or fitted scale invalidates it.
class SceneReorderSession {
  SceneReorderSession({
    required this.sceneId,
    required DoodleProject project,
    required this.plan,
    required this.scale,
  }) : _projectId = project.id,
       _order = project.scenes.map((s) => s.id).toList(growable: false);

  final String sceneId;
  final String _projectId;
  final List<String> _order;
  final ProjectPlan? plan;
  final FittedTimelineScale? scale;

  bool matches({
    required DoodleProject project,
    required ProjectPlan? plan,
    required FittedTimelineScale? scale,
  }) =>
      this.plan == plan &&
      this.scale == scale &&
      _projectId == project.id &&
      _order.length == project.scenes.length &&
      _order.indexed.every((entry) => project.scenes[entry.$1].id == entry.$2);

  /// Insertion slots are measured before removing the dragged scene.
  ({int from, int to})? resolve(String id, int? slot) {
    if (id != sceneId || slot == null) return null;
    final from = _order.indexOf(id);
    final to = slot > from ? slot - 1 : slot;
    return from == to ? null : (from: from, to: to);
  }
}
