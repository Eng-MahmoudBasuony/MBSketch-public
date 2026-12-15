import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../domain/artwork_completion_policy.dart';
import 'artwork_completion_cubit.dart';

Future<ProjectPlan> buildArtworkCompletionPreview(
  EditorCubit editor,
  ArtworkCompletionCubit draft, {
  required DoodleProject source,
  required int documentEpoch,
  required int revision,
  required String sceneId,
}) async {
  final request = draft.state;
  bool current() =>
      !editor.isClosed &&
      !draft.isClosed &&
      identical(source, editor.state.project) &&
      identical(request, draft.state) &&
      editor.documentEpoch == documentEpoch &&
      editor.state.revision == revision &&
      editor.state.scene.id == sceneId;
  if (!current() || request.busy) throw const PlanBuildCancelled();
  final scene = replaceCompletedArtwork(
    editor.state.scene,
    draft.preparedArtwork(),
  );
  // Build only the current scene. No document history, audio owner or extra store.
  return ProjectPlan.build(
    source.copyWith(scenes: [scene]),
    editor.artworks,
    isCurrent: current,
  );
}
