import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/hand_contact.dart';
import 'package:mbsketch/core/rendering/writing_clearance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bounds = Rect.fromLTWH(0, 0, 32, 32);
  const red = Color(0xffff0000);
  const blue = Color(0xff0000ff);
  const black = Color(0xff000000);

  Future<Color Function(int, int)> render({
    Color ink = red,
    double scale = 1,
    double? wristEnd,
  }) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    canvas.drawRect(bounds, Paint()..color = black);
    canvas.saveLayer(bounds, Paint());
    canvas.drawRect(const Rect.fromLTWH(0, 8, 28, 16), Paint()..color = ink);
    final count = canvas.getSaveCount();
    compositeContact(canvas, bounds, const Offset(7, 10), (c) {
      final hand = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(const Rect.fromLTWH(3, 2, 20, 28))
        ..addRect(const Rect.fromLTWH(12, 4, 5, 16));
      c.drawPath(hand, Paint()..color = blue);
    }, wristEnd: wristEnd);
    expect(canvas.getSaveCount(), count);
    canvas.restore();
    final picture = recorder.endRecording();
    final size = (32 * scale).round();
    final image = await picture.toImage(size, size);
    final data = await image.toByteData();
    image.dispose();
    picture.dispose();
    return (int x, int y) {
      final index = 4 * ((y * scale).floor() * size + (x * scale).floor());
      return Color.fromARGB(
        255,
        data!.getUint8(index),
        data.getUint8(index + 1),
        data.getUint8(index + 2),
      );
    };
  }

  for (final zoom in [1.0, 2.0]) {
    test('opaque hand covers ink, gaps reveal it at scale $zoom', () async {
      final pixel = await render(scale: zoom);
      expect(pixel(4, 3), blue);
      expect(pixel(14, 5), black);
      expect(pixel(4, 15), blue);
      expect(pixel(7, 10), blue);
      expect(pixel(14, 15), red);
      expect(pixel(25, 15), red);
      expect(pixel(29, 15), black);
    });
  }
  test('partial ink cannot tint the fingers', () async {
    final pixel = await render(ink: const Color(0x80ff0000));
    expect(pixel(4, 15), blue);
    expect(pixel(14, 15).r, closeTo(.5, .01));
    expect(pixel(7, 10), blue);
    expect(pixel(4, 3), blue);
  });
  test('transparent ink does not fade the silhouette', () async {
    final pixel = await render(ink: const Color(0x00ff0000));
    expect(pixel(4, 15), blue);
    expect(pixel(14, 15), black);
  });
  test(
    'cropped forearm softens without fading the nib or erasing ink',
    () async {
      final pixel = await render(wristEnd: 18);
      expect(pixel(7, 10), blue);
      expect(pixel(4, 15), blue);
      expect(pixel(7, 26).b, inExclusiveRange(0.0, 1.0));
      expect(pixel(7, 29), black);
    },
  );
  test('writing favors the open side of a rotated baseline', () {
    const palm = Offset(1, 0);
    double cost(double angle, TextDirection direction, [double baseline = 0]) =>
        writingClearanceCost(palm, angle, baseline, direction);
    const rtl = TextDirection.rtl, ltr = TextDirection.ltr;
    expect(cost(0, ltr), greaterThan(0));
    expect(cost(math.pi / 2, ltr), 0);
    expect(cost(0, rtl, math.pi / 2), 0);
    expect(cost(math.pi / 3, ltr), lessThan(cost(math.pi / 3, rtl)));
    expect(cost(2 * math.pi / 3, rtl), lessThan(cost(2 * math.pi / 3, ltr)));
  });
}
