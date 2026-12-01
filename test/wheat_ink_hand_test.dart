import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'wheat ink hand has real alpha, an opaque nib, and stable saved IDs',
    () async {
      for (var id = 0; id < 13; id++) {
        expect(
          ProjectSettings.fromJson(ProjectSettings(hand: id).toJson()).hand,
          id,
        );
      }
      expect(additionalHands[6].asset, 'ink-pen-wheat-right-v2');
      final bytes = await rootBundle.load(
        'assets/hands/ink-pen-wheat-right-v2.png',
      );
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      final rgba = (await image.toByteData())!;
      int alpha(int x, int y) => rgba.getUint8((y * image.width + x) * 4 + 3);
      expect(image.width, 1536);
      expect(image.height, 1024);
      for (final point in [
        const ui.Offset(0, 0),
        const ui.Offset(200, 600),
        const ui.Offset(1100, 100),
        const ui.Offset(100, 950),
      ]) {
        expect(alpha(point.dx.toInt(), point.dy.toInt()), 0);
      }
      expect(alpha(800, 500), 255);
      final tip = additionalHands[6].tip;
      expect(alpha(tip.dx.toInt(), tip.dy.toInt()), 255);
      final rect = additionalHands[6].placement(const ui.Offset(100, 100));
      expect(rect.topLeft + tip * .3, const ui.Offset(100, 100));
      // The forearm rises from below the nib, rather than entering from right.
      expect(tip.dy, lessThan(50));
      expect(alpha(900, 1000), 255);
      expect(alpha(1450, 900), 0);
      var left = image.width, top = image.height, right = 0, bottom = 0;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          if (alpha(x, y) < 128) continue;
          if (x < left) left = x;
          if (x > right) right = x;
          if (y < top) top = y;
          if (y > bottom) bottom = y;
        }
      }
      expect(bottom - top, greaterThan((right - left) * 1.6));
      image.dispose();
      codec.dispose();
    },
  );
  test('other hand assets and anchors retain their established placement', () {
    const assets = [
      'fineliner-light-right-v1',
      'front-black-marker-right-v1',
      'hand-writing-marker',
      'marker-blue-right-v1',
      'marker-dark-right-v1',
      'technical-pen-wheat-right-v1',
    ];
    const tips = [
      ui.Offset(231, 582),
      ui.Offset(579, 47),
      ui.Offset(250, 111),
      ui.Offset(294, 583),
      ui.Offset(179, 665),
      ui.Offset(176, 499),
    ];
    for (var i = 0; i < assets.length; i++) {
      expect(additionalHands[i].asset, assets[i]);
      expect(additionalHands[i].tip, tips[i]);
    }
  });
}
