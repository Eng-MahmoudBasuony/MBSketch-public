import '../../../../core/document/domain/project.dart';

/// A separate original, never the user's save path or autosave recovery file.
abstract interface class DirectorBackupStore {
  Future<String> write(DoodleProject project);
}
