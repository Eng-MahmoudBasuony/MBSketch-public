import '../../../../core/document/domain/project.dart';
import '../../../drawing_order/domain/drawing_order_policy.dart';
import '../../../layers/domain/layer_operations.dart';

/// Compute selection and layer proposals without changing the editor or history.
final class SceneSelection {
  const SceneSelection(this.scene, this.selection);

  final Scene scene;
  final Set<String> selection;

  Set<String> pick(String? id, {required bool additive}) {
    final selected = additive ? {...selection} : <String>{};
    if (id != null) {
      final g = scene.graphics.firstWhere((g) => g.id == id);
      final ids = g.groupId == null
          ? {id}
          : scene.graphics
                .where((x) => x.groupId == g.groupId)
                .map((x) => x.id)
                .toSet();
      if (additive && selected.contains(id)) {
        selected.removeAll(ids);
      } else {
        selected.addAll(ids);
      }
    }

    return selected;
  }

  Set<String> get allEditable => scene.graphics
      .where((g) => g.visible && !g.locked)
      .map((g) => g.id)
      .toSet();

  Set<String> range(Set<String> ids, {required bool additive}) {
    final expanded = LayerOperations.expandGroups(scene.graphics, ids);
    return additive ? {...selection, ...expanded} : expanded;
  }

  List<Graphic> get selectedGraphics =>
      scene.graphics.where((g) => selection.contains(g.id)).toList();

  Scene removeUnlocked() => scene.copyWith(
    graphics: scene.graphics
        .where((g) => !selection.contains(g.id) || g.locked)
        .toList(),
  );

  Scene withGroup(String? group) => scene.copyWith(
    graphics: [
      for (final g in scene.graphics)
        selection.contains(g.id)
            ? g.copyWith(groupId: group, clearGroup: group == null)
            : g,
    ],
  );

  ({List<String> source, List<String> result})? moveRows(
    int displayedOld,
    int displayedNew,
  ) {
    final graphics = scene.graphics, count = graphics.length;
    if (displayedOld < 0 || displayedOld >= count) return null;
    final dragged = graphics[count - 1 - displayedOld].id;
    final selected = LayerOperations.expandGroups(
      graphics,
      selection.contains(dragged) ? selection : {dragged},
    );
    // ReorderableList passes the final index after removing the dragged row.
    final displayedGap = displayedNew + (displayedNew > displayedOld ? 1 : 0);
    final source = graphics.map((g) => g.id).toList();

    final result = DrawingOrderPolicy.moveBlock(
      source,
      selected,
      count - displayedGap,
    );
    return result == null ? null : (source: source, result: result);
  }
}
