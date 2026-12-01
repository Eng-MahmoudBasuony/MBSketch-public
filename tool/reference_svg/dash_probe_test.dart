import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as vg;
import 'package:mbsketch/core/rendering/svg_outline_flattening.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';

void main() {
  test('inspect generated dash contour degeneracy', () {
    for (final offset in [-84.0, 156.0]) {
      final cmds = flattenOutlineCommands(
        vg
            .parseSvgPathData('M30 90C30 10 100 10 100 90L130 20')
            .dashed([9, 5, 3], offset: offset)
            .commands
            .toList(),
        tolerance: .002,
      )!;
      final contours = <List<Offset>>[];
      for (final c in cmds) {
        if (c is vg.MoveToCommand) contours.add([Offset(c.x, c.y)]);
        if (c is vg.LineToCommand) contours.last.add(Offset(c.x, c.y));
      }
      for (final points in contours) {
        if (wpfStraightStrokeOutline(
              points,
              12,
              bevel: false,
              miterLimit: 10,
            ) ==
            null) {
          stdout.writeln('$offset ${points.length} $points');
        }
      }
    }
  });
}
