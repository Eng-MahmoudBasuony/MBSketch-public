import '../../core/document/domain/project.dart';
import '../../features/project_files/data/project_file.dart';
import '../../features/project_files/data/project_preview_revision.dart';
import '../../features/project_files/data/project_store.dart';

/// Each preview opens its own store so it cannot replace the editor's save path.
final class RecentProjectFiles {
  const RecentProjectFiles();

  Future<DoodleProject> preview(DoodleProject project) =>
      ProjectStore().openRecent(project);

  Future<String> revision(String? path) => projectPreviewRevision(path);

  bool get canReveal => canRevealProjectFile;
  Future<void> reveal(String path) => revealProjectFile(path);
}
