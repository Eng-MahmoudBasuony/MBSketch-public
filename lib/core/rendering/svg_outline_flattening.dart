import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as vg;

/// Fine local polyline for settled affine stroke outlines only. Animation keeps
/// its independent WPF tolerance. A hard point budget preserves safe fallback.
List<vg.PathCommand>? flattenOutlineCommands(
  List<vg.PathCommand> commands, {
  required double tolerance,
}) {
  final out = <vg.PathCommand>[];
  Offset current = Offset.zero;
  var valid = tolerance.isFinite && tolerance > 0;
  void cubic(Offset a, Offset b, Offset c, Offset d, int depth) {
    if (!valid) return;
    if (out.length > 4096 || depth > 16) {
      valid = false;
      return;
    }
    final chord = d - a;
    double distance(Offset p) => chord.distance == 0
        ? (p - a).distance
        : ((p.dx - a.dx) * chord.dy - (p.dy - a.dy) * chord.dx).abs() /
              chord.distance;
    final polygon = (b - a).distance + (c - b).distance + (d - c).distance;
    if (math.max(distance(b), distance(c)) <= tolerance &&
        polygon - chord.distance <= tolerance) {
      out.add(vg.LineToCommand(d.dx, d.dy));
      return;
    }
    final ab = (a + b) / 2, bc = (b + c) / 2, cd = (c + d) / 2;
    final abc = (ab + bc) / 2, bcd = (bc + cd) / 2, mid = (abc + bcd) / 2;
    cubic(a, ab, abc, mid, depth + 1);
    cubic(mid, bcd, cd, d, depth + 1);
  }

  for (final command in commands) {
    if (command is vg.CubicToCommand) {
      final end = Offset(command.x3, command.y3);
      cubic(
        current,
        Offset(command.x1, command.y1),
        Offset(command.x2, command.y2),
        end,
        0,
      );
      current = end;
    } else {
      out.add(command);
      if (command is vg.MoveToCommand) current = Offset(command.x, command.y);
      if (command is vg.LineToCommand) current = Offset(command.x, command.y);
    }
    if (out.length > 4096) valid = false;
    if (!valid) return null;
  }
  return out;
}
