import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Merge equal runs on consecutive rows without bridging transparent holes.
/// Null signals an overly fragmented mask, distinct from a clear layer.
List<Rect>? inkRuns(
  ByteData rgba,
  int width,
  int height,
  Offset origin,
  double pixelSize,
  int limit,
) {
  final runs = <Rect>[];
  var previous = <(int, int), int>{};
  for (var y = 0; y < height; y++) {
    final current = <(int, int), int>{};
    bool covered(int x) => rgba.getUint8((y * width + x) * 4 + 3) >= 16;
    var x = 0;
    while (x < width) {
      if (!covered(x)) {
        x++;
        continue;
      }
      final start = x;
      while (x < width && covered(x)) {
        x++;
      }
      final key = (start, x);
      final index = previous[key] ?? runs.length;
      final bottom = origin.dy + (y + 1) * pixelSize;
      if (index == runs.length) {
        if (index >= limit) return null;
        runs.add(
          Rect.fromLTRB(
            origin.dx + start * pixelSize,
            origin.dy + y * pixelSize,
            origin.dx + x * pixelSize,
            bottom,
          ),
        );
      } else {
        final run = runs[index];
        runs[index] = Rect.fromLTRB(run.left, run.top, run.right, bottom);
      }
      current[key] = index;
    }
    previous = current;
  }
  return runs;
}

Future<List<Rect>?> rasterInk(
  Rect bounds,
  void Function(Canvas) paint,
  int limit,
) async {
  if (bounds.isEmpty || !bounds.isFinite) return null;
  final pixel = math.max(1.0, bounds.longestSide / 1024);
  final width = (bounds.width / pixel).ceil();
  final height = (bounds.height / pixel).ceil();
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(1 / pixel)
    ..translate(-bounds.left, -bounds.top);
  paint(canvas);
  final picture = recorder.endRecording();
  Image? image;
  try {
    image = await picture.toImage(width, height);
    final data = await image.toByteData();
    if (data == null) return null;
    return inkRuns(data, width, height, bounds.topLeft, pixel, limit);
  } on Exception {
    // Some platform image backends cannot read back every texture.
    return null;
  } finally {
    image?.dispose();
    picture.dispose();
  }
}
