import 'dart:typed_data';
import 'dart:ui';

/// Extract connected outlines on a bounded grid. A dark scene uses its
/// highlights, a light page uses shadows, and cutouts use their alpha.
List<List<Offset>> inkContours(Uint8List rgba, int w, int h, int limit) {
  final values = Uint8List(w * h);
  var transparent = 0;
  var sum = 0;
  for (var i = 0; i < values.length; i++) {
    final j = i * 4;
    if (rgba[j + 3] < 32) transparent++;
    values[i] = (rgba[j] * 3 + rgba[j + 1] * 6 + rgba[j + 2]) ~/ 10;
    sum += values[i];
  }
  final cutout = transparent > values.length * .15;
  final dark = sum < values.length * 128;
  final hist = List.filled(256, 0);
  for (var i = 0; i < values.length; i++) {
    final alpha = rgba[4 * i + 3];
    final contrast = dark ? values[i] : 255 - values[i];
    values[i] = cutout ? alpha : contrast * alpha ~/ 255;
    hist[values[i]]++;
  }
  var level = 255, count = 0;
  while (level > 0 && count + hist[level] < values.length * .14) {
    count += hist[level--];
  }
  // Keep sparse line art when the target percentile lands on the paper.
  if (hist[level] > values.length * .5) level++;
  bool ink(int x, int y) =>
      x >= 0 && x < w && y >= 0 && y < h && values[y * w + x] >= level;
  final stride = w + 1;
  final edges = <int, List<int>>{};
  void edge(int a, int b) => (edges[a] ??= []).add(b);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!ink(x, y)) continue;
      final a = y * stride + x, b = a + 1, c = b + stride, d = a + stride;
      if (!ink(x, y - 1)) edge(a, b);
      if (!ink(x + 1, y)) edge(b, c);
      if (!ink(x, y + 1)) edge(c, d);
      if (!ink(x - 1, y)) edge(d, a);
    }
  }
  final loops = <List<Offset>>[];
  for (final start in edges.keys) {
    while (edges[start]!.isNotEmpty) {
      var current = start;
      final loop = <Offset>[];
      do {
        loop.add(
          Offset((current % stride).toDouble(), (current ~/ stride).toDouble()),
        );
        current = edges[current]!.removeLast();
      } while (current != start);
      if (loop.length >= 14) loops.add(loop);
    }
  }
  loops.sort((a, b) => b.length.compareTo(a.length));
  return loops.take(limit).map(_smooth).toList();
}

/// Average neighboring boundary samples before fitting rounded joins.
List<Offset> _smooth(List<Offset> points) {
  final n = points.length;
  return [
    for (var i = 0; i < n; i += 3)
      (points[(i + n - 1) % n] + points[i] + points[(i + 1) % n]) / 3,
  ];
}
