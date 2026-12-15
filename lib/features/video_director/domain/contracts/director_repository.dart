import '../director_session.dart';

abstract interface class DirectorRepository {
  Future<DirectorSession?> read(String projectId);
  Future<void> write(DirectorSession session);
}
