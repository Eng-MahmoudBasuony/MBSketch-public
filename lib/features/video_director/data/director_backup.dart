import '../../../core/document/domain/project.dart';

export 'director_backup_stub.dart'
    if (dart.library.io) 'director_backup_io.dart';

/// A separate original, never the user's save path or autosave recovery file.
abstract interface class DirectorBackupStore {
  Future<String> write(DoodleProject project);
}
