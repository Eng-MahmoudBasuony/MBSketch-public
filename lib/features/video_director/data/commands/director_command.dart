part of '../project_director_tools.dart';

/// One invocation captures the original document and version. Mutations still
/// pass through the host's guarded commit or the existing drawing-order path.
final class _DirectorCommand {
  _DirectorCommand(
    this.tools,
    this.args,
    this.version,
    this.active,
    this.progress,
  ) : source = tools.editor.state.project;
  final ProjectDirectorTools tools;
  final DoodleProject source;
  final Map<String, dynamic> args;
  final Object version;
  final bool Function() active;
  final void Function(String) progress;

  bool isActiveVersion() => active() && tools.isCurrent(version);
  Future<bool> _commit(
    DoodleProject next, {
    int? sceneIndex,
    ProjectPlan? preserveTimeline,
    Map<String, double> sceneDurations = const {},
  }) async {
    if (!isActiveVersion()) return false;
    final editor = tools.editor;
    final version = this.version;
    if (identical(next, editor.state.project)) return true;
    next = embedSceneDesignProfiles(next, next.scenes);
    if (version is! EditorContext) return false;
    final proposal = await PrepareDocumentEdit(editor)(
      source: version,
      candidate: next,
      sceneIndex: sceneIndex,
      isCurrent: isActiveVersion,
    );
    if (proposal == null) return false;
    final plan = proposal.plan!;
    if (plan.segments.any(
      (s) =>
          sceneDurations.containsKey(s.plan.scene.id) &&
          (s.plan.duration - sceneDurations[s.plan.scene.id]!).abs() >
              syncTimeTolerance,
    )) {
      throw const FormatException('Recording boundaries need review');
    }
    if (preserveTimeline != null &&
        (plan.segments.length != preserveTimeline.segments.length ||
            plan.segments.indexed.any((entry) {
              final before = preserveTimeline.segments[entry.$1],
                  after = entry.$2;
              return before.plan.scene.id != after.plan.scene.id ||
                  (before.contentStart - after.contentStart).abs() >
                      syncTimeTolerance ||
                  (before.end - after.end).abs() > syncTimeTolerance;
            }))) {
      throw const FormatException(
        'Generated drawings would change the project timing. No scenes were changed.',
      );
    }
    final committed = CommitDocumentEdit(editor)(
      proposal,
      isCurrent: isActiveVersion,
    );
    if (committed) tools._preparedPlan = plan;
    return committed;
  }
}
