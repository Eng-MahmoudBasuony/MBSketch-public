import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/grip_track.dart';
import '../../../../core/rendering/hand_silhouette.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/wrist_motion.dart';
import 'occlusion_check.dart';

/// Candidate for mixed diagrams. The caller still has to show a measurable
/// reduction of hand interference and preserve the complete review.
Scene? diagramGrip(Scene scene) {
  final visible = scene.graphics.where((g) => g.visible);
  if (scene.graphics.any((g) => g.locked) ||
      !visible.any((g) => g.text != null)) {
    return null;
  }
  final drawings = visible
      .where((g) => g.svg != null && !g.preDrawn && g.text == null)
      .toSet();
  if (drawings.length < 3) return null;
  const tracking = [
    pixelGripKey,
    silhouetteKey,
    predictiveGripKey,
    naturalHandKey,
  ];
  final protected = protectInk(scene);
  if (protected == null &&
      tracking.every((k) => scene.sourceJson[k] == true) &&
      drawings.every((g) => g.sourceJson[sketchHandKey] == true)) {
    return null;
  }
  return scene.copyWith(
    sourceJson: {
      ...(protected ?? scene).sourceJson,
      for (final key in tracking) key: true,
    },
    graphics: [
      for (final g in scene.graphics)
        if (drawings.contains(g))
          g.copyWith(sourceJson: {...g.sourceJson, sketchHandKey: true})
        else
          g,
    ],
  );
}
