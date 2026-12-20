import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'transfer_intent.dart';

typedef _Identity = (String, String?, double, double, double, double, int);

_Identity _key(Graphic g) =>
    (g.name, g.svg, g.x, g.y, g.width, g.height, g.color);

/// Plan on authored indices, before speech alignment and guide expansion.
/// Copies keep distinct editor IDs. Only adjacent, unambiguous matches persist.
({DoodleProject project, List<Map<String, Object>> plan}) directBoard(
  DoodleProject project,
  List rows,
  VideoScript? script,
) {
  var previous = <_Identity, String>{};
  ({_Identity file, _Identity device, String anchor})? lastDelivery;
  final scenes = <Scene>[];
  final plan = <Map<String, Object>>[];
  for (final (index, scene) in project.scenes.indexed) {
    final layers = rows[index]['layers'] as List;
    final graphics = scene.graphics;
    final subjects = <SubjectRole, List<Graphic>>{};
    final counts = <_Identity, int>{};
    for (final (i, g) in graphics.indexed) {
      final kind = layers[i]['kind'];
      final role = subjectRole(g.name);
      if (kind == 'sketch' && role != null) {
        (subjects[role] ??= []).add(g);
      }
      if (kind == 'sketch' || kind == 'path') {
        counts.update(_key(g), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    ({Graphic from, Graphic to})? move;
    final client = subjects[SubjectRole.client]?.singleOrNull;
    final server = subjects[SubjectRole.server]?.singleOrNull;
    final file = subjects[SubjectRole.file]?.singleOrNull;
    if (client != null && server != null && file != null && script != null) {
      var start = 0;
      for (final (lineIndex, line) in script.scenes[index].indexed) {
        final end = start + line.layers;
        final intent = transferIntent(line.text);
        final at = graphics.indexOf(file);
        if (intent != null &&
            at >= start &&
            at < end &&
            graphics.indexOf(client) < end &&
            graphics.indexOf(server) < end) {
          final up = intent == TransferIntent.upload;
          move = up ? (from: client, to: server) : (from: server, to: client);
          plan.add({
            'scene': index + 1,
            'line': lineIndex + 1,
            'action': 'move',
            'direction': intent.name,
            'layer': at + 1,
          });
        }
        start = end;
      }
    }
    final previousDelivery = lastDelivery;
    lastDelivery = null;
    final next = <_Identity, String>{};
    final directed = <Graphic>[];
    for (final (i, g) in graphics.indexed) {
      final key = _key(g);
      final route = g == file ? move : null;
      final unique =
          counts[key] == 1 && subjectRole(g.name) != SubjectRole.file;
      var anchor = unique ? previous[key] : null;
      if (route != null) {
        if (previousDelivery != null &&
            previousDelivery.file == key &&
            previousDelivery.device == _key(route.from)) {
          anchor = previousDelivery.anchor;
        }
        lastDelivery = (
          file: key,
          device: _key(route.to),
          anchor: anchor ?? g.id,
        );
      }
      if (unique) next[key] = anchor ?? g.id;
      if (anchor != null) {
        plan.add({
          'scene': index + 1,
          'layer': i + 1,
          'action': route == null ? 'keep' : 'resume',
          'anchor': anchor,
        });
      }
      directed.add(
        anchor == null && route == null
            ? g
            : g.copyWith(
                sourceJson: {
                  ...g.sourceJson,
                  boardKeepKey: ?anchor,
                  if (route != null) boardMoveKey: [route.from.id, route.to.id],
                },
              ),
      );
    }
    scenes.add(scene.copyWith(graphics: directed));
    previous = next;
  }
  return (project: project.copyWith(scenes: scenes), plan: plan);
}
