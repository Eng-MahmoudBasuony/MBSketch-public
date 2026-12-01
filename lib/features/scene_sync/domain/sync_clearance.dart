import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/graphic_transform.dart';

/// Prepared alpha coverage includes intentional white fills, not just dark ink.
/// Unknown or undersampled artwork retains the conservative bounding fallback.
class SyncInkMask {
  SyncInkMask(this.width, this.height, this.alpha, {this.detailAlpha})
    : paintedBounds = _paintedBounds(width, height, alpha);
  final Rect? paintedBounds;

  static Rect? _paintedBounds(int width, int height, Uint8List alpha) {
    var left = width, top = height, right = -1, bottom = -1;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (alpha[y * width + x] <= 8) continue;
        left = math.min(left, x);
        top = math.min(top, y);
        right = math.max(right, x);
        bottom = math.max(bottom, y);
      }
    }
    if (right < 0) return null;
    // Include a full neighboring pixel for antialiasing and readback rounding.
    return Rect.fromLTRB(
      math.max(0, left - 1) / width,
      math.max(0, top - 1) / height,
      math.min(width, right + 2) / width,
      math.min(height, bottom + 2) / height,
    );
  }

  final int width, height;
  final Uint8List alpha;
  final Uint8List? detailAlpha;

  bool intersects(
    Graphic graphic,
    Offset point,
    double radius, {
    bool internal = false,
  }) {
    final protectedAlpha = internal ? detailAlpha ?? alpha : alpha;
    final local = graphicPointToLocal(graphic, point) - graphic.rect.topLeft;
    final sx = width / graphic.width, sy = height / graphic.height;
    // One extra sample protects antialiased edges and fractional placement.
    final left = ((local.dx - radius) * sx).floor() - 1;
    final top = ((local.dy - radius) * sy).floor() - 1;
    final right = ((local.dx + radius) * sx).ceil() + 1;
    final bottom = ((local.dy + radius) * sy).ceil() + 1;
    for (var y = math.max(0, top); y <= math.min(height - 1, bottom); y++) {
      for (var x = math.max(0, left); x <= math.min(width - 1, right); x++) {
        if (protectedAlpha[y * width + x] > 8) return true;
      }
    }
    return false;
  }
}

class SyncInkClearance {
  SyncInkClearance(Map<String, SyncInkMask> masks)
    : masks = Map.unmodifiable(masks);
  final Map<String, SyncInkMask> masks;
  bool intersects(Graphic graphic, Offset point, double radius) =>
      masks[graphic.id]?.intersects(graphic, point, radius) ??
      graphicContains(graphic, point, inflate: radius);
}
