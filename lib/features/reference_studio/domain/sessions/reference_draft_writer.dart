import '../reference_document.dart';

/// One ordered queue per project session. A failed write reaches its caller
/// but does not poison subsequent saves or a pending clear.
final class ReferenceDraftWriter {
  ReferenceDraftWriter(this.repository, this.projectId);

  final ReferenceRepository repository;
  final String projectId;
  Future<void> _tail = Future.value();

  Future<void> get drained => _tail;

  Future<void> save(
    ReferenceDocument document, {
    required bool Function() active,
    required void Function(ReferenceDocument) onSaved,
  }) {
    if (!active()) return Future.value();
    final write = _tail.then((_) async {
      if (!active()) return;
      await repository.write(projectId, document);
      if (active()) onSaved(document);
    });
    _tail = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }
}
