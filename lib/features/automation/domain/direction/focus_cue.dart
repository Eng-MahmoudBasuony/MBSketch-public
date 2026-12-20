import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'transfer_intent.dart';
import 'visual_hierarchy.dart';

typedef FocusCue = ({int line, Offset target, int priority});

enum Beat { overview, definition, exchange, transfer, emphasis, result }

typedef StoryBeat = ({FocusCue cue, Beat kind});

FocusCue? strongestCue(Scene scene, List<ScriptLine> lines) {
  final candidates = storyBeats(scene, lines).where((b) => b.cue.priority > 0);
  if (candidates.isEmpty) return null;
  return candidates
      .reduce((a, b) => a.cue.priority >= b.cue.priority ? a : b)
      .cue;
}

Iterable<StoryBeat> storyBeats(Scene scene, List<ScriptLine> lines) sync* {
  var cursor = 0;
  for (final (i, line) in lines.indexed) {
    final group = scene.graphics.skip(cursor).take(line.layers);
    cursor += line.layers;

    final active = group.where((g) => g.visible && !g.staticCarry).toList();
    if (active.isEmpty) continue;
    final moving = active.where((g) => g.route != null).firstOrNull;
    final links = active.where(
      (g) => g.sourceJson['FlutterConnection'] != null,
    );
    final definition = RegExp(r'(?:^| )(?:هو|هي|يعني|means|is defined as) ')
        .hasMatch(normalizeSpeech(line.text));
    final result = RegExp(
      r'(?:^| )(?:تاكيد|تاكيدا|نجاح|النتيجة|result|confirmed|complete)(?![a-zء-ي])',
    ).hasMatch(normalizeSpeech(line.text));
    final (kind, weight) = switch ((
      moving,
      emphasized(line.text),
      links.length,
    )) {
      (final Graphic _, _, _) => (Beat.transfer, 4),
      (_, true, _) => (Beat.emphasis, 5),
      (_, _, > 0) => (Beat.exchange, links.length > 1 ? 4 : 3),
      _ when result => (Beat.result, 3),
      _ when definition => (Beat.definition, 2),
      _ => (Beat.overview, 0),
    };
    final priority = scene.audioClips[i].duration < 2.4 ? 0 : weight;
    final subject =
        moving ??
        active
            .where(
              (g) => links.any((edge) {
                final link = edge.sourceJson['FlutterConnection'];
                return link['from'] == g.id || link['to'] == g.id;
              }),
            )
            .firstOrNull;
    final target =
        subject?.rect.center ??
        active.map((g) => g.rect).reduce((a, b) => a.expandToInclude(b)).center;
    yield (cue: (line: i, target: target, priority: priority), kind: kind);
  }
}
