import '../../core/document/domain/project.dart';
import '../../features/project_files/data/project_file.dart';
import '../../features/project_files/data/project_preview_revision.dart';
import '../../features/project_files/data/project_store.dart';

/// Preview only consumes the document, never its save destination.
final class RecentProjectFiles {
  const RecentProjectFiles();

  Future<DoodleProject> preview(DoodleProject project) async =>
      (await ProjectStore().openRecent(project)).project;

  Future<String> revision(String? path) => projectPreviewRevision(path);

  bool get canReveal => canRevealProjectFile;
  Future<void> reveal(String path) => revealProjectFile(path);
}
