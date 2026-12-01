import 'director_backup.dart';
import '../../../core/document/domain/project.dart';

Future<DirectorBackupStore> createDirectorBackupStore() async => _Unavailable();

class _Unavailable implements DirectorBackupStore {
  @override
  Future<String> write(DoodleProject project) async =>
      throw UnsupportedError('Automatic project backup is unavailable.');
}
