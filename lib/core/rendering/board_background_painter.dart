import 'dart:ui';
import 'dart:math' as math;

import '../document/domain/project.dart';
import 'parchment_background.dart';

/// Vector adaptation of Inkplainer-OS BG_GRADIENTS. See third-party notice.
/// A 720-unit design height preserves square grids across aspect ratios.
class BoardBackgroundPainter {
  // Fixed, balanced micro-grain: no lighting gradient, animated noise or logo.
  static final Picture _paperGrain = _createPaperGrain();
  static Picture _createPaperGrain() {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final random = math.Random(173);
    for (final color in [0xfff2f0eb, 0xfff8f6f1]) {
      final points = List.generate(
        256,
        (_) => Offset(random.nextDouble() * 64, random.nextDouble() * 64),
      );
      canvas.drawPoints(
        PointMode.points,
        points,
        Paint()
          ..color = Color(color)
          ..strokeWidth = .65
          ..strokeCap = StrokeCap.round,
      );
    }
    return recorder.endRecording();
  }

  static void paint(Canvas canvas, Size size, ProjectSettings settings) {
    if (settings.isTransparent || size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.height / 720);
    final w = size.width * 720 / size.height;
    final bounds = Rect.fromLTWH(0, 0, w, 720);
    void fill(int color) =>
        canvas.drawRect(bounds, Paint()..color = Color(color));
    void line(
      double x1,
      double y1,
      double x2,
      double y2,
      int color,
      double width,
    ) => canvas.drawLine(
      Offset(x1, y1),
      Offset(x2, y2),
      Paint()
        ..color = Color(color)
        ..strokeWidth = width,
    );
    void grid(int color, double step, double width) {
      for (double x = 0; x < w; x += step) {
        line(x, 0, x, 720, color, width);
      }
      for (double y = 0; y < 720; y += step) {
        line(0, y, w, y, color, width);
      }
    }

    switch (settings.boardBackground) {
      case BoardBackground.quietPaper:
        fill(0xfff5f3ee);
        for (double y = 0; y < 720; y += 64) {
          for (double x = 0; x < w; x += 64) {
            canvas.save();
            canvas.translate(x, y);
            canvas.drawPicture(_paperGrain);
            canvas.restore();
          }
        }
      case BoardBackground.board:
        fill(0xffffffff);
      case BoardBackground.black:
        fill(0xff222222);
      case BoardBackground.green:
        fill(0xff006400);
      case BoardBackground.transparent:
        break;
      case BoardBackground.solid:
        fill(settings.backgroundColor | 0xff000000);
      case BoardBackground.notebook:
        fill(0xfff4f8fc);
        for (double y = 22; y < 720; y += 22) {
          line(0, y, w, y, 0xffc8d8e8, 1);
        }
        line(60, 0, 60, 720, 0xffd0dae4, .5);
      case BoardBackground.graph:
        fill(0xfff0f6fa);
        grid(0xffdde8ef, 20, .5);
        grid(0xffc8d8e4, 100, 1);
      case BoardBackground.cream:
        canvas.drawRect(
          bounds,
          Paint()
            ..shader = Gradient.radial(
              Offset(w * .5, 360),
              w * .7,
              const [Color(0xffede0c4), Color(0xffe8d5a0), Color(0xffd4b87a)],
              [0, .4, 1],
              TileMode.clamp,
              null,
              Offset(w * .3, 144),
              0,
            ),
        );
      case BoardBackground.chalk:
        canvas.drawRect(
          bounds,
          Paint()
            ..shader = Gradient.radial(
              Offset(w * .5, 360),
              w * .7,
              const [Color(0xff2d4a3e), Color(0xff1a3328), Color(0xff0f2318)],
              [0, .6, 1],
            ),
        );
      case BoardBackground.softgrad:
        canvas.drawRect(
          bounds,
          Paint()
            ..shader = Gradient.linear(
              Offset.zero,
              Offset(w, 720),
              const [Color(0xfff5f0ff), Color(0xffe8f4ff), Color(0xfff0fff4)],
              [0, .5, 1],
            ),
        );
      case BoardBackground.warmwhite:
        fill(0xfffafaf7);
      case BoardBackground.blueprint:
        fill(0xff1a3a5c);
        grid(0x991a5276, 20, 1);
      case BoardBackground.kraft:
        fill(0xffc8973a);
        for (double x = -720; x < w + 720; x += 6) {
          line(x, 0, x + 720, 720, 0x40c4973a, 1);
        }
      case BoardBackground.dark:
        fill(0xff0f0f11);
      case BoardBackground.linen:
        fill(0xfff5ede0);
        grid(0x0a000000, 4, 1);
      case BoardBackground.parchment:
        ParchmentBackground.paint(canvas, bounds.size);
    }
    canvas.restore();
  }

  /// Presentation-only indicator. Never called by export frame rendering.
  static void checkerboard(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffeeeeee),
    );
    final paint = Paint()..color = const Color(0xffcccccc);
    for (double y = 0; y < size.height; y += 12) {
      for (double x = 0; x < size.width; x += 12) {
        if (((x / 12).floor() + (y / 12).floor()).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(x, y, 12, 12).intersect(Offset.zero & size),
            paint,
          );
        }
      }
    }
  }
}
