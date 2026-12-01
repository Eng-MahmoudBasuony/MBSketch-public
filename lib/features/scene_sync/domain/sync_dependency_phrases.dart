import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import 'sync_document.dart';
import 'sync_scheduler.dart';

/// A zero-drawing-time lower bound, not another scheduler. It only rejects a
/// dependency that cannot appear within its dependent's phrase even before any
/// pen cost is charged. The shared scheduler still owns all final timings.
List<Map<String, Object>> dependencyPhraseConflicts(
  Scene scene,
  SpeechTranscript transcript,
  List<ElementSpeechLink> links,
) {
  final byId = {
    for (final g in scene.graphics.where((g) => g.visible)) g.id: g,
  };
  final linked = {for (final l in links) l.graphicId: l};
  // Semantic scheduling retains a group's source order. That order imposes
  // a real zero-cost lower bound even when no explicit connector is involved.
  final previousMember = <String, String>{}, lastInGroup = <String, String>{};
  for (final g in byId.values) {
    final group = g.groupId;
    if (group == null) continue;
    final previous = lastInGroup[group];
    if (previous != null) previousMember[g.id] = previous;
    lastInGroup[group] = g.id;
  }
  final fixed = <String, double>{};
  var cursor = 0.0;
  for (final g in byId.values) {
    final start = cursor + g.delay;
    if (g.locked || (g.duration == 0 && start == 0)) fixed[g.id] = start;
    cursor = start + g.duration;
  }
  final ready = <String, double>{}, visiting = <String>{};
  double earliest(String id) {
    if (ready.containsKey(id)) return ready[id]!;
    if (!visiting.add(id) || !byId.containsKey(id) || !linked.containsKey(id)) {
      throw const FormatException(
        'Connector dependencies cannot be scheduled.',
      );
    }
    final link = linked[id]!;
    var value =
        fixed[id] ??
        math.max(
          0.0,
          transcript.words[link.firstWord].start -
              WhiteboardSyncPolicy.visualLeadSeconds,
        );
    for (final dep in syncRevealDependencies(byId[id]!, link)) {
      value = math.max(value, earliest(dep));
    }
    final previous = previousMember[id];
    if (previous != null) value = math.max(value, earliest(previous));
    visiting.remove(id);
    return ready[id] = value;
  }

  return [
    for (final link in links)
      if (earliest(link.graphicId) >
          (previousMember.containsKey(link.graphicId) &&
                      syncRevealDependencies(
                        byId[link.graphicId]!,
                        link,
                      ).isEmpty
                  ? transcript.words[link.firstWord].start
                  : transcript.words[link.lastWord].end) +
              WhiteboardSyncPolicy.maxLateStartSeconds)
        {
          'graphicId': link.graphicId,
          'code': previousMember.containsKey(link.graphicId)
              ? 'group_order_outside_reveal_phrase'
              : 'dependency_outside_reveal_phrase',
          if (previousMember.containsKey(link.graphicId))
            'previousGroupMember': previousMember[link.graphicId]!,
          'firstWord': link.firstWord,
          'lastWord': link.lastWord,
          'earliestStartLowerBound': ready[link.graphicId]!,
          'phraseEnd': transcript.words[link.lastWord].end,
          'dependencies': syncRevealDependencies(byId[link.graphicId]!, link),
        },
  ];
}

/// A reveal repair cannot remove dependencies or repurpose already proposed
/// emphasis. It changes only indexed phrase evidence, never document content.
List<ElementSpeechLink> reviewDependencyPhrases(
  List<ElementSpeechLink> baseline,
  List<ElementSpeechLink> reviewed,
) {
  final byId = {for (final l in reviewed) l.graphicId: l};
  if (byId.length != baseline.length ||
      reviewed.length != baseline.length ||
      baseline.any((l) => !byId.containsKey(l.graphicId))) {
    throw const FormatException('Invalid scene synchronization plan.');
  }
  return [
    for (final original in baseline)
      ElementSpeechLink(
        graphicId: original.graphicId,
        firstWord: byId[original.graphicId]!.firstWord,
        lastWord: byId[original.graphicId]!.lastWord,
        confidence: byId[original.graphicId]!.confidence,
        reason: byId[original.graphicId]!.reason,
        dependencies: original.dependencies,
        emphasis: original.emphasis,
        emphasisWord: original.emphasisWord,
        region: original.region,
        additionalEmphases: original.additionalEmphases,
      ),
  ];
}

bool hasProtectedSpeechTiming(Scene scene) => scene.graphics.any((g) {
  if (g.locked) return true;
  final sync = g.sourceJson[graphicSyncKey];
  final cue = sync is Map ? sync['cue'] : null;
  return cue is Map &&
      (cue['pinStart'] == true ||
          cue['pinDuration'] == true ||
          cue['pinEmphasis'] == true);
});
