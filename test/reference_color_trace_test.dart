import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_color_trace.dart';
import 'package:xml/xml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'fine texture and single-pixel details survive as vector paths',
    () async {
      const width = 80, height = 64;
      final pixels = Uint8List(width * height * 4);
      for (var n = 0; n < width * height; n++) {
        pixels.setRange(n * 4, n * 4 + 4, [
          (n * 17) % 256,
          (n * 43 + n ~/ width) % 256,
          (n * 71) % 256,
          255,
        ]);
      }
      final copy = Uint8List.fromList(pixels);
      final color = traceColorPixels({
        'pixels': pixels,
        'width': width,
        'height': height,
      });
      expect(
        XmlDocument.parse(color).findAllElements('path').length,
        greaterThan(1000),
      );
      const pen = '<svg><path d="M1 1L60 40" fill="none"/></svg>';
      final combined = combineLocalTrace({'color': color, 'pen': pen});
      expect(combined, isNot(contains('<image')));
      expect(combined, isNot(contains('base64')));
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final art = await store.load(Graphic(svg: combined));
      expect(art.metrics.length, 1);
      expect(art.isRaster, false);
      final image = await art.picture.toImage(width, height);
      final actual = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      for (var i = 0; i < pixels.length; i++) {
        expect(
          (actual[i] - pixels[i]).abs(),
          lessThanOrEqualTo(2),
          reason: 'channel $i',
        );
      }
      expect(pixels, copy);
      image.dispose();
    },
  );
  test('large detailed colour batches retain partial opacity', () async {
    final paths = List.filled(
      20001,
      '<path fill="#ff0000" d="M0 0h2v2h-2Z"/>',
    ).join();
    final color =
        '<svg xmlns="http://www.w3.org/2000/svg" width="2" height="2" data-mbsketch-color-trace="pixel-boundary-v1">$paths<path fill="#0000ff" fill-opacity="0.5" d="M0 0h2v2h-2Z"/></svg>';
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(
      Graphic(
        svg: combineLocalTrace({
          'color': color,
          'pen': '<svg><path d="M0 0L2 2"/></svg>',
        }),
      ),
    );
    final image = await art.picture.toImage(2, 2);
    final rgba = (await image.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    expect(rgba[0], closeTo(127.5, 0.5));
    expect(rgba[1], 0);
    expect(rgba[2], closeTo(127.5, 0.5));
    expect(rgba[3], 255);
    image.dispose();
  });
  test(
    'same-colour runs merge without losing transparent gaps or enclosed whites',
    () async {
      const width = 20, height = 20;
      final pixels = Uint8List(width * height * 4);
      for (var y = 2; y < 18; y++) {
        for (var x = 2; x < 18; x++) {
          final white = x > 4 && x < 15 && y > 4 && y < 15;
          pixels.setRange(
            (y * width + x) * 4,
            (y * width + x) * 4 + 4,
            white ? [255, 255, 255, 255] : [20, 40, 80, 255],
          );
        }
      }
      pixels.setRange(0, 4, [80, 120, 160, 128]);
      final svg = traceColorPixels({
        'pixels': pixels,
        'width': width,
        'height': height,
      });
      expect(XmlDocument.parse(svg).findAllElements('path').length, 3);
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final art = await store.load(
        Graphic(
          svg: combineLocalTrace({
            'color': svg,
            'pen': '<svg><path d="M2 2L18 18"/></svg>',
          }),
        ),
      );
      final image = await art.picture.toImage(width, height);
      final raw = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      expect(raw.sublist(0, 4), [40, 60, 80, 128]);
      expect(raw.sublist(4, 8), [0, 0, 0, 0]);
      expect(raw.sublist((10 * width + 10) * 4, (10 * width + 10) * 4 + 4), [
        255,
        255,
        255,
        255,
      ]);
      image.dispose();
    },
  );
}
