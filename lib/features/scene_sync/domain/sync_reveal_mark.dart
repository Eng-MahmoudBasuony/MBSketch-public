part of 'sync_scheduler.dart';

/// The first emphasis may fit immediately after its drawing. Later beats
/// compete for idle time only after every reveal has been scheduled.
extension _RevealMark on _SyncPlan {
  double _nextMarkLimit(int index) {
    if (index + 1 == order.length) return transcript.end;
    final next = order[index + 1];
    final prior = saved[next.id];
    if (prior?.pinStart == true || _outsideSelection(next.id)) {
      return prior?.start ?? originalStarts[next.id]!;
    }
    return transcript.words[linked[next.id]!.firstWord].start;
  }

  double _placeMark(int index, double cursor, SyncEmphasis emphasis) {
    final g = order[index];
    final link = linked[g.id]!;
    final outside = _outsideSelection(g.id);
    final emphasisId = 'sync-emphasis:${g.id}';
    final oldMark = saved[emphasisId];
    final markWord = link.emphasisWord ?? link.lastWord;
    final markTime = transcript.words[markWord].start;
    final pinnedMark = outside || oldMark?.pinStart == true;
    final markStart = pinnedMark
        ? oldMark?.start ?? math.max(cursor, markTime)
        : math.max(cursor, markTime);
    final markDuration = oldMark?.pinDuration == true || outside
        ? oldMark?.duration ?? WhiteboardSyncPolicy.emphasisSeconds
        : WhiteboardSyncPolicy.emphasisSeconds;

    final nextLimit = _nextMarkLimit(index);
    final later =
        markStart > nextLimit + WhiteboardSyncPolicy.maxLateStartSeconds;
    final keepPins = later && outside;
    final mark = SyncCue(
      id: emphasisId,
      graphicId: g.id,
      start: markStart,
      duration: markDuration,
      firstWord: markWord,
      lastWord: markWord,
      reason: link.reason,
      confidence: link.confidence,
      emphasis: emphasis,
      region: oldMark?.pinEmphasis == true ? oldMark!.region : link.region,
      pinStart: keepPins || oldMark?.pinStart == true,
      pinDuration: keepPins || oldMark?.pinDuration == true,
      pinEmphasis: keepPins || oldMark?.pinEmphasis == true,
    );
    if (later) {
      deferred.add(mark);
      return cursor;
    }
    if (markStart < cursor - syncTimeTolerance ||
        markStart + markDuration >
            nextLimit + WhiteboardSyncPolicy.maxLateStartSeconds ||
        markStart > markTime + WhiteboardSyncPolicy.maxLateStartSeconds) {
      if (oldMark?.pinStart == true ||
          oldMark?.pinDuration == true ||
          oldMark?.pinEmphasis == true ||
          outside) {
        issues.add(
          SyncIssue(
            'A pinned emphasis conflicts with the available time.',
            cueId: emphasisId,
          ),
        );
      } else {
        issues.add(
          SyncIssue(
            'Optional emphasis omitted to preserve speech synchronization.',
            cueId: g.id,
            blocking: false,
          ),
        );

        return cursor;
      }
    }
    output.add(mark);
    return mark.end;
  }
}
