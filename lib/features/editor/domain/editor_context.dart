import '../../../core/document/domain/project.dart';

enum DocumentEditScope { project, scene, selection }

/// Captures document identity and editing scope without copying artwork bytes.
/// Epoch and revision distinguish reloads and intervening edits from selection.
class EditorContext {
  EditorContext({
    required this.project,
    required this.epoch,
    required this.revision,
    required this.sceneId,
    required Set<String> selection,
  }) : selection = Set.unmodifiable(selection);

  final DoodleProject project;
  final int epoch, revision;
  final String sceneId;
  final Set<String> selection;
}
