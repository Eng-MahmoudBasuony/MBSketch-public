part of 'sync_document.dart';

/// Existing projects have no timing provenance. Only explicit pins and locked
/// graphics are anchors; the UI offers preserving all current timings separately.
List<SyncCue> existingSyncCues(Scene scene) {
  final raw = scene.sourceJson[sceneSyncKey];
  if (raw is! Map ||
      raw['version'] != syncFormatVersion ||
      raw['cues'] is! List) {
    return const [];
  }
  try {
    final byId = {for (final g in scene.graphics) g.id: g};
    var cursor = 0.0;
    final starts = <String, double>{};
    for (final g in scene.graphics.where((g) => g.visible)) {
      starts[g.id] = cursor + g.delay;
      cursor += g.delay + g.duration;
    }
    final currentOrder = {
      for (final entry in scene.graphics.indexed) entry.$2.id: entry.$1,
    };
    final result = (raw['cues'] as List)
        .map((v) {
          final cue = SyncCue.fromJson(Map<String, dynamic>.from(v));
          final g = byId[cue.id];
          final metadata = g?.sourceJson[graphicSyncKey];
          final current = metadata is Map && metadata['cue'] is Map
              ? SyncCue.fromJson(
                  Map<String, dynamic>.from(metadata['cue'] as Map),
                )
              : cue;
          if (g == null && current.isEmphasis) {
            return current.copyWith(
              emphasis: SyncEmphasis.none,
              pinEmphasis: true,
            );
          }
          if (g != null && !g.visible && current.isEmphasis) {
            return current.copyWith(
              emphasis: SyncEmphasis.none,
              pinEmphasis: true,
            );
          }
          if (g == null || !g.visible) return current;
          return current.copyWith(start: starts[g.id], duration: g.duration);
        })
        .where((c) => c.isEmphasis || byId.containsKey(c.id))
        .toList();
    int rank(SyncCue c) => currentOrder.containsKey(c.id)
        ? currentOrder[c.id]! * 2
        : (currentOrder[c.graphicId] ?? scene.graphics.length) * 2 + 1;
    result.sort((a, b) => rank(a).compareTo(rank(b)));
    return result;
  } catch (_) {
    return const [];
  }
}

/// Preserve explicit inspector timing edits in later synchronization sessions.
/// Other graphic edits keep their existing provenance untouched.
Graphic pinEditedSyncTiming(Graphic before, Graphic after) {
  final metadata = before.sourceJson[graphicSyncKey];
  if (metadata is! Map || metadata['cue'] is! Map) {
    return after;
  }
  try {
    final cue = SyncCue.fromJson(
      Map<String, dynamic>.from(metadata['cue'] as Map),
    );
    final manualMark =
        metadata['generated'] == true &&
        (before.svg != after.svg ||
            before.x != after.x ||
            before.y != after.y ||
            before.width != after.width ||
            before.height != after.height ||
            before.rotation != after.rotation ||
            before.color != after.color ||
            before.locked != after.locked ||
            before.visible != after.visible);
    if (before.delay == after.delay &&
        before.duration == after.duration &&
        !manualMark) {
      return after;
    }
    final pinned = cue.copyWith(
      start: cue.start + after.delay - before.delay,
      duration: after.duration,
      pinStart:
          cue.pinStart ||
          before.delay != after.delay ||
          (manualMark && after.locked),
      pinDuration:
          cue.pinDuration ||
          before.duration != after.duration ||
          (manualMark && after.locked),
      pinEmphasis: cue.pinEmphasis || manualMark,
    );
    return after.copyWith(
      sourceJson: freezeSource({
        ...after.sourceJson,
        graphicSyncKey: {
          ...metadata,
          if (manualMark) 'manualOverride': true,
          'cue': pinned.toJson(),
        },
      }),
    );
  } catch (_) {
    return after;
  }
}
