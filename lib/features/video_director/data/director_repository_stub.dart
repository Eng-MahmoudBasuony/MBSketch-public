import '../domain/contracts/director_repository.dart';
import '../domain/director_session.dart';

Future<DirectorRepository> createDirectorRepository() async => _SessionMemory();

class _SessionMemory implements DirectorRepository {
  final _sessions = <String, DirectorSession>{};
  @override
  Future<DirectorSession?> read(String projectId) async => _sessions[projectId];
  @override
  Future<void> write(DirectorSession session) async {
    _sessions[session.projectId] = session;
  }
}
