import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/pen_ink.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';

InkMotion _motion({double shift = 0}) {
  final builder = InkMotionBuilder();
  final clip = Path()..addOval(const Rect.fromLTWH(6, 4, 96, 94));
  for (var i = 0; i < 5; i++) {
    final y = 12.0 + 18 * i + shift;
    final path = Path()
      ..moveTo(4, y)
      ..cubicTo(40, y + 28, 65, y - 28, 105, y);
    builder.add(
      path.computeMetrics().single,
      9,
      reverse: i.isOdd,
      glyph: i < 2 ? clip : null,
      color: i == 3 ? 0x884411ee : null,
    );
  }
  return builder.build()!;
}

Future<Uint8List> _pixels(
  InkMotion motion,
  double progress,
  PenInk ink, {
  RetainedInkCache? cache,
  Color color = const Color(0xabff8833),
  double rotation = 0,
  double scale = 1,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);
  final tip = cache == null
      ? motion.paintAt(
          canvas,
          progress,
          color,
          pressureRotation: rotation,
          retainPressure: true,
          penInk: ink,
        )
      : cache.paint(canvas, motion, progress, color, rotation, ink);
  if (cache != null && progress >= 1) {
    expect(tip, isNull);
  } else if (cache != null) {
    final scratch = PictureRecorder();
    final expected = motion.paintAt(
      Canvas(scratch),
      progress,
      color,
      pressureRotation: rotation,
      retainPressure: true,
      penInk: ink,
    );
    scratch.endRecording().dispose();
    expect(tip, expected);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(176, 176);
  picture.dispose();
  try {
    return (await image.toByteData())!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final style in PenStyle.values) {
    test(
      '$style replays completed strokes across seeks, lifts and zoom',
      () async {
        final motion = _motion();
        final cache = RetainedInkCache();
        addTearDown(cache.dispose);
        final ink = (style: style, strength: 85);
        for (final time in [0.0, .39, .62, .97, 1.0, .28, .94, .62, 1.0]) {
          final scale = time > .9 ? 1.5 : 1.0;
          final expected = await _pixels(motion, time, ink, scale: scale);
          expect(
            await _pixels(motion, time, ink, scale: scale, cache: cache),
            expected,
          );
        }
      },
    );
  }
  test(
    'warm cache respects appearance, geometry and direct seeks to end',
    () async {
      final cache = RetainedInkCache();
      addTearDown(cache.dispose);
      final motion = _motion();
      const brush = (style: PenStyle.brush, strength: 100);
      const soft = (style: PenStyle.brush, strength: 30);
      const red = Color(0xffcc2233), blue = Color(0xff0077ff);
      for (final (path, ink, color, rotation) in [
        (motion, defaultPenInk, red, 0.0),
        (motion, brush, red, 0.0),
        (motion, soft, red, 0.0),
        (motion, soft, blue, 0.0),
        (motion, soft, blue, 1.2),
        (_motion(shift: 3), soft, blue, 1.2),
      ]) {
        for (final t in [1.0, .8, .9, 1.0]) {
          final uncached = await _pixels(
            path,
            t,
            ink,
            color: color,
            rotation: rotation,
          );
          expect(
            await _pixels(
              path,
              t,
              ink,
              color: color,
              rotation: rotation,
              cache: cache,
            ),
            uncached,
          );
        }
      }
    },
  );
}
