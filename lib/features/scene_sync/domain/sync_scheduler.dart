import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import 'sync_document.dart';

part 'sync_emphasis_schedule.dart';
part 'sync_reveal_order.dart';
part 'sync_reveal_mark.dart';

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
    return _SyncPlan(
      scene: scene,
      transcript: transcript,
      links: links,
      drawingCosts: drawingCosts,
      previous: previous,
      resyncIds: resyncIds,
      semanticOrder: semanticOrder,
      preserveExisting: preserveExisting,
      minEntranceSeconds: minEntranceSeconds,
    ).build();
  }
}

/// Per-call scratch data. A policy can be reused across scenes and retries
/// without keeping a previous scene's timings, errors or deferred marks.
final class _SyncPlan {
  _SyncPlan({
    required this.scene,
    required this.transcript,
    required this.links,
    required this.drawingCosts,
    required this.previous,
    required this.resyncIds,
    required this.semanticOrder,
    required this.preserveExisting,
    required this.minEntranceSeconds,
  });
  final Scene scene;
  final SpeechTranscript transcript;
  final List<ElementSpeechLink> links;
  final Map<String, double> drawingCosts;
  final List<SyncCue> previous;
  final Set<String>? resyncIds;
  final bool semanticOrder;
  final bool preserveExisting;
  final double minEntranceSeconds;
  final issues = <SyncIssue>[];
  late final originals = scene.graphics
      .where(
        (g) =>
            g.sourceJson[graphicSyncKey] is! Map ||
            (g.sourceJson[graphicSyncKey] as Map)['generated'] != true,
      )
      .toList();
  late final visible = originals.where((g) => g.visible).toList();
  late final byId = {for (final g in visible) g.id: g};
  late final linked = {for (final l in links) l.graphicId: l};
  late final saved = {for (final c in previous) c.id: c};
  late final order = [...visible];
  final originalStarts = <String, double>{};
  final output = <SyncCue>[];
  final deferred = <SyncCue>[];
  final complete = <String, double>{};

  bool _outsideSelection(String id) => resyncIds?.contains(id) == false;

  SyncSchedule build() {
    final failure = _validateLinks();
    if (failure != null) return failure;
    if (!_orderReveals()) {
      return SyncSchedule(previous, [
        const SyncIssue('Connector dependencies cannot be scheduled.'),
      ]);
    }
    final cursor = _placeReveals();
    _scheduleEmphases();
    if (cursor > transcript.end + WhiteboardSyncPolicy.maxLateStartSeconds) {
      issues.add(const SyncIssue('The pen movements exceed the narration.'));
    }
    return SyncSchedule(output, issues);
  }

  SyncSchedule? _validateLinks() {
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
    return null;
  }

  double _placeReveals() {
    var cursor = 0.0;
    for (var i = 0; i < order.length; i++) {
      final g = order[i], link = linked[g.id]!;
      final old = saved[g.id];
      final outside = _outsideSelection(g.id);
      final alreadyPresent = g.duration == 0 && originalStarts[g.id] == 0;
      final fixed = alreadyPresent || g.locked || preserveExisting || outside;
      final fixedStart = fixed || old?.pinStart == true;
      final fixedDuration = fixed || old?.pinDuration == true;
      final phraseStart = transcript.words[link.firstWord].start;
      final phraseEnd = transcript.words[link.lastWord].end;
      var start = fixedStart
          ? old?.start ?? originalStarts[g.id]!
          : math.max(
              cursor,
              math.max(
                0.0,
                phraseStart - WhiteboardSyncPolicy.visualLeadSeconds,
              ),
            );
      var duration = fixedDuration
          ? old?.duration ?? g.duration
          : ((drawingCosts[g.id] ?? g.duration) *
                    WhiteboardSyncPolicy.drawingPace)
                .clamp(
                  WhiteboardSyncPolicy.minDrawingSeconds,
                  WhiteboardSyncPolicy.maxDrawingSeconds,
                )
                .toDouble();
      final dependencies = syncRevealDependencies(g, link);

      start = _afterDependencies(g, dependencies, start, fixedStart);
      if (start < cursor - syncTimeTolerance) {
        issues.add(
          SyncIssue(
            'A pinned time overlaps another pen movement.',
            cueId: g.id,
          ),
        );
      }
      final boundary = _boundary(i, phraseEnd, start);
      final emphasisId = 'sync-emphasis:${g.id}';
      final oldMark = saved[emphasisId];
      final emphasis = oldMark?.pinEmphasis == true || outside
          ? oldMark?.emphasis ?? SyncEmphasis.none
          : link.emphasis;
      final addMark = emphasis != SyncEmphasis.none;
      if (!fixedDuration) {
        duration = _fitDuration(
          g: g,
          start: start,
          duration: duration,
          boundary: boundary,
          addMark: addMark,
          markTime: transcript.words[link.emphasisWord ?? link.lastWord].start,
        );
      }
      // Connectors cannot precede their endpoints. Their spoken phrase is the
      // legal window, rather than its first word before both endpoints exist.
      final latestStart = dependencies.isEmpty ? phraseStart : phraseEnd;
      if (!fixedStart &&
          start > latestStart + WhiteboardSyncPolicy.maxLateStartSeconds) {
        issues.add(
          SyncIssue(
            'This element starts too late for its spoken phrase.',
            cueId: g.id,
          ),
        );
      }
      if (start + duration >
          phraseEnd + WhiteboardSyncPolicy.maxLateStartSeconds) {
        issues.add(
          SyncIssue('Drawing extends beyond its spoken phrase.', cueId: g.id),
        );
      }
      if (link.confidence < WhiteboardSyncPolicy.confidenceReviewThreshold) {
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

      if (addMark) cursor = _placeMark(i, cursor, emphasis);
    }
    return cursor;
  }

  double _afterDependencies(
    Graphic g,
    List<String> dependencies,
    double start,
    bool fixedStart,
  ) {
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

    return start;
  }

  double _boundary(int i, double phraseEnd, double start) {
    var boundary = phraseEnd;
    if (i + 1 < order.length) {
      final next = order[i + 1];
      final nextOld = saved[next.id];
      final nextFixed =
          next.locked ||
          preserveExisting ||
          _outsideSelection(next.id) ||
          nextOld?.pinStart == true;
      final nextStart = nextFixed
          ? nextOld?.start ?? originalStarts[next.id]!
          : transcript.words[linked[next.id]!.firstWord].start;
      boundary = math.min(
        boundary,
        nextStart > start
            ? nextStart
            : nextStart +
                  (nextFixed ? 0 : WhiteboardSyncPolicy.maxLateStartSeconds),
      );
    }

    return boundary;
  }

  double _fitDuration({
    required Graphic g,
    required double start,
    required double duration,
    required double boundary,
    required bool addMark,
    required double markTime,
  }) {
    final room = math.max(0.0, boundary - start);
    // Reserve an optional educational mark before fitting the reveal. Omit
    // the mark before making the content uncomfortably fast.
    if (addMark &&
        markTime <= boundary &&
        room - WhiteboardSyncPolicy.emphasisSeconds >=
            WhiteboardSyncPolicy.minDrawingSeconds &&
        markTime > start) {
      duration = math.min(
        duration,
        math.min(room - WhiteboardSyncPolicy.emphasisSeconds, markTime - start),
      );
    } else {
      duration = math.min(duration, room);
    }
    if (duration < WhiteboardSyncPolicy.minDrawingSeconds) {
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

    return duration;
  }
}
