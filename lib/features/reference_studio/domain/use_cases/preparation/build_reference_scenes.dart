import 'dart:ui';

import '../../../../../core/document/domain/project.dart';
import '../../reference_document.dart';
import '../../reference_scene_repair.dart';

/// Only separated scenes need board identity for idempotent batch additions.
/// A transition belongs to the gap between two approved scenes.
List<Scene> buildReferenceScenes(
  ReferenceDocument document,
  Size canvas, {
  required bool separateElements,
  required Map<String, Scene> animated,
}) {
  final scenes = <Scene>[];
  for (final board in document.boards.where((board) => board.approved)) {
    if (!separateElements) {
      scenes.add(board.toScene(canvas, document.reference!));
      continue;
    }
    final scene =
        animated[board.id] ?? board.toScene(canvas, document.reference!);
    scenes.add(
      Scene.fromJson({...scene.toJson(), referenceBoardKey: board.id}),
    );
  }
  if (document.sceneTransition != 0) {
    for (var index = 0; index + 1 < scenes.length; index++) {
      scenes[index] = scenes[index].copyWith(
        transitionOverride: document.sceneTransition,
      );
    }
  }
  return scenes;
}
