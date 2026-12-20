import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';

const _side = 160;
const _blue = Color(0x990036cc);

PathMetric _line(double x) =>
    (Path()
          ..moveTo(x, 20)
          ..lineTo(x, 140))
        .computeMetrics()
        .single;

InkMotion _stroke({bool reverse = false, Path? glyph}) {
  final builder = InkMotionBuilder();
  builder.add(_line(80), 20, reverse: reverse, glyph: glyph);
  return builder.build()!;
}

Future<Uint8List> _render(
  InkMotion motion,
  double p, {
  double? angle = 0,
  bool retain = false,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final tip = motion.paintAt(
    canvas,
    p,
    _blue,
    pressureRotation: angle,
    retainPressure: retain,
  );
  expect(tip, motion.at(p));
  final picture = recorder.endRecording();
  final image = await picture.toImage(_side, _side);
  try {
    final data = await image.toByteData(
      format: ImageByteFormat.rawStraightRgba,
    );
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

int _alpha(Uint8List pixels, int x, int y) => pixels[(y * _side + x) * 4 + 3];
int _width(Uint8List pixels, int y) => List.generate(
  _side,
  (x) => _alpha(pixels, x, y),
).where((v) => v > 20).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('finished ink keeps the loaded stroke and earlier dry pixels', () async {
    final motion = _stroke();
    final down = await _render(motion, 1, retain: true);
    final up = await _render(motion, 1, angle: math.pi, retain: true);
    final partial = await _render(motion, .8, retain: true);
    expect(_width(down, 75), greaterThan(_width(up, 75)));
    expect(_alpha(down, 80, 75), greaterThan(_alpha(up, 80, 75)));
    expect(_alpha(down, 80, 75), lessThanOrEqualTo(153));
    expect(_width(down, 75), _width(partial, 75));
    expect(_alpha(down, 80, 75), _alpha(partial, 80, 75));
  });
  test(
    'a loaded stroke is wider and denser with the same source color',
    () async {
      final motion = _stroke();
      final down = await _render(motion, .5);
      final up = await _render(motion, .5, angle: math.pi);
      expect(_width(down, 75), greaterThan(_width(up, 75)));
      expect(_alpha(down, 80, 75), greaterThan(_alpha(up, 80, 75)));
      for (final pixels in [up, down]) {
        final i = (75 * _side + 80) * 4;
        expect(pixels[i + 2], closeTo(204, 3));
        expect(pixels[i + 3], lessThanOrEqualTo(153));
        expect(_alpha(pixels, 80, 95), 0);
      }
    },
  );

  test(
    'reverse starts at the far end and settles to the original stroke',
    () async {
      final motion = _stroke(reverse: true);
      final active = await _render(motion, .5);
      expect(_alpha(active, 80, 120), isPositive);
      expect(_alpha(active, 80, 50), 0);
      expect(
        await _render(motion, 1),
        orderedEquals(await _render(motion, 1, angle: null)),
      );
    },
  );

  test(
    'letter counters and glyph edges stay clear at every pressure',
    () async {
      final glyph = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(const Rect.fromLTRB(75, 20, 85, 140))
        ..addRect(const Rect.fromLTRB(78, 50, 82, 63));
      final motion = _stroke(glyph: glyph);
      final pixels = await _render(motion, .72);
      expect(_alpha(pixels, 80, 57), 0);
      expect(_alpha(pixels, 73, 80), 0);
      expect(_alpha(pixels, 80, 80), isPositive);
      expect(
        await _render(motion, 1),
        orderedEquals(await _render(motion, 1, angle: null)),
      );
    },
  );

  test('travel leaves no bridge and seeking reproduces the same ink', () async {
    final builder = InkMotionBuilder();
    builder.add(_line(25), 10, seconds: 1);
    builder.add(_line(130), 10, seconds: 1, transferSeconds: 1);
    final motion = builder.build()!;
    final earlier = await _render(motion, .22);
    final travel = await _render(motion, .5);
    expect(_alpha(travel, 80, 80), 0);
    expect(_alpha(travel, 130, 40), 0);
    expect(_alpha(travel, 25, 80), 153);
    expect(await _render(motion, .22), orderedEquals(earlier));
  });
}
