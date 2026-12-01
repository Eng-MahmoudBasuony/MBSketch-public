import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/raster_artwork.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../output_variants/application/output_scene_snapshot.dart';
import '../../domain/reference_document.dart';
import '../ports/reference_vectorizer.dart';

// Conservative missing-ink detection on the existing 1024px analysis snapshot.
// Ignore pale paper/marker variation and allow a neighbouring antialias pixel.
const directorStrongInkContrast = .25;
const directorRetainedInkContrast = .1;
const directorMissingInkLimit = .02;
const directorSourceColorTolerance = .25;

class IllustrationIntegrity {
  const IllustrationIntegrity(this.art, this.vectorizer);
  final ArtworkStore art;
  final ReferenceVectorizer vectorizer;

  Future<({Scene scene, bool intactFallback, double missingInk})> prepare({
    required DoodleProject project,
    required ReferenceBoard board,
    required Scene separated,
    required bool Function() active,
  }) async {
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    if (board.editableScene != null) {
      check();
      // Native boards are already separate ordinary graphics. Never trace the
      // preview PNG and discard their editable source lettering.
      final expected = board.toScene(project.settings.size, '').graphics;
      if (separated.graphics.length != expected.length ||
          expected.indexed.any(
            (item) =>
                jsonEncode(item.$2.toJson()) !=
                jsonEncode(separated.graphics[item.$1].toJson()),
          )) {
        throw const FormatException('Native technical artwork needs review.');
      }
      return (scene: separated, intactFallback: false, missingInk: 0.0);
    }
    final original = board.copyWith(parts: const [], clearWholeSvg: true);
    final intact = original.toScene(project.settings.size, '');
    final originalBytes = base64Decode(board.image!);
    // Do not judge raster interpolation against a sharper vector at a scale
    // larger than the approved source image actually contains.
    final nativeWidth = math.max(
      1,
      (project.settings.size.width *
              rasterDimensions(originalBytes).width /
              intact.graphics.single.width)
          .round(),
    );
    final snapshot = OutputSceneSnapshot(art);
    Future<({Uint8List pixels, int width})> capture(Scene scene) async {
      check();
      final png = await snapshot.capture(project.copyWith(scenes: [scene]), 0);
      check();
      final codec = await instantiateImageCodec(
        png,
        targetWidth: math.min(rasterDimensions(png).width.round(), nativeWidth),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final data = (await image.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!;
          return (
            pixels: data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            ),
            width: image.width,
          );
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }

    final expected = await capture(intact);
    final background = await capture(Scene());
    Future<double> missing(Scene scene) async => compute(_missingInk, (
      expected: expected.pixels,
      actual: (await capture(scene)).pixels,
      background: background.pixels,
      width: expected.width,
    ));
    final fraction = await missing(separated);
    check();
    if (fraction <= directorMissingInkLimit) {
      return (scene: separated, intactFallback: false, missingInk: fraction);
    }
    // Preserve the approved image; do not ask image generation to replace it.
    // Trace the intact board through the existing converter for pen animation.
    final svg = await vectorizer.trace(originalBytes);
    check();
    final recovered = original
        .copyWith(wholeSvg: svg)
        .toScene(project.settings.size, '')
        .copyWith(sourceJson: separated.sourceJson);
    final remaining = await missing(recovered);
    check();
    if (remaining > directorMissingInkLimit) {
      throw const FormatException(
        'Artwork preparation lost visible details. The original project was kept.',
      );
    }
    return (scene: recovered, intactFallback: true, missingInk: fraction);
  }
}

double _missingInk(
  ({Uint8List expected, Uint8List actual, Uint8List background, int width})
  input,
) {
  final a = input.expected,
      b = input.actual,
      bg = input.background,
      width = input.width;
  if (a.length != b.length ||
      a.length != bg.length ||
      width <= 0 ||
      a.length % (width * 4) != 0) {
    throw const FormatException('Invalid artwork comparison.');
  }
  final height = a.length ~/ 4 ~/ width;
  double contrast(Uint8List bytes, int p) {
    var difference = 0;
    for (var c = 0; c < 4; c++) {
      final value = (bytes[p + c] - bg[p + c]).abs();
      if (value > difference) difference = value;
    }
    return difference / 255;
  }

  bool matches(int expected, int actual) {
    for (var c = 0; c < 4; c++) {
      if ((a[expected + c] - b[actual + c]).abs() / 255 >
          directorSourceColorTolerance) {
        return false;
      }
    }
    return true;
  }

  var ink = 0, missing = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final p = (y * width + x) * 4;
      if (contrast(a, p) < directorStrongInkContrast) continue;
      ink++;
      var covered = false;
      for (var dy = -1; dy <= 1 && !covered; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx >= 0 &&
              xx < width &&
              yy >= 0 &&
              yy < height &&
              contrast(b, (yy * width + xx) * 4) >=
                  directorRetainedInkContrast &&
              matches(p, (yy * width + xx) * 4)) {
            covered = true;
            break;
          }
        }
      }
      if (!covered) missing++;
    }
  }
  return ink == 0 ? 0 : missing / ink;
}

typedef DirectorBoardIntegrity = IllustrationIntegrity;
