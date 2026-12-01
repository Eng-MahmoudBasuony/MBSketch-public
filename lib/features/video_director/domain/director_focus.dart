import 'dart:math' as math;
import 'dart:ui';
import 'dart:convert';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/graphic_transform.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../script_studio/domain/studio_document.dart';
import 'director_edits.dart';

const directorFocusKey = 'FlutterDirectorFocus';
// Product defaults for a restrained camera, not measured learning thresholds.
const directorFocusMaxZoom = 2.0;
const directorFocusTransition = .75;
const directorFocusMinimumHold = 1.0;
const directorFocusPadding = .025;
const directorFocusMaxContextRegions = 8;
const directorFocusPurposeLength = 600;

/// Proposes ordinary camera moves only. The host owns source verification,
/// rendering, document history and the final scene-boundary check.
Scene focusDirectorScene({
  required Scene scene,
  required Size canvas,
  required double duration,
  required Map<String, dynamic> args,
  Map<String, ({double revealStart, double revealedAt, double visibleUntil})>
      availability =
      const {},
  SpeechTranscript? transcript,
}) {
  if (!canvas.width.isFinite ||
      !canvas.height.isFinite ||
      canvas.isEmpty ||
      !duration.isFinite ||
      duration <= 0) {
    throw const FormatException('Invalid camera focus request.');
  }
  final previous = scene.sourceJson[directorFocusKey];
  if ((scene.cameras.isNotEmpty || previous != null) &&
      (previous is! Map ||
          previous['version'] != 1 ||
          previous['hold'] != scene.holdDuration ||
          previous['cameras'] is! List ||
          jsonEncode(previous['cameras']) !=
              jsonEncode(scene.cameras.map((c) => c.toJson()).toList()))) {
    throw const FormatException(
      'Camera focus cannot replace manual camera moves.',
    );
  }
  if (args['operation'] == 'clear') {
    if (previous == null) return scene;
    if (previous is! Map || previous['version'] != 1) {
      throw const FormatException(
        'Camera focus cannot replace manual camera moves.',
      );
    }
    final metadata = {...scene.sourceJson}..remove(directorFocusKey);
    return scene.copyWith(
      cameras: const [],
      holdDuration: previous['originalHold'] is num
          ? (previous['originalHold'] as num).toDouble()
          : scene.holdDuration,
      sourceJson: freezeSource(metadata),
    );
  }
  if (args['operation'] != null && args['operation'] != 'apply') {
    throw const FormatException('Invalid camera focus request.');
  }
  final first = args['firstWord'], last = args['lastWord'];
  if (transcript == null ||
      first is! int ||
      last is! int ||
      first < 0 ||
      last < first ||
      last >= transcript.words.length) {
    throw const FormatException(
      'Read current scene speech before focusing the camera.',
    );
  }
  final purpose = checkedText(args['purpose'], directorFocusPurposeLength);
  final requested = checkedList(
    args['ids'],
    directorEditLimit,
  ).map((id) => checkedText(id, 100)).toList();
  final ids = requested.toSet();
  final byId = {for (final g in scene.graphics) g.id: g};
  if (ids.isEmpty ||
      ids.length != requested.length ||
      ids.any((id) => !byId.containsKey(id))) {
    throw const FormatException('Invalid camera focus target.');
  }
  final groups = ids.map((id) => byId[id]!.groupId).whereType<String>().toSet();
  final targets = scene.graphics
      .where((g) => ids.contains(g.id) || groups.contains(g.groupId))
      .toList();
  if (targets.any((g) => g.locked || !g.visible)) {
    throw const FormatException('Protected element');
  }
  final rawRegion = args['region'] ?? [0, 0, 1, 1];
  if (rawRegion is! List ||
      rawRegion.length != 4 ||
      rawRegion.any((v) => v is! num || !v.isFinite || v < 0 || v > 1) ||
      rawRegion[2] <= rawRegion[0] ||
      rawRegion[3] <= rawRegion[1] ||
      (targets.length != 1 &&
          (rawRegion[0] != 0 ||
              rawRegion[1] != 0 ||
              rawRegion[2] != 1 ||
              rawRegion[3] != 1))) {
    throw const FormatException('Invalid camera focus target.');
  }
  // Without explicit evidence about required context, keep the entire graphic.
  // A small target by itself is not authorization to crop its explanation.
  final contexts =
      args['contextRegions'] ??
      [
        [0, 0, 1, 1],
      ];
  if (contexts is! List ||
      contexts.isEmpty ||
      contexts.length > directorFocusMaxContextRegions ||
      contexts.any(
        (r) =>
            r is! List ||
            r.length != 4 ||
            r.any((v) => v is! num || !v.isFinite || v < 0 || v > 1) ||
            r[2] <= r[0] ||
            r[3] <= r[1],
      )) {
    throw const FormatException('Invalid camera focus target.');
  }
  if (targets.length != 1 &&
      contexts.any((r) => r[0] != 0 || r[1] != 0 || r[2] != 1 || r[3] != 1)) {
    throw const FormatException('Invalid camera focus target.');
  }
  Rect bounds(Graphic g) {
    final regions = [rawRegion, ...contexts];
    final region = [
      regions.map((r) => r[0] as num).reduce(math.min),
      regions.map((r) => r[1] as num).reduce(math.min),
      regions.map((r) => r[2] as num).reduce(math.max),
      regions.map((r) => r[3] as num).reduce(math.max),
    ];
    final r = Rect.fromLTRB(
      g.x + g.width * region[0],
      g.y + g.height * region[1],
      g.x + g.width * region[2],
      g.y + g.height * region[3],
    );
    final points = [
      r.topLeft,
      r.topRight,
      r.bottomLeft,
      r.bottomRight,
    ].map((p) => rotatePoint(p, g.rect.center, g.rotation));
    return Rect.fromLTRB(
      points.map((p) => p.dx).reduce(math.min),
      points.map((p) => p.dy).reduce(math.min),
      points.map((p) => p.dx).reduce(math.max),
      points.map((p) => p.dy).reduce(math.max),
    );
  }

  final target = targets.map(bounds).reduce((a, b) => a.expandToInclude(b));
  final board = Offset.zero & canvas;
  if (!target.isFinite ||
      target.isEmpty ||
      !board.contains(target.topLeft) ||
      target.right > board.right ||
      target.bottom > board.bottom) {
    throw const FormatException('Invalid camera focus target.');
  }
  final padding = canvas.shortestSide * directorFocusPadding;
  final zoom = math.min(
    directorFocusMaxZoom,
    math.min(
      canvas.width / (target.width + padding * 2),
      canvas.height / (target.height + padding * 2),
    ),
  );
  if (zoom <= 1) {
    throw const FormatException('The focus target already fills the view.');
  }
  final start = transcript.words[first].start, end = transcript.words[last].end;
  // The shared plan owns entrance minimums and exits; never reconstruct a
  // second reveal clock from persisted graphic durations here.
  final cursor = availability.values.fold<double>(
    0,
    (v, a) => math.max(v, a.revealedAt),
  );
  if (targets.any(
        (g) =>
            availability[g.id] == null ||
            start < availability[g.id]!.revealedAt - syncTimeTolerance ||
            end + directorFocusTransition >
                availability[g.id]!.visibleUntil + syncTimeTolerance,
      ) ||
      availability.values.any(
        (a) =>
            (a.revealStart < end + directorFocusTransition &&
                a.revealedAt > start + syncTimeTolerance) ||
            (a.visibleUntil < duration &&
                a.visibleUntil > start &&
                a.visibleUntil < end + directorFocusTransition),
      ) ||
      end - start < directorFocusTransition + directorFocusMinimumHold ||
      end + directorFocusTransition > duration + syncTimeTolerance) {
    throw const FormatException(
      'This phrase has no quiet camera window after the target appears.',
    );
  }
  final center = Offset(
    target.center.dx.clamp(
      canvas.width / zoom / 2,
      canvas.width - canvas.width / zoom / 2,
    ),
    target.center.dy.clamp(
      canvas.height / zoom / 2,
      canvas.height - canvas.height / zoom / 2,
    ),
  );
  final cameras = [
    CameraMove(
      id: scene.cameras.firstOrNull?.id,
      start: start,
      end: start + directorFocusTransition,
      fromX: canvas.width / 2,
      fromY: canvas.height / 2,
      toX: center.dx,
      toY: center.dy,
      toZoom: zoom,
      ease: CameraEase.easeInOut,
    ),
    CameraMove(
      id: scene.cameras.length == 2 ? scene.cameras.last.id : null,
      start: end,
      end: end + directorFocusTransition,
      fromX: center.dx,
      fromY: center.dy,
      toX: canvas.width / 2,
      toY: canvas.height / 2,
      fromZoom: zoom,
      toZoom: 1,
      ease: CameraEase.easeInOut,
    ),
  ];
  final focus = {
    'version': 1,
    'purpose': purpose,
    'ids': targets.map((g) => g.id).toList(),
    'region': rawRegion,
    'contextRegions': contexts,
    'firstWord': first,
    'lastWord': last,
    'originalHold': previous is Map
        ? previous['originalHold']
        : scene.holdDuration,
    'hold': math.max(
      0.0,
      duration - math.max(cursor, end + directorFocusTransition),
    ),
    'phrase': transcript.words
        .sublist(first, last + 1)
        .map((w) => w.text)
        .join(' '),
    'cameras': cameras.map((c) => c.toJson()).toList(),
  };
  if (jsonEncode(previous) == jsonEncode(focus)) return scene;
  return scene.copyWith(
    cameras: cameras,
    holdDuration: focus['hold'] as double,
    sourceJson: freezeSource({...scene.sourceJson, directorFocusKey: focus}),
  );
}
