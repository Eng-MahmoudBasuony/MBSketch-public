import 'dart:ui';

/// A validated storyboard path with an open head on the last shaft segment.
/// Keep decorative lines, closed shapes and cables out of the graph.
typedef DiagramArrow = ({Offset start, Offset tip});

DiagramArrow? readArrow(Map row, {bool straightOnly = false}) {
  if (row['kind'] != 'path') return null;
  final tokens = (row['value'] as String).trim().split(RegExp(r'\s+'));
  if (straightOnly && tokens.length != 15) return null;
  if (tokens.length < 15 || tokens.length % 3 != 0) return null;
  final points = <Offset>[];
  for (var i = 0; i < tokens.length; i += 3) {
    final move = i == 0 || i == tokens.length - 9;
    if (tokens[i] != (move ? 'M' : 'L')) return null;
    points.add(
      Offset(double.parse(tokens[i + 1]), double.parse(tokens[i + 2])),
    );
  }
  final shaft = points.sublist(0, points.length - 3);
  final [a, joint, b] = points.sublist(points.length - 3);
  final tip = shaft.last;
  final vector = tip - shaft[shaft.length - 2];
  bool behind(Offset p) {
    final delta = p - tip;
    return vector.dx * delta.dx + vector.dy * delta.dy < 0;
  }

  double side(Offset p) =>
      vector.dx * (p.dy - tip.dy) - vector.dy * (p.dx - tip.dx);
  if (tip != joint || !behind(a) || !behind(b) || side(a) * side(b) >= 0) {
    return null;
  }
  return (start: shaft.first, tip: tip);
}
