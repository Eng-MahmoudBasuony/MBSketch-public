part of 'grip_track.dart';

/// Plan ahead to avoid a locally clear pose that requires a sudden flip
/// later. Each step can move at most one angular slot in either direction.
List<double> solveGripTrack(
  List<List<double>> costs, {
  List<List<double>>? bias,
}) {
  if (costs.isEmpty) return [];
  final angles = bias == null ? _angles : _fineAngles;
  final back = <List<int>>[];
  var previous = List.filled(angles.length, 0.0);
  for (final (index, row) in costs.indexed) {
    final parents = <int>[], next = <double>[];
    for (final (i, angle) in angles.indexed) {
      var best = previous[i], parent = i;
      for (final j in [i - 1, i + 1]) {
        if (j < 0 || j >= previous.length) continue;
        final turn = previous[j] + .08;
        if (turn < best) {
          parent = j;
          best = turn;
        }
      }
      parents.add(parent);
      // Prefer a clear route over a cheaper turn, subject to the wrist speed limit.
      final penalty = row[i] > conflictThreshold ? .45 : 0.0;
      next.add(
        best +
            penalty +
            row[i] +
            (bias?[index][i] ?? 0) +
            .035 * (angle - .24).abs(),
      );
    }
    previous = next;
    back.add(parents);
  }
  var choice = previous.indexOf(previous.reduce(math.min));
  final path = <double>[];
  for (final row in back.reversed) {
    path.add(angles[choice]);
    choice = row[choice];
  }
  return path.reversed.toList();
}
