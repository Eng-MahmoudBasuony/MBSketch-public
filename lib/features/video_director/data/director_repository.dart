import '../domain/director_session.dart';
export 'director_repository_stub.dart'
    if (dart.library.io) 'director_repository_io.dart';

abstract interface class DirectorRepository {
  Future<DirectorSession?> read(String projectId);
  Future<void> write(DirectorSession session);
}
