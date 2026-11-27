import 'package:flutter_test/flutter_test.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as vg;

// Independent dense Bezier sampling, not the production length estimator.
double sampledLength(vg.Point start, vg.CubicToCommand c) {
  var previous = start, length = 0.0;
  for (var i = 1; i <= 4096; i++) {
    final t = i / 4096, u = 1 - t;
    final point = vg.Point(
      u * u * u * start.x +
          3 * u * u * t * c.x1 +
          3 * u * t * t * c.x2 +
          t * t * t * c.x3,
      u * u * u * start.y +
          3 * u * u * t * c.y1 +
          3 * u * t * t * c.y2 +
          t * t * t * c.y3,
    );
    length += vg.Point.distance(previous, point);
    previous = point;
  }
  return length;
}

void main() {
  test('curved dash segments have requested arc length', () {
    final path = vg.parseSvgPathData('M10 20 C180 -20 -50 200 200 160');
    final dashed = path.dashed([13, 7]);
    var point = vg.Point(10, 20), count = 0;
    for (final command in dashed.commands) {
      if (command is vg.MoveToCommand) point = vg.Point(command.x, command.y);
      if (command is vg.CubicToCommand) {
        final length = sampledLength(point, command);
        if (command.endPoint == const vg.Point(200, 160)) {
          expect(length, lessThanOrEqualTo(13.001));
        } else {
          expect(length, closeTo(13, .001));
        }
        point = command.endPoint;
        count++;
      }
    }
    expect(count, greaterThan(5));
  });
}
