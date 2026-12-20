import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/rendering/artwork.dart';
import '../drawing_style.dart';
import '../validated_path.dart';
import 'local_parts.dart';
import 'trace_part.dart';

typedef Parts = ({Size size, List<TracePart> items});

Future<Parts> extractParts(
  Artwork art,
  int limit,
  int maxParts,
  SeparateObjects? visual,
  bool Function() current,
) async {
  final factor = (visual == null ? 512 : 960) / art.size.longestSide;
  if (!factor.isFinite || factor <= 0 || art.size.shortestSide * factor < 2) {
    throw const EditFailure('INVALID_TRACE_GEOMETRY');
  }
  final w = (art.size.width * factor).round(),
      h = (art.size.height * factor).round();
  final size = Size(w.toDouble(), h.toDouble());
  if (visual == null &&
      !art.isRaster &&
      art.metrics.isNotEmpty &&
      art.contourReveal == null &&
      !art.revealPaint &&
      !art.strokeClips.any((clip) => clip != null) &&
      art.warnings.isEmpty) {
    final regions = _vectors(art, factor, limit);
    if (regions.isNotEmpty) {
      return (size: size, items: groupParts(regions, maxParts));
    }
  }
  final recorder = PictureRecorder();
  Canvas(recorder)
    ..scale(factor)
    ..drawPicture(art.picture);
  final picture = recorder.endRecording();
  final Uint8List bytes;
  try {
    final image = await picture.toImage(w, h);
    try {
      final data = await image.toByteData(
        format: visual == null
            ? ImageByteFormat.rawStraightRgba
            : ImageByteFormat.png,
      );
      bytes = Uint8List.sublistView(data!);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
  if (!current()) throw const EditFailure('STALE_CONTEXT');
  if (visual == null) {
    return (
      size: size,
      items: await compute(pixelParts, (bytes, w, h, limit, maxParts)),
    );
  }
  final parts = await visual(bytes, size, limit, current);
  if (parts.length > maxParts) throw const EditFailure('NARRATION_TOO_SHORT');
  var remaining = limit;
  for (final part in parts) {
    for (final path in part.paths) {
      if (--remaining < 0 ||
          path.length > 1200 ||
          'M'.allMatches(path).length != 1 ||
          (path.contains('Z') && !path.endsWith('Z'))) {
        throw const EditFailure('INVALID_TRACE_GUIDE');
      }
      validatePath(path, size.width, size.height);
    }
  }
  return (size: size, items: parts);
}

List<Region> _vectors(Artwork art, double factor, int limit) {
  final lines = art.metrics.where((m) => m.length * factor >= 2).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final regions = <Region>[];
  for (final line in lines.take(limit)) {
    final steps = (line.length * factor / 2).ceil().clamp(2, 320);
    final points = [
      for (var i = 0; i <= steps; i++)
        line.getTangentForOffset(line.length * i / steps)!.position * factor,
    ];
    final bounds = pointBounds(points);
    if (bounds.left < 0 ||
        bounds.top < 0 ||
        bounds.right > art.size.width * factor ||
        bounds.bottom > art.size.height * factor) {
      return [];
    }
    final coords = points
        .map((p) => '${p.dx.toStringAsFixed(2)} ${p.dy.toStringAsFixed(2)}')
        .join(' L ');
    regions.add((
      bounds: bounds,
      paths: ['M $coords${line.isClosed ? ' Z' : ''}'],
    ));
  }
  return regions;
}
