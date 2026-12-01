import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/processing/connector_pixel_ownership.dart';
import 'package:mbsketch/features/reference_studio/application/processing/artwork_separation_review_image.dart';
import 'package:mbsketch/features/reference_studio/application/processing/artwork_completion_pixels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final color in [
    [255, 180, 0],
    [0, 160, 160],
    [180, 50, 200],
  ]) {
    test(
      'learned connector hue retains adjacent neutral frame and exclusive source ownership $color',
      () {
        const width = 64, height = 48;
        final pixels = Uint8List(width * height * 4);
        for (var n = 0; n < width * height; n++) {
          pixels.setRange(n * 4, n * 4 + 4, [255, 255, 255, 255]);
        }
        for (var y = 3; y < 45; y++) {
          pixels.setRange((y * width + 20) * 4, (y * width + 20) * 4 + 4, [
            20,
            20,
            20,
            255,
          ]);
        }
        for (var x = 2; x < 20; x++) {
          pixels.setRange((20 * width + x) * 4, (20 * width + x) * 4 + 4, [
            ...color,
            255,
          ]);
          pixels.setRange((21 * width + x) * 4, (21 * width + x) * 4 + 4, [
            ...color,
            255,
          ]);
        }
        final owners = assignConnectorPixels((
          pixels: pixels,
          width: width,
          height: height,
          connectors: [const Rect.fromLTWH(0, .3, .4, .4)],
          subjects: [const Rect.fromLTWH(.3125, 0, .6875, 1)],
        ));
        expect(owners, isNotNull);
        for (var y = 3; y < 45; y++) {
          expect(owners![y * width + 20], 0);
        }
        for (var x = 2; x < 20; x++) {
          expect(owners![20 * width + x], 1);
        }
      },
    );
  }
  test('ambiguous neutral junction and overlapping arrow ownership fall back intact', () {
    const width = 64, height = 48;
    final pixels = Uint8List(width * height * 4);
    for (var n = 0; n < width * height; n++) {
      pixels.setRange(n * 4, n * 4 + 4, [255, 255, 255, 255]);
    }
    for (var y = 3; y < 45; y++) {
      pixels.setRange((y * width + 20) * 4, (y * width + 20) * 4 + 4, [
        20,
        20,
        20,
        255,
      ]);
    }
    for (var x = 2; x < 20; x++) {
      pixels.setRange((20 * width + x) * 4, (20 * width + x) * 4 + 4, [
        20,
        20,
        20,
        255,
      ]);
    }
    expect(
      assignConnectorPixels((
        pixels: pixels,
        width: width,
        height: height,
        connectors: [const Rect.fromLTWH(0, .3, .4, .4)],
        subjects: [const Rect.fromLTWH(.3125, 0, .6875, 1)],
      )),
      isNull,
    );
    expect(
      assignConnectorPixels((
        pixels: pixels,
        width: width,
        height: height,
        connectors: [
          const Rect.fromLTWH(0, .3, .4, .4),
          const Rect.fromLTWH(0, .3, .4, .4),
        ],
        subjects: [const Rect.fromLTWH(.5, 0, .5, 1)],
      )),
      isNull,
    );
  });
  test('reported five-arrow source partitions losslessly and retains every dark border pixel in the base', () async {
    final bytes = await File(
      'test/fixtures/independent_timing/without_pub_grouped_arrows.png',
    ).readAsBytes();
    final fixture = jsonDecode(
      await File(
        'test/fixtures/independent_timing/reported_separation_review.json',
      ).readAsString(),
    ) as Map;
    final ids = (fixture['response']['connectors'] as List)
        .cast<String>()
        .toSet();
    final parts = fixture['prompt']['parts'] as List;
    Rect crop(Map p) {
      final v = p['crop'] as List;
      return Rect.fromLTWH(
        (v[0] as num).toDouble(),
        (v[1] as num).toDouble(),
        (v[2] as num).toDouble(),
        (v[3] as num).toDouble(),
      );
    }

    final connectors = [
          for (final p in parts)
            if (ids.contains(p['id'])) crop(p),
        ],
        subjects = [
          for (final p in parts)
            if (!ids.contains(p['id'])) crop(p),
        ];
    final layers = await extractConnectorPixels(
      original: bytes,
      connectors: connectors,
      subjects: subjects,
    );
    expect(layers, isNotNull);
    expect(layers!.length, 6);
    final original = await decodeCompletionImage(bytes);
    try {
      final source = (await original.toByteData(
        format: ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final rebuilt = Uint8List(source.length),
          counts = Uint8List(original.width * original.height);
      for (final layer in layers) {
        final image = await decodeCompletionImage(layer.png);
        try {
          final pixels = (await image.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final left = (layer.crop.left * original.width).round(),
              top = (layer.crop.top * original.height).round();
          for (var y = 0; y < image.height; y++) {
            for (var x = 0; x < image.width; x++) {
              final i = (y * image.width + x) * 4;
              if (pixels[i + 3] == 0) continue;
              final n = (top + y) * original.width + left + x;
              counts[n]++;
              rebuilt.setRange(n * 4, n * 4 + 4, pixels, i);
            }
          }
        } finally {
          image.dispose();
        }
      }
      for (var n = 0; n < counts.length; n++) {
        expect(counts[n], source[n * 4 + 3] == 0 ? 0 : 1);
      }
      expect(rebuilt, source);
      final base = await decodeCompletionImage(layers.first.png);
      try {
        final pixels = (await base.toByteData(format: ImageByteFormat.rawRgba))!
            .buffer
            .asUint8List();
        for (var n = 0; n < counts.length; n++) {
          final i = n * 4;
          if (source[i + 3] > 0 &&
              source[i] < 90 &&
              (source[i] - source[i + 1]).abs() < 12 &&
              (source[i] - source[i + 2]).abs() < 12) {
            expect(pixels.sublist(i, i + 4), source.sublist(i, i + 4));
          }
        }
      } finally {
        base.dispose();
      }
      final sheet = await artworkSeparationReviewImage([
        bytes,
        ...layers.map((l) => l.png),
      ]);
      expect(sheet, isNotEmpty);
    } finally {
      original.dispose();
    }
  });
}
