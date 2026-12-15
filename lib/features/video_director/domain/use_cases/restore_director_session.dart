import '../contracts/director_repository.dart';
import '../contracts/director_tools.dart';
import '../director_session.dart';
import 'director_spend_operation.dart';

/// Read the conversation without changing the host. The caller publishes the
/// profile and restored state together after its final ownership check.
Future<({DirectorSession? session, bool speechReady})?> restoreDirectorSession({
  required String projectId,
  required DirectorRepository repository,
  required DirectorTools tools,
  required DirectorSpendOperation? spending,
  required bool Function() active,
}) async {
  await spending?.load();
  if (!active()) return null;
  final session = await repository.read(projectId);
  if (!active()) return null;
  if (session != null && session.projectId != projectId) {
    throw const FormatException('Wrong conversation');
  }
  final ready = switch (tools) {
    DirectorRecordingTools recording => await recording.speechReady(),
    _ => false,
  };
  if (!active()) return null;
  return (session: session, speechReady: ready);
}
