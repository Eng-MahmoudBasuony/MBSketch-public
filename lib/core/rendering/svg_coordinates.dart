part of 'svg_contours.dart';

/// Viewport percentages use the enclosing viewport in its user coordinates.
/// Font-relative lengths remain unresolved until font metrics are available.
double? _viewportLength(String? value, double? reference, {double? fallback}) {
  if (value == null) return fallback;
  final match = RegExp(
    r'^([+-]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][+-]?\d+)?)(px|%)?$',
  ).firstMatch(value.trim());
  if (match == null) return null;
  final amount = double.tryParse(match[1]!);
  if (amount == null || !amount.isFinite) return null;
  return match[2] == '%'
      ? (reference == null ? null : amount * reference / 100)
      : amount;
}

Matrix4 _viewport(XmlElement root, {double? width, double? height}) {
  final view = SvgContours.numbers(root.getAttribute('viewBox'));
  var rootMatrix = Matrix4.identity();
  if (view.length == 4 && view[2] > 0 && view[3] > 0) {
    final w = width ?? SvgContours.n(root, 'width', view[2]),
        h = height ?? SvgContours.n(root, 'height', view[3]);
    final sx = w / view[2], sy = h / view[3];
    final preserve =
        root.getAttribute('preserveAspectRatio') ?? 'xMidYMid meet';
    if (preserve == 'none') {
      rootMatrix.scaleByDouble(sx, sy, 1, 1);
      rootMatrix.translateByDouble(-view[0], -view[1], 0, 1);
    } else {
      final s = preserve.contains('slice')
          ? math.max(sx, sy)
          : math.min(sx, sy);
      final dx = preserve.contains('xMin')
          ? 0.0
          : preserve.contains('xMax')
          ? w - view[2] * s
          : (w - view[2] * s) / 2;
      final dy = preserve.contains('YMin')
          ? 0.0
          : preserve.contains('YMax')
          ? h - view[3] * s
          : (h - view[3] * s) / 2;
      rootMatrix.translateByDouble(dx, dy, 0, 1);
      rootMatrix.scaleByDouble(s, s, 1, 1);
      rootMatrix.translateByDouble(-view[0], -view[1], 0, 1);
    }
  }
  return rootMatrix;
}

Matrix4 _transform(String? text) {
  final matrix = Matrix4.identity();
  for (final match in RegExp(r'(\w+)\s*\(([^)]*)\)').allMatches(text ?? '')) {
    final a = SvgContours.numbers(match[2]);
    final t = Matrix4.identity();
    switch (match[1]) {
      case 'matrix':
        if (a.length == 6) {
          t.setEntry(0, 0, a[0]);
          t.setEntry(1, 0, a[1]);
          t.setEntry(0, 1, a[2]);
          t.setEntry(1, 1, a[3]);
          t.setEntry(0, 3, a[4]);
          t.setEntry(1, 3, a[5]);
        }
      case 'translate':
        if (a.isNotEmpty) {
          t.translateByDouble(a[0], a.length > 1 ? a[1] : 0, 0, 1);
        }
      case 'scale':
        if (a.isNotEmpty) {
          t.scaleByDouble(a[0], a.length > 1 ? a[1] : a[0], 1, 1);
        }
      case 'rotate':
        if (a.isNotEmpty) {
          if (a.length > 2) t.translateByDouble(a[1], a[2], 0, 1);
          t.rotateZ(a[0] * math.pi / 180);
          if (a.length > 2) t.translateByDouble(-a[1], -a[2], 0, 1);
        }
      case 'skewX':
        if (a.isNotEmpty) t.setEntry(0, 1, math.tan(a[0] * math.pi / 180));
      case 'skewY':
        if (a.isNotEmpty) t.setEntry(1, 0, math.tan(a[0] * math.pi / 180));
    }
    matrix.multiply(t);
  }
  return matrix;
}
