import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;

import 'brush_profile.dart';
import 'color_sweep.dart';
import 'graphic_transform.dart';
import 'pen_transfer.dart';

part 'color_hatching.dart';

/// One pen pass in the original image coordinates.
final class ColorStroke {
  ColorStroke(this.weight, this.sample, {this.owner});
  final String? owner;
  final double weight;
  final ColorMark Function(double) sample;

  static ColorStroke? transfer(
    Offset from,
    Offset next,
    double brush, {
    required bool adaptive,
    required bool smoothTransfers,
  }) {
    final distance = (next - from).distance;
    if (distance < brush * .3) return null;
    return ColorStroke(
      smoothTransfers
          ? distance * .52
          : math.min(distance * (adaptive ? .13 : .22), brush * 1.4),
      (t) {
        final arc = Offset(
          0,
          -math.min(distance * .12, brush) * math.sin(math.pi * t),
        );
        return (
          mask: Path(),
          pressure: null,
          tip: smoothTransfers
              ? liftedTip(from, next, t, brush)
              : Offset.lerp(from, next, t)! + arc,
        );
      },
    );
  }

  /// An unclosed wire follows its own tangent, never a chord across the gap.
  factory ColorStroke.ribbon(
    List<Offset> points,
    double radius, {
    BrushProfile? style,
  }) {
    final normals = <Offset>[];
    var length = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[math.max(0, i - 1)],
          b = points[math.min(points.length - 1, i + 1)];
      final pressure = style?.pressure(i / (points.length - 1), 0);
      final width = pressure == null
          ? radius
          : radius * (.32 + 1.22 * pressure);
      normals.add(Offset.fromDirection((b - a).direction + math.pi / 2, width));
      if (i > 0) length += (points[i] - a).distance;
    }
    return ColorStroke(length, (p) {
      final k = (points.length - 1) * p;
      final i = k.floor(), j = k.ceil();
      final tip = Offset.lerp(points[i], points[j], k - i)!;
      final n = Offset.lerp(normals[i], normals[j], k - i)!;
      return (
        tip: tip,
        pressure: style?.pressure(p, 0),
        mask: Path()
          ..addPolygon([
            for (var a = 0; a <= i; a++) points[a] + normals[a],
            tip + n,
            tip - n,
            for (var a = i; a >= 0; a--) points[a] - normals[a],
          ], true),
      );
    });
  }
}
