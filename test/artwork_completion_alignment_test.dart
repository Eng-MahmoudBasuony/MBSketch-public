import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/artwork_completion_alignment.dart';

void main() {
  Uint8List fixture(int width, int height, {int dx = 0, int dy = 0}) {
    final pixels = Uint8List(width * height * 4);
    void ink(int x, int y) {
      x += dx;
      y += dy;
      if (x >= 0 && y >= 0 && x < width && y < height) {
        pixels[(y * width + x) * 4 + 3] = 255;
      }
    }

    for (var x = 9; x < 54; x++) {
      ink(x, 7);
      ink(x, 36);
    }
    for (var y = 7; y < 37; y++) {
      ink(9, y);
      ink(53, y);
    }
    for (var x = 17; x < 39; x++) {
      ink(x, 17);
    }
    for (var y = 20; y < 30; y++) {
      ink(25, y);
      ink(40, y);
    }
    return pixels;
  }

  test('known ink anchors retain identity or register a small provider translation', () {
    final source = fixture(64, 48);
    expect(registerRepairPixels(source, source, 64, 48), (
      sx: 1.0,
      sy: 1.0,
      dx: 0.0,
      dy: 0.0,
    ));
    final translated = registerRepairPixels(
      source,
      fixture(64, 48, dx: 2, dy: -1),
      64,
      48,
    );
    expect(translated.dx, closeTo(-2, 1));
    expect(translated.dy, closeTo(1, 1));
    expect(translated.sx, closeTo(1, .03));
    expect(translated.sy, closeTo(1, .03));
  });
  test('unknown content, insufficient anchors or invalid buffers cannot pass registration', () {
    final source = fixture(64, 48);
    expect(
      () => registerRepairPixels(source, Uint8List(source.length), 64, 48),
      throwsFormatException,
    );
    expect(
      () => registerRepairPixels(Uint8List(source.length), source, 64, 48),
      throwsFormatException,
    );
    expect(
      () => registerRepairPixels(source, Uint8List(1), 64, 48),
      throwsFormatException,
    );
  });
}
