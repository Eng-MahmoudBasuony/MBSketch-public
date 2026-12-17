import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';

typedef PreviewFrame = ({int width, int height, Uint8List png});

/// Borrow the prepared project and its artwork store. The renderer creates
/// the picture and this operation owns only the returned raster.
Future<PreviewFrame> previewFrame(
  DoodleRenderer renderer,
  ProjectPlan plan,
  double seconds,
  int edge,
) async {
  final canvas = plan.project.settings.size;
  final scale = edge / max(canvas.width, canvas.height);
  final size = canvas * scale;
  if (!scale.isFinite || size.shortestSide < .5) {
    throw const FormatException('Invalid canvas size');
  }
  final image = await renderer.frame(plan, seconds, scale: scale);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('PNG encoding failed');
    return (
      width: image.width,
      height: image.height,
      png: Uint8List.sublistView(data).asUnmodifiableView(),
    );
  } finally {
    image.dispose();
  }
}

/// Only encoded pixels survive a call. Plan identity includes camera, font
/// and artwork preparation. A new plan or grant never reuses these bytes.
class PreviewFrameCache {
  static const maxBytes = 4 * 1024 * 1024;
  static const maxEntries = 16;
  final _frames = <(double, int), PreviewFrame>{};
  WeakReference<ProjectPlan>? _source;
  int _bytes = 0;

  void clear() {
    _source = null;
    _frames.clear();
    _bytes = 0;
  }

  PreviewFrame? lookup(ProjectPlan plan, double seconds, int edge) {
    if (!identical(_source?.target, plan)) {
      clear();
      _source = WeakReference(plan);
      return null;
    }
    final key = (seconds, edge);
    final frame = _frames.remove(key);
    if (frame != null) _frames[key] = frame;
    return frame;
  }

  void remember(
    ProjectPlan plan,
    double seconds,
    int edge,
    PreviewFrame frame,
  ) {
    if (!identical(_source?.target, plan) || frame.png.length > maxBytes) {
      return;
    }
    final key = (seconds, edge);
    _bytes -= _frames.remove(key)?.png.length ?? 0;
    while (_frames.length >= maxEntries ||
        _bytes + frame.png.length > maxBytes) {
      _bytes -= _frames.remove(_frames.keys.first)!.png.length;
    }
    _frames[key] = frame;
    _bytes += frame.png.length;
  }
}
