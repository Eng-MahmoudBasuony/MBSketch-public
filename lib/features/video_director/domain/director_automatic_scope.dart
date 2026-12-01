import '../../../core/document/domain/project.dart';

/// Only truly empty holds may extend an all-narration selection at its edges.
/// Silent artwork/camera scenes inside the selected range are replaced as part
/// of explicit automatic reflow, but are never classified as empty gaps.
bool _emptyGap(Scene scene) =>
    scene.graphics.isEmpty && scene.cameras.isEmpty && scene.audioClips.isEmpty;

class DirectorAutomaticScope {
  DirectorAutomaticScope(DoodleProject project, Set<String> selected) {
    final indices = [
      for (var i = 0; i < project.scenes.length; i++)
        if (selected.contains(project.scenes[i].id)) i,
    ];
    if (selected.isEmpty || indices.length != selected.length) {
      throw const FormatException(
        'Project audio changed. Choose the project audio again.',
      );
    }
    var start = indices.first, end = indices.last;
    for (var i = start; i <= end; i++) {
      if (!selected.contains(project.scenes[i].id) &&
          project.scenes[i].audioClips.isNotEmpty) {
        throw const FormatException(
          'Automatic direction cannot replace unselected audio. Select the narration scenes in this range or choose a smaller range.',
        );
      }
      if (project.scenes[i].graphics.any((g) => g.locked || !g.visible)) {
        throw const FormatException(
          'Selected scenes contain locked or hidden drawings. Unlock or show them before replacing the drawings.',
        );
      }
    }
    final allNarrationSelected = project.scenes
        .where((s) => s.audioClips.any((c) => c.clip.volume > 0))
        .every((s) => selected.contains(s.id));
    if (allNarrationSelected) {
      while (start > 0 && _emptyGap(project.scenes[start - 1])) {
        start--;
      }
      while (end + 1 < project.scenes.length &&
          _emptyGap(project.scenes[end + 1])) {
        end++;
      }
    }
    first = start;
    last = end;
    removedEmptySceneIds = List.unmodifiable([
      for (var i = start; i <= end; i++)
        if (!selected.contains(project.scenes[i].id) &&
            _emptyGap(project.scenes[i]))
          project.scenes[i].id,
    ]);
    replacedSilentSceneIds = List.unmodifiable([
      for (var i = start; i <= end; i++)
        if (!selected.contains(project.scenes[i].id) &&
            !_emptyGap(project.scenes[i]))
          project.scenes[i].id,
    ]);
  }
  late final int first, last;
  late final List<String> removedEmptySceneIds;
  late final List<String> replacedSilentSceneIds;
}
