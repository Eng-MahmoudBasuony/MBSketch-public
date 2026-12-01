import '../../domain/artwork_completion_alignment.dart';

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, listEquals;

import 'dart:ui' as ui;

/// A repair mask is explicit user intent, never inferred from transparency.
bool validRepairRegion(ui.Rect region) =>
    [
      region.left,
      region.top,
      region.right,
      region.bottom,
    ].every((v) => v.isFinite && v >= 0 && v <= 1) &&
    region.width > 0 &&
    region.height > 0;

Uint8List mergeRepairPixels(
  Uint8List original,
  Uint8List candidate,
  int width,
  int height,
  ui.Rect region, {
  bool protectExisting = true,
}) {
  if (!validRepairRegion(region) ||
      width <= 0 ||
      height <= 0 ||
      original.length != width * height * 4 ||
      candidate.length != original.length) {
    throw const FormatException('Invalid repair pixels');
  }
  final result = Uint8List.fromList(original);
  // Pixel centers define the mask consistently in preview and composition.
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (region.contains(ui.Offset((x + .5) / width, (y + .5) / height))) {
        final p = (y * width + x) * 4;
        // Existing ink, antialiasing and intentional white fills are protected.
        if (protectExisting && original[p + 3] != 0) {
          continue;
        }
        result.setRange(p, p + 4, candidate, p);
      }
    }
  }
  return result;
}

// Bound decoded memory before decoding untrusted service or project images.
const completionWholeRegion = ui.Rect.fromLTWH(0, 0, 1, 1);
const completionPixelLimit = 4 * 1024 * 1024;
const completionEncodedLimit = 16 * 1024 * 1024;
// Allow small provider aspect rounding; larger changes require a new proposal.
// Provider presets can differ slightly from a cutout aspect. Content anchors
// must validate alignment after resampling; aspect alone is never acceptance.
const completionAspectTolerance = .1;

Future<ui.Image> decodeCompletionImage(Uint8List bytes) async {
  if (bytes.isEmpty || bytes.length > completionEncodedLimit) {
    throw const FormatException('Repair image exceeds the size limit');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    if (descriptor.width * descriptor.height > completionPixelLimit) {
      throw const FormatException('Repair image exceeds the size limit');
    }
    codec = await descriptor.instantiateCodec();
    return (await codec.getNextFrame()).image;
  } finally {
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}

Future<Uint8List> encodeCompletionImage(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();

Future<Uint8List> composeRepair(
  Uint8List original,
  Uint8List candidate,
  ui.Rect region, {
  bool protectExisting = true,
}) async {
  final source = await decodeCompletionImage(original);
  ui.Image? proposed;
  ui.Image? scaled;
  try {
    proposed = await decodeCompletionImage(candidate);
    // Misregistered geometry is rejected rather than stretched into approved art.
    if ((source.width / source.height / (proposed.width / proposed.height) - 1)
            .abs() >
        completionAspectTolerance) {
      throw const FormatException(
        'Repair aspect ratio changed. Retry with matching dimensions.',
      );
    }
    if (proposed.width != source.width || proposed.height != source.height) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        proposed,
        ui.Rect.fromLTWH(
          0,
          0,
          proposed.width.toDouble(),
          proposed.height.toDouble(),
        ),
        ui.Rect.fromLTWH(
          0,
          0,
          source.width.toDouble(),
          source.height.toDouble(),
        ),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
      final picture = recorder.endRecording();
      try {
        scaled = await picture.toImage(source.width, source.height);
      } finally {
        picture.dispose();
      }
    }
    final a = (await source.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final b = (await (scaled ?? proposed).toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!.buffer.asUint8List();
    if (!_hasTransparency(b)) {
      throw const FormatException(
        'Repair must retain a transparent background',
      );
    }
    final pixels = await compute(_mergeRepair, (
      a,
      b,
      source.width,
      source.height,
      region,
      protectExisting,
    ));
    if (listEquals(a, pixels)) {
      throw const FormatException('Repair made no changes');
    }
    final result = await _imageFromPixels(pixels, source.width, source.height);
    try {
      return await encodeCompletionImage(result);
    } finally {
      result.dispose();
    }
  } finally {
    scaled?.dispose();
    proposed?.dispose();
    source.dispose();
  }
}

Future<ui.Image> _imageFromPixels(
  Uint8List pixels,
  int width,
  int height,
) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
  }
}

/// Trace only newly filled transparent pixels, leaving approved SVG paths intact.
Future<Uint8List> repairAddition(
  Uint8List original,
  Uint8List completed, {
  ui.Rect? replaceRegion,
}) async {
  final source = await decodeCompletionImage(original);
  ui.Image? result;
  try {
    result = await decodeCompletionImage(completed);
    if (source.width != result.width || source.height != result.height) {
      throw const FormatException('Repair dimensions changed');
    }
    final a = (await source.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final b = (await result.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    for (var p = 0; p < a.length; p += 4) {
      if (replaceRegion == null
          ? a[p + 3] != 0
          : !replaceRegion.contains(
              ui.Offset(
                (p ~/ 4 % source.width + .5) / source.width,
                (p ~/ 4 ~/ source.width + .5) / source.height,
              ),
            )) {
        b.fillRange(p, p + 4, 0);
      }
    }
    final image = await _imageFromPixels(b, source.width, source.height);
    try {
      return await encodeCompletionImage(image);
    } finally {
      image.dispose();
    }
  } finally {
    source.dispose();
    result?.dispose();
  }
}

Uint8List _mergeRepair((Uint8List, Uint8List, int, int, ui.Rect, bool) input) =>
    mergeRepairPixels(
      input.$1,
      alignedRepairPixels(input.$1, input.$2, input.$3, input.$4),
      input.$3,
      input.$4,
      input.$5,
      protectExisting: input.$6,
    );

bool _hasTransparency(Uint8List pixels) {
  for (var i = 3; i < pixels.length; i += 4) {
    if (pixels[i] < 255) return true;
  }
  return false;
}
