part of 'contour_ink.dart';

/// Vector commands in artwork coordinates. The owning artwork disposes the
/// recordings. Each appearance replaces the last, including during undo.
class RetainedInkCache {
  (InkMotion, Color, double, PenInk)? _appearance;
  Picture? _finished;
  _FinishedLetterCache? _letters;
  final _strokes = <int, Picture>{};

  Offset? paint(
    Canvas canvas,
    InkMotion motion,
    double progress,
    Color color,
    double rotation,
    PenInk penInk,
  ) {
    final key = (motion, color, rotation, penInk);
    if (key != _appearance) {
      _clear();
      _appearance = key;
      _letters = _FinishedLetterCache.forMotion(motion);
    }
    if (progress < 1) {
      return motion._at(progress, canvas, color, rotation, true, penInk, this);
    }
    // Direct seeks to a completed item need only one recording.
    _finished ??= _record((target) {
      motion._at(
        1,
        target,
        color,
        rotation,
        true,
        penInk,
        _strokes.isEmpty ? null : this,
      );
    });
    if (_letters?.draw(canvas, _finished!) != true) {
      canvas.drawPicture(_finished!);
    }
    return null;
  }

  // Keep the prefix bounded for large imported drawings. Never record a
  // partial stroke or a frame-specific progress value.
  void _paintStroke(Canvas canvas, int index, void Function(Canvas) paint) {
    if (index >= 256) {
      paint(canvas);
      return;
    }
    final picture = _strokes[index] ??= _record(paint);
    canvas.drawPicture(picture);
  }

  Picture _record(void Function(Canvas) paint) {
    final recorder = PictureRecorder();
    try {
      paint(Canvas(recorder));
    } catch (_) {
      recorder.endRecording().dispose();
      rethrow;
    }
    return recorder.endRecording();
  }

  void _clear() {
    _letters?.dispose();
    _letters = null;
    _finished?.dispose();
    _finished = null;
    for (final picture in _strokes.values) {
      picture.dispose();
    }
    _strokes.clear();
  }

  void dispose() {
    _clear();
    _appearance = null;
  }
}
