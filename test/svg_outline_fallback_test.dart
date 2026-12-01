import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:mbsketch/core/rendering/svg_outline_flattening.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as vg;

void main() {
  test('unbounded dash work and nonfinite scaled offsets retain original SVG', () {
    for (final attrs in [
      'stroke-dasharray=".00000001 .00000001"',
      'stroke-dasharray="2 3" stroke-dashoffset="1e308"',
    ]) {
      final source =
          '<svg width="300" height="200"><path d="M20 20C20 80 100 80 100 20" fill="none" stroke="black" stroke-width="12" transform="scale(2 1)" $attrs/></svg>';
      expect(resolveWpfStraightJoins(source), source);
    }
  });
  test('curve flattening has a finite work budget and retains endpoints', () {
    final path = vg
        .parseSvgPathData('M0 0C0 100 100 100 100 0')
        .commands
        .toList();
    final result = flattenOutlineCommands(path, tolerance: .005)!;
    final end = result.last as vg.LineToCommand;
    expect(end.x, 100);
    expect(end.y, 0);
    expect(result.length, lessThan(4097));
    expect(flattenOutlineCommands(path, tolerance: double.nan), isNull);
    expect(flattenOutlineCommands(path, tolerance: 1e-100), isNull);
  });
}
