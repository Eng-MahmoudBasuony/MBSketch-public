import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../document/domain/pen_ink.dart';
import 'ink_response.dart';
import 'natural_lift.dart';
import 'graphic_transform.dart';
import 'stroke_reveal.dart';

part 'ink_motion.dart';
part 'tap_timing.dart';
part 'finished_letter_cache.dart';
part 'stroke_lift.dart';
part 'ink_motion_builder.dart';
part 'stroke_pressure.dart';
part 'pressure_ink.dart';
part 'retained_ink_cache.dart';

/// Visible portions of routed SVG outlines. Coordinates enter in preview
/// pixels and leave in artwork units. The source picture still owns all color.
class ContourInk {
  ContourInk(this._pixels, this._width, this._scale);
  final Uint8List _pixels;
  final int _width;
  final double _scale;
  final _covered = <int>{};
  final _motion = InkMotionBuilder();
  bool _unsupported = false;

  void trace(int color, double width, Iterable<Offset> samples) {
    final radius = width * _scale / 2;
    // Subpixel artwork cannot be separated reliably in this preview.
    if (radius < 1 || radius > 24) {
      _unsupported = true;
      return;
    }
    final run = <Offset>[];
    final visited = <int>[];
    final pending = <int>[];
    void finish() {
      if (run.length >= 2) {
        final path = Path()..addPolygon(run, false);
        final line = path.computeMetrics().firstOrNull;
        // Ignore isolated hits where a hidden edge crosses visible ink.
        if (line != null && line.length >= width * 1.5) {
          visited.addAll(pending);
          _motion.add(line, width, samples: run);
        }
      }
      run.clear();
      pending.clear();
    }

    for (final p in samples) {
      final x = p.dx.floor(), y = p.dy.floor();
      final index = y * _width + x;
      final i = index * 4;
      if (x < 0 ||
          x >= _width ||
          y < 0 ||
          i + 3 >= _pixels.length ||
          _covered.contains(index) ||
          _pixels[i + 3] < 220 ||
          (_pixels[i] - (color >> 16)).abs() > 32 ||
          (_pixels[i + 1] - ((color >> 8) & 255)).abs() > 32 ||
          (_pixels[i + 2] - (color & 255)).abs() > 32) {
        finish();
        continue;
      }
      run.add(p / _scale);
      pending.add(index);
    }
    finish();
    // Mark after finishing the contour so neighboring samples don't erase it.
    final r = (radius * .5).floor().clamp(1, 4);
    for (final index in visited) {
      for (int dy = -r; dy <= r; dy++) {
        for (int dx = -r; dx <= r; dx++) {
          _covered.add(index + dy * _width + dx);
        }
      }
    }
  }

  /// Drop the preview and scratch storage before caching the plan.
  InkMotion? build() => _unsupported ? null : _motion.build();
}
