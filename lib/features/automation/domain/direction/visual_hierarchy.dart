import 'dart:math';
import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'speech_layout.dart';
import 'speech_relations.dart';
import 'transfer_intent.dart';

/// Named information passing between two actors carries more weight than
/// a leaf detail. Emphasis words can promote an otherwise secondary label.
bool emphasized(String text) => RegExp(
  r'(?:^| )(?:تذكر|الاهم|مهم|لاحظ|ركز|remember|important|notice|key)(?![a-zء-ي])',
).hasMatch(normalizeSpeech(text));

List<Graphic>? emphasizeLabels(
  List<Graphic> nodes,
  List<SpeechLink> links,
  Set<int> movable,
  List<ScriptLine> lines,
  Size canvas,
  Set<String> anchors,
) {
  final sized = [...nodes];
  var changed = false;
  for (final i in movable) {
    final g = nodes[i];
    if (g.text == null || g.locked || g.height > canvas.height * .14) continue;
    final incoming = links.where((e) => e.to == i).firstOrNull;
    if (incoming == null) continue;
    final outgoing = links
        .where((e) => e.from == i && e.line == incoming.line)
        .length;
    final strong = emphasized(lines[incoming.line].text);
    if (outgoing == 0 && !strong) continue;
    final factor = min(
      1.28,
      1.0 + min(outgoing, 2) * .09 + (strong ? 0.08 : 0),
    );
    sized[i] = g.copyWith(
      width: g.width * factor,
      height: g.height * factor,
      fontSize: g.fontSize * factor,
    );
    changed = true;
  }
  if (!changed) return null;
  return placeSpeechNodes(sized, links, canvas, anchors: anchors);
}

/// The compacting and port refinement passes must preserve text separation.
bool readableGap(List<Graphic> nodes, Set<int> movable) {
  for (final i in movable) {
    final a = nodes[i];
    if (a.text == null) continue;
    for (final j in movable) {
      final b = nodes[j];
      if (j <= i || b.text == null) continue;
      if (a.rect.inflate(min(a.height, b.height) * .46).overlaps(b.rect)) {
        return false;
      }
    }
  }
  return true;
}
