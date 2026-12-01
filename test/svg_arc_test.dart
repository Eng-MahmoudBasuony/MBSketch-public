import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:mbsketch/core/rendering/svg_flattened_path.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('relative arcs and following smooth curves retain parser state', () {
    final a = svgFlattenedPath(
      'M30 90 a50 30 20 0 1 100 0 s10 10 20 0',
      Matrix4.identity(),
    )!;
    final b = svgFlattenedPath(
      'M30 90 A50 30 20 0 1 130 90 C130 90 140 100 150 90',
      Matrix4.identity(),
    )!;
    expect(a.$2, b.$2);
    final m = a.$1.computeMetrics().single, n = b.$1.computeMetrics().single;
    for (var i = 0; i <= 100; i++) {
      expect(
        m.getTangentForOffset(m.length * i / 100)!.position,
        n.getTangentForOffset(n.length * i / 100)!.position,
      );
    }
    expect(m.getTangentForOffset(m.length)!.position, const Offset(150, 90));
  });
  test('zero radii remain a line and coincident arc ends preserve following geometry', () {
    for (final data in [
      'M0 0 A0 10 0 0 1 20 0',
      'M0 0 A10 10 0 0 1 0 0 L20 0',
    ]) {
      final result = svgFlattenedPath(data, Matrix4.identity())!;
      expect(result.$2.single, 20);
      expect(result.$1.computeMetrics().single.length, 20);
    }
  });
}
