import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_background.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_surfaces.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('actual overlapping folder fixture keeps pale file lettering off the parent context', () async {
    final metadata = jsonDecode(
      await File('test/fixtures/reference_context/parts.json').readAsString(),
    ) as Map;
    final bytes = await File(
      'test/fixtures/reference_context/local-workspace.png',
    ).readAsBytes();
    expect(sha256.convert(bytes).toString(), metadata['imageSHA256']);
    final parts = (metadata['parts'] as List)
        .map((p) => ReferencePart.fromJson(Map<String, dynamic>.from(p)))
        .toList();
    final codec = await instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    try {
      final raw = (await image.toByteData(
        format: ImageByteFormat.rawStraightRgba,
      ))!.buffer.asUint8List();
      final pixels = clearExteriorPaper({
        'pixels': raw,
        'width': image.width,
        'height': image.height,
      });
      final input = <String, Object>{
        'pixels': pixels,
        'width': image.width,
        'height': image.height,
        'crops': parts.map((p) => p.crop).toList(),
        'ids': parts.map((p) => p.id).toList(),
        'automatic': parts.map((p) => p.automaticContours).toList(),
        'masks': [
          for (final p in parts)
            [
              for (final loop in p.contours)
                [
                  for (final point in loop)
                    Offset(
                      p.crop.left + point.dx * p.crop.width,
                      p.crop.top + point.dy * p.crop.height,
                    ),
                ],
            ],
        ],
      };
      final owners = completeAutomaticCutoutOwnership(input);
      final surfaces = referenceSurfaces({...input, 'owners': owners});
      final painted = surfaces['surfaceOwners'] as Int16List;
      final colors = surfaces['surfaceColors'] as Uint8List;
      final replace = surfaces['surfaceReplace'] as Uint8List;
      final parent = parts.indexWhere((p) => p.id == 'parent-context');
      expect(parent, greaterThanOrEqualTo(0));
      final overlapping = {
        for (final (i, p) in parts.indexed)
          if (i != parent &&
              parts[parent].crop.overlaps(p.crop) &&
              !(parts[parent].crop.contains(p.crop.topLeft) &&
                  parts[parent].crop.contains(p.crop.bottomRight)))
            i,
      };
      var verified = 0;
      for (var n = 0; n < owners.length; n++) {
        final i = n * 4;
        final r = pixels[i],
            g = pixels[i + 1],
            b = pixels[i + 2],
            a = pixels[i + 3];
        final low = r < g ? (r < b ? r : b) : (g < b ? g : b);
        final high = r > g ? (r > b ? r : b) : (g > b ? g : b);
        if (overlapping.contains(owners[n]) &&
            a > 0 &&
            high - low <= 12 &&
            high < 238 &&
            low * a / 255 + 255 - a >= 210 &&
            parts[parent].crop.contains(
              Offset(
                (n % image.width + .5) / image.width,
                (n ~/ image.width + .5) / image.height,
              ),
            )) {
          verified++;
          // A neutral reconstructed backing fill is legitimate. The failure
          // is an unchanged copy of a foreground ink sample, not the presence
          // of any parent underpainting below the foreground's future slot.
          final copiedSource =
              painted[n] == parent &&
              replace[n] == 0 &&
              colors[i] == (r * a / 255).round() &&
              colors[i + 1] == (g * a / 255).round() &&
              colors[i + 2] == (b * a / 255).round() &&
              colors[i + 3] == a;
          expect(
            copiedSource,
            false,
            reason: 'Copied foreground ink at source pixel $n',
          );
        }
      }
      expect(verified, greaterThan(1000));
    } finally {
      image.dispose();
    }
  });
}
