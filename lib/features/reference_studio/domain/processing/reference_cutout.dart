import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;

import '../reference_cutout_geometry.dart';

export '../reference_cutout_geometry.dart';

export 'cutout_ink_completion.dart';
export 'cutout_ownership.dart';

Future<Uint8List> isolateReferencePixels(
  Uint8List png,
  List<List<Offset>> contours,
) async {
  if (contours.isEmpty) return png;
  final codec = await instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.clipPath(
    cutoutPath(contours, Size(image.width.toDouble(), image.height.toDouble())),
  );
  canvas.drawImage(image, Offset.zero, Paint());
  final picture = recorder.endRecording();
  try {
    final isolated = await picture.toImage(image.width, image.height);
    try {
      return (await isolated.toByteData(format: ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      isolated.dispose();
    }
  } finally {
    picture.dispose();
    image.dispose();
  }
}

/// Apply joint ownership to existing cutout pixels without resampling colours.
Future<Uint8List> applyCutoutOwnership(
  Uint8List png,
  Rect crop,
  Int16List owners,
  int label,
  int boardWidth,
  int boardHeight, {
  Uint8List? unmasked,
  Map<String, Object>? surfaces,
}) async {
  final codec = await instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final raw = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
    Uint8List? sourcePixels;
    if (unmasked != null) {
      final sourceCodec = await instantiateImageCodec(unmasked);
      final source = (await sourceCodec.getNextFrame()).image;
      sourceCodec.dispose();
      try {
        if (source.width != image.width || source.height != image.height) {
          throw const FormatException('Cutout size mismatch');
        }
        sourcePixels = (await source.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
      } finally {
        source.dispose();
      }
    }
    final pixels = await compute(_ownedPixels, <String, Object>{
      ...?surfaces,
      'source': ?sourcePixels,
      'pixels': raw.buffer.asUint8List(),
      'width': image.width,
      'height': image.height,
      'crop': crop,
      'owners': owners,
      'label': label,
      'boardWidth': boardWidth,
      'boardHeight': boardHeight,
    });
    final ready = Completer<Image>();
    decodeImageFromPixels(
      pixels,
      image.width,
      image.height,
      PixelFormat.rgba8888,
      ready.complete,
    );
    final output = await ready.future;
    try {
      return (await output.toByteData(format: ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      output.dispose();
    }
  } finally {
    image.dispose();
  }
}

Uint8List _ownedPixels(Map<String, Object> input) {
  final pixels = input['pixels'] as Uint8List;
  final width = input['width'] as int, height = input['height'] as int;
  final boardWidth = input['boardWidth'] as int,
      boardHeight = input['boardHeight'] as int;
  final crop = input['crop'] as Rect, owners = input['owners'] as Int16List;
  final label = input['label'] as int;
  final source = input['source'] as Uint8List?;
  final surfaceOwners = input['surfaceOwners'] as Int16List?;
  final surfaceColors = input['surfaceColors'] as Uint8List?;
  final surfaceReplace = input['surfaceReplace'] as Uint8List?;
  for (var y = 0; y < height; y++) {
    final by = ((crop.top + (y + .5) / height * crop.height) * boardHeight)
        .floor()
        .clamp(0, boardHeight - 1);
    for (var x = 0; x < width; x++) {
      final bx = ((crop.left + (x + .5) / width * crop.width) * boardWidth)
          .floor()
          .clamp(0, boardWidth - 1);
      final boardIndex = by * boardWidth + bx;
      if (owners[boardIndex] == label && source != null) {
        final n = (y * width + x) * 4;
        pixels.setRange(n, n + 4, source, n);
      } else if (owners[by * boardWidth + bx] >= 0 &&
          owners[by * boardWidth + bx] != label) {
        final n = (y * width + x) * 4;
        pixels.fillRange(n, n + 4, 0);
      }
      if (surfaceOwners?[boardIndex] == label &&
          surfaceReplace?[boardIndex] == 1 &&
          surfaceColors != null) {
        final n = (y * width + x) * 4;
        pixels.setRange(n, n + 4, surfaceColors, boardIndex * 4);
      }
      if (surfaceOwners?[boardIndex] == label &&
          surfaceColors != null &&
          owners[boardIndex] != label) {
        final n = (y * width + x) * 4, alpha = pixels[n + 3];
        for (var c = 0; c < 3; c++) {
          pixels[n + c] =
              (pixels[n + c] +
                      surfaceColors[boardIndex * 4 + c] * (255 - alpha) / 255)
                  .round()
                  .clamp(0, 255);
        }
        pixels[n + 3] =
            (alpha + surfaceColors[boardIndex * 4 + 3] * (255 - alpha) / 255)
                .round();
      }
    }
  }
  return pixels;
}
