import '../../../core/document/domain/project.dart';
import 'sync_document.dart';

/// Recover the originally requested kind only for editable, overlapping cues.
({Set<String> rejected, List<SyncCue> feedback}) syncEmphasisFeedback(
  Scene sourceScene,
  List<ElementSpeechLink> links,
  SyncSchedule schedule,
) {
  final rejected = schedule.issues
      .where(
        (issue) =>
            issue.message ==
            'Optional emphasis omitted because it overlaps artwork.',
      )
      .map((issue) => issue.cueId)
      .whereType<String>()
      .toSet();
  final feedback = <SyncCue>[];
  for (final cue in schedule.cues.where((c) => rejected.contains(c.id))) {
    if (cue.pinStart || cue.pinDuration || cue.pinEmphasis) continue;
    final target = sourceScene.graphics
        .where((g) => g.id == cue.graphicId)
        .firstOrNull;
    if (target == null || target.locked) continue;
    final link = links.firstWhere((l) => l.graphicId == cue.graphicId);
    final rootId = 'sync-emphasis:${cue.graphicId}';
    if (cue.id != rootId && !cue.id.startsWith('$rootId:')) continue;
    final extraIndex = cue.id == rootId
        ? null
        : int.tryParse(cue.id.substring(rootId.length + 1));
    if (cue.id != rootId &&
        (extraIndex == null ||
            extraIndex < 1 ||
            extraIndex > link.additionalEmphases.length)) {
      continue;
    }
    final kind = extraIndex == null
        ? link.emphasis
        : link.additionalEmphases[extraIndex - 1].kind;
    feedback.add(cue.copyWith(emphasis: kind));
  }

  return (rejected: rejected, feedback: feedback);
}
