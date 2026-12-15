import '../../../../core/rendering/timeline.dart';
import 'drawing_order_cubit.dart';
import '../../../editor/domain/document/editor_cubit.dart';

/// Borrows the shared artwork store and builds only on an explicit preview.
/// No document mutation or independent clock/audio/resource owner is introduced.
Future<ProjectPlan?> buildDrawingOrderPreview(
  EditorCubit editor,
  DrawingOrderCubit draft,
) async {
  if (!draft.validate()) return null;
  final request = draft.state;
  final project = editor.state.project;
  final epoch = editor.documentEpoch;
  final order = request.resultIds;
  final graphics = {for (final g in editor.state.scene.graphics) g.id: g};
  final scenes = [...project.scenes];
  scenes[editor.state.sceneIndex] = editor.state.scene.copyWith(
    graphics: [for (final id in order) graphics[id]!],
  );
  bool current() =>
      !editor.isClosed &&
      !draft.isClosed &&
      editor.documentEpoch == epoch &&
      identical(editor.state.project, project) &&
      identical(draft.state, request) &&
      draft.validate();
  try {
    final plan = await ProjectPlan.build(
      project.copyWith(scenes: scenes),
      editor.artworks,
      isCurrent: current,
    );
    return current() ? plan : null;
  } on PlanBuildCancelled {
    return null;
  }
}
