/// Choose a maximum set of compatible anchors. Subtracting the minimum
/// time reserved for preceding layers reduces feasibility to a monotone
/// subsequence. Input is bounded by the visual sheet size.
Set<int> visualSequence(
  List<double?> starts,
  double active,
  double minimum, {
  bool strokes = false,
}) {
  final slack = active - starts.length * minimum;
  final chains = <int, List<int>>{};
  final offsets = <int, double>{};
  var best = <int>[];
  for (final (i, start) in starts.indexed) {
    if (start == null) continue;
    final offset = strokes ? start : start - i * minimum;
    if (strokes && (start < minimum || active - start < minimum)) continue;
    if (!strokes && (offset < 0 || offset > slack)) continue;
    var prefix = <int>[];
    for (final entry in chains.entries) {
      if (offsets[entry.key]! + (strokes ? minimum : 0) <= offset &&
          entry.value.length > prefix.length) {
        prefix = entry.value;
      }
    }
    offsets[i] = offset;
    final chain = chains[i] = [...prefix, i];
    if (chain.length > best.length ||
        (chain.length == best.length && offset < offsets[best.last]!)) {
      best = chain;
    }
  }
  return best.toSet();
}
