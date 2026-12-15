import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/document/domain/project.dart';
import '../../../focus/domain/focus_effect.dart';

/// Pasting into an existing scene needs fresh group IDs and an offset.
List<Graphic> pastedGraphics(List<Graphic> clipboard) {
  final groups = <String, String>{};
  final ids = {for (final g in clipboard) g.id: newId()};
  return clipboard
      .map(
        (g) => g.copyWith(
          id: ids[g.id],
          sourceJson: remapGraphicConnections(g, ids),
          x: g.x + 20,
          y: g.y + 20,
          groupId: g.groupId == null
              ? null
              : groups.putIfAbsent(g.groupId!, newId),
        ),
      )
      .toList();
}

/// A new scene keeps its groups and coordinates, but its camera references
/// must follow the newly assigned graphic IDs.
Scene duplicatedScene(Scene scene) {
  final ids = {for (final g in scene.graphics) g.id: newId()};
  return scene.copyWith(
    name: '${scene.name} copy',
    cameras: FocusEffect.remapTargets(scene.cameras, ids),
    graphics: scene.graphics
        .map(
          (g) => g.copyWith(
            id: ids[g.id],
            sourceJson: remapGraphicConnections(g, ids),
          ),
        )
        .toList(),
  );
}
