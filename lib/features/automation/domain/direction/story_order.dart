import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import 'drawing_order.dart';
import 'speech_relations.dart';
import 'transfer_intent.dart';

String _words(String text) =>
    normalizeSpeech(text).replaceAll(RegExp('[^a-z0-9ء-ي]+'), ' ').trim();

Iterable<String> _names(String name) sync* {
  yield* speechAliases(name);
  switch (subjectRole(name)) {
    case SubjectRole.client:
      yield* ['حاسوبك', 'computer'];
    case SubjectRole.file:
      yield* ['الصورة', 'الملف', 'file', 'photo', 'image'];
    default:
      break;
  }
}

/// Sort only confidently named subjects. Unmatched labels stay in their
/// slots. A connector, animation or overlap can encode an authored dependency.
List<int> spokenOrder(String text, List<Graphic> items, List rows) {
  final order = List.generate(items.length, (i) => i);
  final speech = _words(text);
  if (items.length < 2 ||
      uncertainSpeech(normalizeSpeech(text)) ||
      uncertainSpeech(speech)) {
    return order;
  }
  final mentions = <int, int>{};
  for (final (i, item) in items.indexed) {
    if (item.staticCarry) continue;
    if (item.groupId != null ||
        item.locked ||
        !item.visible ||
        item.route != null ||
        item.rotation != 0 ||
        item.sourceJson['FlutterConnection'] != null ||
        !const {'text', 'sketch'}.contains(rows[i]['kind'])) {
      return order;
    }
    if (items.take(i).any((g) => !g.carried && g.rect.overlaps(item.rect))) {
      return order;
    }
    int? first;
    for (final name in _names(item.name)) {
      final alias = _words(name);
      if (alias.isEmpty) continue;
      final match = RegExp('(?:^| )(?:و)?(${RegExp.escape(alias)})(?= |\$)')
          .firstMatch(speech);
      if (match != null && (first == null || match.start < first)) {
        first = match.start;
      }
    }
    if (first == null) continue;
    if (mentions.containsKey(first)) return order;
    mentions[first] = i;
  }
  final keys = mentions.keys.toList()..sort();
  for (final (n, slot) in mentions.values.indexed) {
    order[slot] = mentions[keys[n]]!;
  }
  return order;
}

DirectedSequence orderStory(
  DirectedSequence input,
  List<Map<String, Object>> plan,
) {
  final (:project, :rows, :script) = input;
  final scenes = [...project.scenes], revised = [...rows];
  for (final (i, scene) in scenes.indexed) {
    if (scene.cameras.isNotEmpty ||
        scene.graphics.any(
          (g) => g.route != null || g.sourceJson['FlutterConnection'] != null,
        )) {
      continue;
    }
    final source = rows[i]['layers'] as List;
    final order = <int>[];
    for (final (j, line) in script.scenes[i].indexed) {
      final start = order.length, end = start + line.layers;
      final group = scene.graphics.sublist(start, end);
      final indices = spokenOrder(line.text, group, source.sublist(start, end));
      if (indices.indexed.any((pair) => pair.$1 != pair.$2)) {
        plan.add({
          'action': 'spokenOrder',
          'scene': i + 1,
          'line': j + 1,
          'sourceLayers': [for (final n in indices) start + n + 1],
        });
      }
      order.addAll(indices.map((n) => start + n));
    }
    if (order.indexed.every((pair) => pair.$1 == pair.$2)) continue;
    scenes[i] = scene.copyWith(
      graphics: [for (final n in order) scene.graphics[n]],
    );
    revised[i] = {
      ...rows[i] as Map,
      'layers': [for (final n in order) source[n]],
    };
  }
  return (
    project: project.copyWith(scenes: scenes),
    rows: revised,
    script: script,
  );
}
