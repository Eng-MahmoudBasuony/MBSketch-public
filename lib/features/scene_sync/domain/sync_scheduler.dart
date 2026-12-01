import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import 'sync_document.dart';

/// Pure scheduling policy. It produces one pen lane and never fabricates speech
/// timing. All windows are in scene time, after clip trims/placement are resolved.
class WhiteboardSyncPolicy {
  const WhiteboardSyncPolicy();
  static const minDrawingSeconds = .45;
  static const maxDrawingSeconds = 4.5;
  // A small perceptual lead gives the eye time to find the incoming drawing.
  // Only free timings use it; pinned starts and connector dependencies prevail.
  static const visualLeadSeconds = .25;
  static const drawingPace = .7;
  static const emphasisSeconds = .65;
  static const maxLateStartSeconds = .35;
  static const confidenceReviewThreshold = .6;

  SyncSchedule schedule({
    required Scene scene,
    required SpeechTranscript transcript,
    required List<ElementSpeechLink> links,
    required Map<String, double> drawingCosts,
    List<SyncCue> previous = const [],
    Set<String>? resyncIds,
    bool semanticOrder = false,
    bool preserveExisting = false,
    double minEntranceSeconds = 0,
  }) {
    final issues = <SyncIssue>[];
    final originals = scene.graphics
        .where(
          (g) =>
              g.sourceJson[graphicSyncKey] is! Map ||
              (g.sourceJson[graphicSyncKey] as Map)['generated'] != true,
        )
        .toList();
    final visible = originals.where((g) => g.visible).toList();
    final byId = {for (final g in visible) g.id: g};
    final linked = {for (final l in links) l.graphicId: l};
    if (visible.length > maxSyncElements ||
        byId.length != visible.length ||
        linked.length != links.length ||
        linked.keys.any((id) => !byId.containsKey(id))) {
      return SyncSchedule(const [], [
        const SyncIssue('Invalid scene synchronization plan.'),
      ]);
    }
    for (final g in visible) {
      final l = linked[g.id];
      if (l == null ||
          l.additionalEmphases.length > maxAdditionalSpeechEmphases ||
          l.additionalEmphases.any(
            (e) => !e.validFor(transcript.words.length),
          ) ||
          l.firstWord < 0 ||
          l.lastWord < l.firstWord ||
          l.lastWord >= transcript.words.length ||
          !l.confidence.isFinite ||
          l.confidence < 0 ||
          l.confidence > 1 ||
          l.dependencies.any((id) => !byId.containsKey(id) || id == g.id) ||
          l.region.length != 4 ||
          l.region.any((v) => !v.isFinite || v < 0 || v > 1) ||
          l.region[2] <= l.region[0] ||
          l.region[3] <= l.region[1] ||
          (l.emphasisWord != null &&
              (l.emphasisWord! < 0 ||
                  l.emphasisWord! >= transcript.words.length))) {
        issues.add(
          SyncIssue('Link this element to a spoken phrase.', cueId: g.id),
        );
      }
    }
    if (issues.any((i) => i.blocking)) return SyncSchedule(previous, issues);
    final originalStarts = <String, double>{};
    var originalCursor = 0.0;
    for (final g in scene.graphics.where((g) => g.visible)) {
      originalStarts[g.id] = originalCursor + g.delay;
      originalCursor += g.delay + math.max(minEntranceSeconds, g.duration);
    }
    final saved = {for (final c in previous) c.id: c};
    final order = [...visible];
    if (resyncIds != null && previous.isNotEmpty) {
      final ranks = {
        for (var i = 0; i < previous.length; i++)
          if (!previous[i].isEmphasis) previous[i].graphicId: i,
      };
      order.sort((a, b) => (ranks[a.id] ?? 0).compareTo(ranks[b.id] ?? 0));
    } else if (semanticOrder) {
      // Groups remain consecutive and keep their internal source order.
      final units = <List<Graphic>>[];
      final groups = <String, List<Graphic>>{};
      for (final g in order) {
        if (g.groupId == null) {
          units.add([g]);
        } else if (!groups.containsKey(g.groupId)) {
          groups[g.groupId!] = [g];
          units.add(groups[g.groupId]!);
        } else {
          groups[g.groupId!]!.add(g);
        }
      }
      int first(List<Graphic> unit) =>
          unit.map((g) => linked[g.id]!.firstWord).reduce(math.min);
      int rank(List<Graphic> unit) =>
          unit.every((g) => g.duration == 0 && originalStarts[g.id] == 0)
          ? -1
          : first(unit);
      units.sort((a, b) {
        final byStart = rank(a).compareTo(rank(b));
        if (byStart != 0) return byStart;
        // An earlier phrase deadline takes priority within the same mention.
        // Dependencies still determine the final stable topological order.
        int last(List<Graphic> unit) =>
            unit.map((g) => linked[g.id]!.lastWord).reduce(math.max);
        return last(a).compareTo(last(b));
      });
      // Stable topological order, including explicit and inferred connectors.
      final pending = [...units], arranged = <Graphic>[], done = <String>{};
      while (pending.isNotEmpty) {
        final index = pending.indexWhere((unit) {
          final own = unit.map((g) => g.id).toSet();
          return unit.every(
            (g) => _dependencies(
              g,
              linked[g.id]!,
            ).every((id) => done.contains(id) || own.contains(id)),
          );
        });
        if (index < 0) {
          return SyncSchedule(previous, [
            const SyncIssue('Connector dependencies cannot be scheduled.'),
          ]);
        }
        final unit = pending.removeAt(index);
        arranged.addAll(unit);
        done.addAll(unit.map((g) => g.id));
      }
      order
        ..clear()
        ..addAll(arranged);
    }
    final output = <SyncCue>[];
    final deferred = <SyncCue>[];
    final complete = <String, double>{};
    var cursor = 0.0;
    for (var i = 0; i < order.length; i++) {
      final g = order[i], link = linked[g.id]!;
      final old = saved[g.id];
      final outside = resyncIds != null && !resyncIds.contains(g.id);
      final alreadyPresent = g.duration == 0 && originalStarts[g.id] == 0;
      final fixedStart =
          alreadyPresent ||
          g.locked ||
          preserveExisting ||
          outside ||
          old?.pinStart == true;
      final fixedDuration =
          alreadyPresent ||
          g.locked ||
          preserveExisting ||
          outside ||
          old?.pinDuration == true;
      final phraseStart = transcript.words[link.firstWord].start;
      final phraseEnd = transcript.words[link.lastWord].end;
      var start = fixedStart
          ? old?.start ?? originalStarts[g.id]!
          : math.max(cursor, math.max(0.0, phraseStart - visualLeadSeconds));
      var duration = fixedDuration
          ? old?.duration ?? g.duration
          : ((drawingCosts[g.id] ?? g.duration) * drawingPace)
                .clamp(minDrawingSeconds, maxDrawingSeconds)
                .toDouble();
      final dependencies = _dependencies(g, link);
      for (final id in dependencies) {
        if (!complete.containsKey(id)) {
          issues.add(
            SyncIssue(
              'Draw the connector after both connected elements.',
              cueId: g.id,
            ),
          );
        } else if (start < complete[id]!) {
          if (fixedStart) {
            issues.add(
              SyncIssue(
                'A pinned time conflicts with its connected elements.',
                cueId: g.id,
              ),
            );
          } else {
            start = complete[id]!;
          }
        }
      }
      if (start < cursor - syncTimeTolerance) {
        issues.add(
          SyncIssue(
            'A pinned time overlaps another pen movement.',
            cueId: g.id,
          ),
        );
      }
      var boundary = phraseEnd;
      if (i + 1 < order.length) {
        final next = order[i + 1];
        final nextOld = saved[next.id];
        final nextFixed =
            next.locked ||
            preserveExisting ||
            (resyncIds != null && !resyncIds.contains(next.id)) ||
            nextOld?.pinStart == true;
        final nextStart = nextFixed
            ? nextOld?.start ?? originalStarts[next.id]!
            : transcript.words[linked[next.id]!.firstWord].start;
        boundary = math.min(
          boundary,
          nextStart > start
              ? nextStart
              : nextStart + (nextFixed ? 0 : maxLateStartSeconds),
        );
      }
      final room = math.max(0.0, boundary - start);
      final emphasisId = 'sync-emphasis:${g.id}';
      final oldMark = saved[emphasisId];
      final emphasis = oldMark?.pinEmphasis == true || outside
          ? oldMark?.emphasis ?? SyncEmphasis.none
          : link.emphasis;
      final markWord = link.emphasisWord ?? link.lastWord;
      final markTime = transcript.words[markWord].start;
      // Reserve an optional educational mark before fitting the reveal. Omit
      // the mark before making the content uncomfortably fast.
      var addMark = emphasis != SyncEmphasis.none;
      if (addMark &&
          markTime <= boundary &&
          !fixedDuration &&
          room - emphasisSeconds >= minDrawingSeconds &&
          markTime > start) {
        duration = math.min(
          duration,
          math.min(room - emphasisSeconds, markTime - start),
        );
      } else if (!fixedDuration) {
        duration = math.min(duration, room);
      }
      if (!fixedDuration && duration < minDrawingSeconds) {
        duration =
            minEntranceSeconds; // shared entrance policy, reported for review
        issues.add(
          SyncIssue(
            'Direct appearance proposed because drawing time is limited.',
            cueId: g.id,
            blocking: false,
          ),
        );
      }
      // Connectors cannot precede their endpoints. Their spoken phrase is the
      // legal window, rather than its first word before both endpoints exist.
      final latestStart = dependencies.isEmpty ? phraseStart : phraseEnd;
      if (!fixedStart && start > latestStart + maxLateStartSeconds) {
        issues.add(
          SyncIssue(
            'This element starts too late for its spoken phrase.',
            cueId: g.id,
          ),
        );
      }
      if (start + duration > phraseEnd + maxLateStartSeconds) {
        issues.add(
          SyncIssue('Drawing extends beyond its spoken phrase.', cueId: g.id),
        );
      }
      if (link.confidence < confidenceReviewThreshold) {
        issues.add(
          SyncIssue(
            'Review the speech-to-element link.',
            cueId: g.id,
            blocking: false,
          ),
        );
      }
      output.add(
        SyncCue(
          id: g.id,
          graphicId: g.id,
          start: start,
          duration: duration,
          firstWord: link.firstWord,
          lastWord: link.lastWord,
          reason: link.reason,
          confidence: link.confidence,
          pinStart: fixedStart && !outside || old?.pinStart == true,
          pinDuration: fixedDuration && !outside || old?.pinDuration == true,
        ),
      );
      complete[g.id] = start + duration;
      cursor = start + duration;
      if (addMark) {
        final pinnedMark = outside || oldMark?.pinStart == true;
        final markStart = pinnedMark
            ? oldMark?.start ?? math.max(cursor, markTime)
            : math.max(cursor, markTime);
        final markDuration = oldMark?.pinDuration == true || outside
            ? oldMark?.duration ?? emphasisSeconds
            : emphasisSeconds;
        final nextLimit = i + 1 == order.length
            ? transcript.end
            : (saved[order[i + 1].id]?.pinStart == true ||
                  (resyncIds != null && !resyncIds.contains(order[i + 1].id)))
            ? saved[order[i + 1].id]?.start ?? originalStarts[order[i + 1].id]!
            : transcript.words[linked[order[i + 1].id]!.firstWord].start;
        // A later teaching beat belongs in an idle gap after other reveals,
        // not in the target's initial drawing slot. It must never shift them.
        if (markStart > nextLimit + maxLateStartSeconds) {
          deferred.add(
            SyncCue(
              id: emphasisId,
              graphicId: g.id,
              start: markStart,
              duration: markDuration,
              firstWord: markWord,
              lastWord: markWord,
              reason: link.reason,
              confidence: link.confidence,
              emphasis: emphasis,
              region: oldMark?.pinEmphasis == true
                  ? oldMark!.region
                  : link.region,
              pinStart: pinnedMark,
              pinDuration: oldMark?.pinDuration == true || outside,
              pinEmphasis: oldMark?.pinEmphasis == true || outside,
            ),
          );
          continue;
        }
        if (markStart < cursor - syncTimeTolerance ||
            markStart + markDuration > nextLimit + maxLateStartSeconds ||
            markStart > markTime + maxLateStartSeconds) {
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
            addMark = false;
            issues.add(
              SyncIssue(
                'Optional emphasis omitted to preserve speech synchronization.',
                cueId: g.id,
                blocking: false,
              ),
            );
          }
        }
        if (addMark) {
          output.add(
            SyncCue(
              id: emphasisId,
              graphicId: g.id,
              start: markStart,
              duration: markDuration,
              firstWord: markWord,
              lastWord: markWord,
              reason: link.reason,
              confidence: link.confidence,
              emphasis: emphasis,
              region: oldMark?.pinEmphasis == true
                  ? oldMark!.region
                  : link.region,
              pinStart: oldMark?.pinStart ?? false,
              pinDuration: oldMark?.pinDuration ?? false,
              pinEmphasis: oldMark?.pinEmphasis ?? false,
            ),
          );
          cursor = markStart + markDuration;
        }
      }
    }
    // Extra points on a flattened graphic are independent educational beats.
    // They use idle gaps after reveals, sharing the same native pen lane.
    for (final g in order) {
      final link = linked[g.id]!;
      final outside = resyncIds != null && !resyncIds.contains(g.id);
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
                ? prior?.duration ?? emphasisSeconds
                : emphasisSeconds,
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
          (resyncIds != null && !resyncIds.contains(prior.graphicId))) {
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
          (!mark.pinStart && start > wordTime + maxLateStartSeconds) ||
          start + mark.duration > transcript.end + maxLateStartSeconds) {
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
    if (cursor > transcript.end + maxLateStartSeconds) {
      issues.add(const SyncIssue('The pen movements exceed the narration.'));
    }
    return SyncSchedule(output, issues);
  }

  List<String> _dependencies(Graphic g, ElementSpeechLink link) {
    return syncRevealDependencies(g, link);
  }
}
