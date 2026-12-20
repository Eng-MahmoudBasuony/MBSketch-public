part of 'contour_ink.dart';

/// Reuse finished clipped lettering at its exact pixel placement. A moving
/// camera or an unsupported transform keeps the vector path.
final class _FinishedLetterCache {
  // At most 16 MiB of RGBA pixels across open projects. The owning artwork
  // also evicts its entry on disposal or an appearance change.
  static final _resident = <_FinishedLetterCache>{};
  static const _maxEntries = 32;
  final Rect bounds;
  _FinishedLetterCache(this.bounds);

  static _FinishedLetterCache? forMotion(InkMotion motion) {
    if (!motion._lift || motion._runs.length < 2) return null;
    Rect? bounds;
    for (final run in motion._runs) {
      final glyph = run.glyph;
      if (glyph == null) return null;
      final box = glyph.getBounds();
      bounds = bounds?.expandToInclude(box) ?? box;
    }
    return bounds == null || bounds.isEmpty
        ? null
        : _FinishedLetterCache(bounds);
  }

  (double, double, double, double)? _last;
  Image? _image;

  bool draw(Canvas canvas, Picture picture) {
    final m = canvas.getTransform();
    final sx = m[0], sy = m[5], x = m[12], y = m[13];
    if (m[1] != 0 ||
        m[4] != 0 ||
        m[3] != 0 ||
        m[7] != 0 ||
        m[15] != 1 ||
        sx <= 0 ||
        sy <= 0 ||
        !(sx + sy + x + y).isFinite) {
      return false;
    }
    final key = (sx, sy, x, y);
    if (key != _last) {
      dispose();
      _last = key;
      return false;
    }
    final left = (bounds.left * sx + x).floorToDouble() - 2;
    final top = (bounds.top * sy + y).floorToDouble() - 2;
    final width = (bounds.right * sx + x - left).ceil() + 2;
    final height = (bounds.bottom * sy + y - top).ceil() + 2;
    if (width > 2048 || height > 2048 || width * height > 131072) return false;
    if (_image == null) {
      final recorder = PictureRecorder();
      Canvas(recorder)
        ..translate(x - left, y - top)
        ..scale(sx, sy)
        ..drawPicture(picture);
      final frame = recorder.endRecording();
      try {
        _image = frame.toImageSync(width, height);
      } finally {
        frame.dispose();
      }
    }
    _resident.remove(this);
    _resident.add(this);
    if (_resident.length > _maxEntries) _resident.first.dispose();
    canvas.save();
    canvas.scale(1 / sx, 1 / sy);
    canvas.drawImage(
      _image!,
      Offset(left - x, top - y),
      Paint()..filterQuality = FilterQuality.none,
    );
    canvas.restore();
    return true;
  }

  void dispose() {
    _resident.remove(this);
    _image?.dispose();
    _image = null;
    _last = null;
  }
}
