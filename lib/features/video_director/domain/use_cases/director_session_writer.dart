import '../contracts/director_repository.dart';
import '../director_session.dart';

/// Serialize conversation and profile changes. Only the caller of a failed
/// write receives its error, so a later retry can still reach the repository.
final class DirectorSessionWriter {
  DirectorSessionWriter(this.repository);

  final DirectorRepository repository;
  Future<void> _tail = Future.value();

  Future<void> save(DirectorSession session) {
    final write = _tail.then((_) => repository.write(session));
    _tail = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }
}
