part of 'cinematic_camera.dart';

typedef _Shot = ({StoryBeat beat, List<CameraMove> moves, double score});

/// Evaluate feasible framings before ranking them. A wide summary should
/// not suppress a visible transfer. Leave a full wide beat between closeups.
List<CameraMove> _planShots(
  Size size,
  Scene scene,
  List<ScriptLine> lines,
  int index,
  List<Map<String, Object>> plan,
) {
  final drawingEnd = scene.graphics
      .where((g) => g.visible)
      .fold<double>(0, (t, g) => t + g.delay + g.duration);
  final candidates = <_Shot>[];
  final beats = storyBeats(scene, lines).toList();
  for (final beat in beats) {
    final cue = beat.cue;
    if (cue.priority == 0) continue;
    var bounds = detailFrame(scene, lines, cue);
    final clip = scene.audioClips[cue.line];
    List<CameraMove> frame() =>
        focusMoves(size, bounds, cue, clip, drawingEnd: drawingEnd);
    var moves = frame();
    // Keep earlier captions either fully visible or outside the held shot.
    // Each retry adds at least one caption to the protected rectangle.
    final prior = lines.take(cue.line).fold<int>(0, (n, l) => n + l.layers);
    final captions = scene.graphics
        .take(prior)
        .where((g) => g.visible && g.text != null)
        .map((g) => g.rect)
        .toList();
    while (moves.isNotEmpty && captions.isNotEmpty) {
      final peak = moves.first;
      final view = Rect.fromCenter(
        center: Offset(peak.toX, peak.toY),
        width: size.width / peak.toZoom,
        height: size.height / peak.toZoom,
      );
      final clipped = captions
          .where((r) => view.overlaps(r) && view.intersect(r) != r)
          .toList();
      if (clipped.isEmpty) break;
      for (final r in clipped) {
        bounds = bounds.expandToInclude(r);
        captions.remove(r);
      }
      moves = frame();
    }
    if (moves.isEmpty) continue;
    final gain = moves.first.toZoom - 1;
    if (gain < .085) continue;
    final score =
        cue.priority + 3 * gain + (beat.kind == Beat.transfer ? 1 : 0);
    candidates.add((beat: beat, moves: moves, score: score));
  }
  candidates.sort((a, b) {
    final rank = b.score.compareTo(a.score);
    return rank == 0 ? a.beat.cue.line.compareTo(b.beat.cue.line) : rank;
  });
  final selected = <int, _Shot>{};
  for (final shot in candidates) {
    final n = shot.beat.cue.line;
    if (selected.values.any(
      (other) =>
          (other.beat.cue.line - n).abs() < 2 ||
          other.beat.kind == shot.beat.kind ||
          !(shot.moves.last.end + 1 <= other.moves.first.start ||
              other.moves.last.end + 1 <= shot.moves.first.start),
    )) {
      continue;
    }
    selected[n] = shot;
    if (selected.length == 2) break;
  }
  final output = <CameraMove>[];
  for (final beat in beats) {
    final line = beat.cue.line;
    final shot = selected[line];
    final moves = shot?.moves;
    plan.add({
      'scene': index + 1,
      'line': line + 1,
      'beat': beat.kind.name,
      'action': moves == null ? 'wide' : 'focus',
      if (moves != null) ...{
        'zoom': moves.first.toZoom,
        'start': moves.first.start,
        'end': moves.last.end,
      },
    });
    if (moves != null) output.addAll(moves);
  }
  return output;
}
