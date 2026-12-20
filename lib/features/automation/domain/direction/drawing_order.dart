import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'transfer_layout.dart';

typedef DirectedSequence = ({
  DoodleProject project,
  List rows,
  VideoScript script,
});

/// Reorder only inside a spoken line. Keep storyboard rows and graphics
/// paired so guide expansion still indexes the correct authored sketch.
DirectedSequence orderTransfers(
  DoodleProject board,
  List rows,
  VideoScript script,
  List<Map<String, Object>> plan,
) {
  final scenes = [...board.scenes];
  final orderedRows = [...rows];
  final lines = [
    for (final scene in script.scenes)
      [
        for (final line in scene) {'text': line.text, 'layers': line.layers},
      ],
  ];
  var changed = false;
  for (final (index, scene) in board.scenes.indexed) {
    final graphics = scene.graphics;
    final at = graphics.indexWhere((g) => g.route != null);
    if (at < 0) continue;
    final file = graphics[at];
    final (origin, target) = file.route!;
    final layers = rows[index]['layers'] as List;
    var start = 0;
    for (final (number, line) in script.scenes[index].indexed) {
      final end = start + line.layers;
      if (at >= end) {
        start = end;
        continue;
      }
      final arrows = [
        for (var i = start; i < end; i++)
          if (layers[i]['kind'] == 'path' && !graphics[i].carried) i,
      ];
      final source = graphics.indexWhere((g) => g.id == origin);
      final destination = graphics.indexWhere((g) => g.id == target);
      if (source < 0 ||
          destination < 0 ||
          source >= end ||
          destination >= end) {
        break;
      }
      final order = List.generate(graphics.length, (i) => i);
      final output = [...graphics];
      final layout = arrows.length == 2
          ? fitTransfer(
              from: graphics[source],
              to: graphics[destination],
              file: file,
              first: graphics[arrows.first],
              second: graphics[arrows.last],
              firstRow: layers[arrows.first] as Map,
              secondRow: layers[arrows.last] as Map,
              graphics: graphics,
              canvas: board.settings.size,
            )
          : null;
      if (layout != null) {
        final [a, b] = arrows;
        output[a] = layout.arrow;
        output[at] = layout.file;
        order.removeWhere((i) => i == at || i == a || i == b);
        order.insertAll(end - 3, [a, at]);
        lines[index][number]['layers'] = line.layers - 1;
        plan.add({
          'action': 'connect',
          'scene': index + 1,
          'line': number + 1,
          'sourceLayers': [a + 1, b + 1],
          'arrowLayer': end - 2,
          'fileLayer': end - 1,
        });
      } else {
        // Move the file only as far as needed to let both devices appear.
        final last = source > destination ? source : destination;
        if (last < at) break;
        order.removeAt(at);
        order.insert(last, at);
        plan.add({
          'action': 'reorder',
          'scene': index + 1,
          'line': number + 1,
          'sourceLayer': at + 1,
          'fileLayer': last + 1,
        });
      }
      scenes[index] = scene.copyWith(
        graphics: [for (final i in order) output[i]],
      );
      orderedRows[index] = {
        ...rows[index] as Map,
        'layers': [for (final i in order) layers[i]],
      };
      changed = true;
      break;
    }
  }
  if (!changed) return (project: board, rows: rows, script: script);
  final adjusted = VideoScript.parse({
    'voice': script.voice,
    'title': script.title,
    'scenes': lines,
  }, orderedRows);
  return (
    project: board.copyWith(scenes: scenes),
    rows: orderedRows,
    script: adjusted,
  );
}
