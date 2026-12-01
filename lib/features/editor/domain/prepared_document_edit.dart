import '../../../core/document/domain/project.dart';
import '../../../core/rendering/timeline.dart';
import 'editor_context.dart';

/// An uncommitted result and its shared rendering plan. The requesting session
/// owns this short-lived proposal; the artwork store and its resources are
/// borrowed. Discarding a proposal requires no document or resource mutation.
class PreparedDocumentEdit {
  PreparedDocumentEdit({
    required this.source,
    required this.project,
    required this.plan,
    this.sceneIndex,
  }) {
    if (plan != null && !identical(plan!.project, project)) {
      throw ArgumentError(
        'The prepared plan must belong to the proposed project.',
      );
    }
    if (!isNoOp && plan == null) {
      throw ArgumentError('A changed project requires a prepared plan.');
    }
  }

  final EditorContext source;
  final DoodleProject project;
  final ProjectPlan? plan;
  final int? sceneIndex;

  bool get isNoOp => identical(project, source.project);

  static bool acceptsSceneIndex(DoodleProject project, int sceneIndex) =>
      sceneIndex >= 0 && sceneIndex < project.scenes.length;
}
