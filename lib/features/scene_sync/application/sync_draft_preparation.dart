import 'dart:ui';

import '../../../core/document/domain/project.dart';
import '../domain/sync_document.dart';
import '../domain/sync_emphasis_options.dart';
import '../domain/sync_clearance.dart';

/// Validates the shared one-pen lane and prepares conservative mark geometry.
/// This is called only when a draft changes, never by a playback frame.
PreparedSyncGeometry prepareSyncGeometry(
  Scene scene,
  ProjectSettings settings,
  List<ElementSpeechLink> links,
  SyncSchedule schedule, {
  SyncInkClearance? inkClearance,
}) {
  final issues = [...schedule.issues];
  final omitted = <String>{};
  final generated = <String, Graphic>{};
  final adapted = <String, SyncCue>{};
  final byId = {for (final g in scene.graphics) g.id: g};
  var sourceCursor = 0.0;
  for (final g in scene.graphics.where((g) => g.visible)) {
    final start = sourceCursor + g.delay;
    sourceCursor =
        start +
        (settings.entrance == Entrance.handDrawn
            ? g.duration
            : g.duration.clamp(.1, double.infinity));
    final provenance = g.sourceJson[graphicSyncKey];
    if (!g.locked || provenance is! Map || provenance['generated'] != true) {
      continue;
    }
    final cue = schedule.cues.where((c) => c.id == g.id).firstOrNull;
    final previous = provenance['cue'] is Map ? provenance['cue'] as Map : null;
    if (cue == null ||
        cue.emphasis.name != previous?['emphasis'] ||
        (cue.start - start).abs() > syncTimeTolerance ||
        (cue.duration - g.duration).abs() > syncTimeTolerance) {
      issues.add(
        SyncIssue(
          'A locked element must keep its timing and appearance.',
          cueId: g.id,
        ),
      );
    }
  }
  final targets = <String, List<SyncCue>>{};
  for (final c in schedule.cues.where(
    (c) => c.isEmphasis && c.emphasis != SyncEmphasis.none,
  )) {
    final priorPoints = targets[c.graphicId] ?? const <SyncCue>[];
    Rect region(SyncCue cue) => Rect.fromLTRB(
      cue.region[0],
      cue.region[1],
      cue.region[2],
      cue.region[3],
    );
    final area = region(c);
    if (priorPoints.any((p) {
      final other = region(p), overlap = area.intersect(other);
      if (overlap.isEmpty) return false;
      final smaller = area.width * area.height < other.width * other.height
          ? area.width * area.height
          : other.width * other.height;
      return overlap.width * overlap.height > smaller * .5;
    })) {
      final pinned = c.pinStart || c.pinDuration || c.pinEmphasis;
      if (!pinned) omitted.add(c.id);
      issues.add(
        SyncIssue(
          'Only one emphasis is allowed for this point.',
          cueId: c.id,
          blocking: pinned,
        ),
      );
      continue;
    }
    final target = byId[c.graphicId];
    if (target == null) {
      issues.add(SyncIssue('Invalid scene synchronization plan.', cueId: c.id));
      continue;
    }
    final reveal = schedule.cues.where((v) => v.id == c.graphicId).firstOrNull;
    if (reveal == null || c.start < reveal.end - syncTimeTolerance) {
      issues.add(
        SyncIssue('Emphasis must follow the completed target.', cueId: c.id),
      );
    }
    final existing = byId[c.id];
    final provenance = existing?.sourceJson[graphicSyncKey];
    final previous = provenance is Map && provenance['cue'] is Map
        ? provenance['cue'] as Map
        : null;
    final preserve =
        provenance is Map &&
        (provenance['manualOverride'] == true ||
            c.pinStart ||
            c.pinDuration ||
            c.pinEmphasis) &&
        previous?['emphasis'] == c.emphasis.name;
    final proposal = preserve
        ? null
        : safeSyncAccent(
            scene,
            settings,
            target,
            c,
            inkClearance,
            activeAccents: generated.values.toList(),
          );
    final g = preserve ? existing : proposal?.graphic;
    if (proposal?.adjusted == true) {
      adapted[c.id] = proposal!.cue;
      issues.add(
        SyncIssue(
          'A safer pen shape was chosen to avoid nearby artwork.',
          cueId: c.id,
          blocking: false,
        ),
      );
    }
    if (g == null) {
      final pinned = c.pinStart || c.pinDuration || c.pinEmphasis;
      if (!pinned) omitted.add(c.id);
      issues.add(
        SyncIssue(
          pinned
              ? 'An emphasis overlaps nearby artwork.'
              : 'Optional emphasis omitted because it overlaps artwork.',
          cueId: c.id,
          blocking: pinned,
        ),
      );
    } else {
      generated[c.id] = g;
      (targets[c.graphicId] ??= []).add(c);
    }
  }
  final resolvedCues = [
    for (final c in schedule.cues)
      omitted.contains(c.id)
          ? c.copyWith(emphasis: SyncEmphasis.none)
          : adapted[c.id] ?? c,
  ];
  final activeCues = resolvedCues
      .where((c) => !c.isEmphasis || c.emphasis != SyncEmphasis.none)
      .toList();
  var cursor = 0.0;
  final done = <String, double>{};
  for (final c in activeCues) {
    if (!c.start.isFinite ||
        !c.duration.isFinite ||
        c.start < cursor - syncTimeTolerance ||
        c.duration < 0) {
      issues.add(
        SyncIssue('A pinned time overlaps another pen movement.', cueId: c.id),
      );
    }
    if (!c.isEmphasis) {
      final link = links.where((l) => l.graphicId == c.graphicId).firstOrNull;
      for (final id in link?.dependencies ?? const <String>[]) {
        if (!done.containsKey(id) || c.start < done[id]! - syncTimeTolerance) {
          issues.add(
            SyncIssue(
              'Draw the connector after both connected elements.',
              cueId: c.id,
            ),
          );
        }
      }
      done[c.id] = c.end;
    }
    cursor = c.end;
  }
  final resolved = SyncSchedule(resolvedCues, issues);
  return PreparedSyncGeometry(resolved, generated);
}

class PreparedSyncGeometry {
  PreparedSyncGeometry(this.schedule, Map<String, Graphic> graphics)
    : graphics = Map.unmodifiable(graphics);
  final SyncSchedule schedule;
  final Map<String, Graphic> graphics;
}
