part of 'sync_scheduler.dart';

extension _EmphasisPlacement on _SyncPlan {
  void _scheduleEmphases() {
    // Extra points on a flattened graphic are independent educational beats.
    // They use idle gaps after reveals, sharing the same native pen lane.
    for (final g in order) {
      final link = linked[g.id]!;
      final outside = _outsideSelection(g.id);
      for (final (index, accent) in link.additionalEmphases.indexed) {
        final id = 'sync-emphasis:${g.id}:${index + 1}';
        final prior = saved[id];
        final keepShape =
            outside ||
            prior?.pinEmphasis == true ||
            prior?.pinStart == true ||
            prior?.pinDuration == true;
        final word = keepShape ? prior?.firstWord ?? accent.word : accent.word;
        deferred.add(
          SyncCue(
            id: id,
            graphicId: g.id,
            start: outside || prior?.pinStart == true
                ? prior?.start ?? transcript.words[word].start
                : transcript.words[word].start,
            duration: outside || prior?.pinDuration == true
                ? prior?.duration ?? WhiteboardSyncPolicy.emphasisSeconds
                : WhiteboardSyncPolicy.emphasisSeconds,
            firstWord: word,
            lastWord: keepShape ? prior?.lastWord ?? word : word,
            reason: keepShape ? prior?.reason ?? accent.reason : accent.reason,
            confidence: link.confidence,
            emphasis: keepShape ? prior?.emphasis ?? accent.kind : accent.kind,
            region: keepShape ? prior?.region ?? accent.region : accent.region,
            pinStart: outside || prior?.pinStart == true,
            pinDuration: outside || prior?.pinDuration == true,
            pinEmphasis: outside || prior?.pinEmphasis == true,
          ),
        );
      }
    }
    final plannedIds = {
      ...output.map((c) => c.id),
      ...deferred.map((c) => c.id),
    };
    for (final prior in previous.where((c) => c.isEmphasis)) {
      if (!byId.containsKey(prior.graphicId) || plannedIds.contains(prior.id)) {
        continue;
      }
      if (prior.pinStart ||
          prior.pinDuration ||
          prior.pinEmphasis ||
          (_outsideSelection(prior.graphicId))) {
        deferred.add(prior);
      }
    }
    deferred.sort((a, b) => a.start.compareTo(b.start));
    for (final mark in deferred) {
      if (mark.emphasis == SyncEmphasis.none) {
        // Keep an explicitly disabled choice in metadata without occupying time.
        output.add(mark);
        continue;
      }
      final target = byId[mark.graphicId]!;
      var start = math.max(mark.start, complete[mark.graphicId]!);
      if (target.groupId != null) {
        for (final member in order.where((g) => g.groupId == target.groupId)) {
          start = math.max(start, complete[member.id]!);
        }
      }
      // Walk the prepared pen lane once per proposed accent, outside playback.
      for (final occupied in output) {
        if (occupied.isEmphasis && occupied.emphasis == SyncEmphasis.none) {
          continue;
        }
        if (start + mark.duration <= occupied.start + syncTimeTolerance) break;
        if (start < occupied.end - syncTimeTolerance) start = occupied.end;
      }
      final pinned = mark.pinStart || mark.pinDuration || mark.pinEmphasis;
      final wordTime = transcript.words[mark.firstWord].start;
      if ((mark.pinStart && (start - mark.start).abs() > syncTimeTolerance) ||
          (!mark.pinStart &&
              start > wordTime + WhiteboardSyncPolicy.maxLateStartSeconds) ||
          start + mark.duration >
              transcript.end + WhiteboardSyncPolicy.maxLateStartSeconds) {
        issues.add(
          SyncIssue(
            pinned ? 'A pinned emphasis conflicts with the available time.' : 'Optional emphasis omitted to preserve speech synchronization.',
            cueId: mark.id,
            blocking: pinned,
          ),
        );
        continue;
      }
      final index = output.indexWhere((c) => c.start >= start);
      output.insert(
        index < 0 ? output.length : index,
        mark.copyWith(start: start),
      );
    }
  }
}
