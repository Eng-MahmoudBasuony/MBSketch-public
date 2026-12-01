import 'dart:ui';

import 'package:path_drawing/path_drawing.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as vg;
import 'package:vector_math/vector_math_64.dart';

import 'svg_stroke_bounds.dart';

/// Bounds of the same split curves used by the settled SVG compiler. Pen
/// envelopes remain conservative; unsupported/dense patterns retain fallback.
Rect? svgDashedPathBounds(
  String data,
  List<double> pattern,
  double offset,
  Matrix4 matrix,
  double width,
  String cap,
  String join,
  double miterLimit,
) {
  if (pattern.isEmpty ||
      pattern.any((v) => !v.isFinite || v <= 0) ||
      !offset.isFinite) {
    return null;
  }
  final source = parseSvgPathData(data);
  final total = source.computeMetrics().fold(0.0, (a, m) => a + m.length);
  final shortest = pattern.reduce((a, b) => a < b ? a : b);
  if (!total.isFinite || total / shortest > 10000) return null;
  final dashed = vg.parseSvgPathData(data).dashed(pattern, offset: offset);
  final text = StringBuffer();
  for (final c in dashed.commands) {
    if (c is vg.MoveToCommand) text.write('M${c.x} ${c.y}');
    if (c is vg.LineToCommand) text.write('L${c.x} ${c.y}');
    if (c is vg.CubicToCommand) {
      text.write('C${c.x1} ${c.y1} ${c.x2} ${c.y2} ${c.x3} ${c.y3}');
    }
  }
  final d = text.toString();
  final path = parseSvgPathData(d);
  if (path.computeMetrics().isEmpty) return null;
  Rect? envelope(bool settled) => svgStrokeBounds(
    path: path,
    transform: matrix,
    width: settled ? svgSettledStrokeWidth(width, matrix) : width,
    cap: cap,
    join: join,
    miterLimit: miterLimit,
    pathData: d,
    nonScaling: settled,
    allowZeroArea: true,
  );
  final affine = envelope(false), settled = envelope(true);
  return affine == null || settled == null
      ? null
      : affine.expandToInclude(settled);
}
