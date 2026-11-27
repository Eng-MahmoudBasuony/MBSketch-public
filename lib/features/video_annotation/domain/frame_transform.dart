import 'dart:typed_data';

/// Anchor presentation pixels to current presentation pixels.
///
/// This is independent of screen DPI and editor zoom. Conversion into canvas
/// space belongs to the shared renderer, after the tracking transform.
class FrameTransform {
  FrameTransform(this.a, this.b, this.tx, this.c, this.d, this.ty) {
    if (![a, b, tx, c, d, ty].every((value) => value.isFinite) ||
        !(a * d - b * c).isFinite ||
        a * d - b * c == 0) {
      throw ArgumentError('A frame transform must be finite and invertible.');
    }
  }

  static final identity = FrameTransform(1, 0, 0, 0, 1, 0);
  final double a, b, tx, c, d, ty;

  ({double x, double y}) map(double x, double y) =>
      (x: a * x + b * y + tx, y: c * x + d * y + ty);

  /// Convert current presentation pixels back to the stored anchor geometry.
  FrameTransform get inverse {
    final determinant = a * d - b * c;
    final ia = d / determinant, ib = -b / determinant;
    final ic = -c / determinant, id = a / determinant;
    return FrameTransform(
      ia,
      ib,
      -ia * tx - ib * ty,
      ic,
      id,
      -ic * tx - id * ty,
    );
  }

  /// Compose this transform after [prior]: anchor -> analysis start -> frame.
  FrameTransform after(FrameTransform prior) => FrameTransform(
    a * prior.a + b * prior.c,
    a * prior.b + b * prior.d,
    a * prior.tx + b * prior.ty + tx,
    c * prior.a + d * prior.c,
    c * prior.b + d * prior.d,
    c * prior.tx + d * prior.ty + ty,
  );

  /// Shared column-major Canvas transform. The caller owns/reuses the buffer;
  /// source-pixel overlays use scale 1, normalized ink scales translations only.
  void writeMatrix4(Float64List matrix, {double translationScale = 1}) {
    if (matrix.length != 16 ||
        !translationScale.isFinite ||
        translationScale <= 0) {
      throw ArgumentError(
        'Invalid canvas transform buffer or coordinate scale.',
      );
    }
    matrix[0] = a;
    matrix[1] = c;
    matrix[2] = 0;
    matrix[3] = 0;
    matrix[4] = b;
    matrix[5] = d;
    matrix[6] = 0;
    matrix[7] = 0;
    matrix[8] = 0;
    matrix[9] = 0;
    matrix[10] = 1;
    matrix[11] = 0;
    matrix[12] = tx * translationScale;
    matrix[13] = ty * translationScale;
    matrix[14] = 0;
    matrix[15] = 1;
  }

  @override
  bool operator ==(Object other) =>
      other is FrameTransform &&
      a == other.a &&
      b == other.b &&
      tx == other.tx &&
      c == other.c &&
      d == other.d &&
      ty == other.ty;

  @override
  int get hashCode => Object.hash(a, b, tx, c, d, ty);
}
