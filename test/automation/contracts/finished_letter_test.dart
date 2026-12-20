import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/pen_ink.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'finished clipped ink survives scale, seek, recolor and disposal',
    () async {
      final builder = InkMotionBuilder();
      for (final x in [10.0, 28.0]) {
        final rect = Rect.fromLTWH(x, 10, 17, 30);
        builder.add(
          (Path()..addOval(rect)).computeMetrics().first,
          4,
          glyph: Path()..addRect(rect),
        );
      }
      final motion = builder.build()!.lifted;
      final cache = RetainedInkCache();
      addTearDown(cache.dispose);

      Future<Uint8List> render(
        RetainedInkCache target,
        double scale,
        Color color,
        double rotation,
        double p,
      ) async {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder)
          ..translate(4.25, 3.5)
          ..scale(scale)
          ..rotate(rotation);
        target.paint(canvas, motion, p, color, 0, defaultPenInk);
        final picture = recorder.endRecording();
        final image = await picture.toImage(128, 128);
        final pixels = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
        picture.dispose();
        return pixels;
      }

      const red = Color(0xccff0000), blue = Color(0xff0022ff);
      for (final (scale, color, angle, p) in [
        (1.0, red, 0.0, 1.0),
        (1.75, red, 0.0, 1.0),
        (1.75, blue, 0.0, 1.0),
        (1.75, blue, 0.0, .42),
        (1.75, blue, .15, 1.0),
        (1.0, red, 0.0, 1.0),
      ]) {
        final fresh = RetainedInkCache();
        final expected = await render(fresh, scale, color, angle, p);
        fresh.dispose();
        expect(expected.any((v) => v != 0), isTrue);
        for (var i = 0; i < 3; i++) {
          expect(await render(cache, scale, color, angle, p), expected);
        }
      }
      cache.dispose();
      expect(
        await render(cache, 1, red, 0, 1),
        await render(cache, 1, red, 0, 1),
      );
    },
  );
}
