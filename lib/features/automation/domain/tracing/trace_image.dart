import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../../core/document/domain/element_exit.dart';
import '../../../../core/document/domain/image_element.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/raster_artwork.dart';
import '../../../../core/rendering/trace_finish.dart';
import '../drawing_style.dart';
import 'ink_contours.dart';
import 'outline_svg.dart';

/// Reserve the tail of the original duration without moving later cues.
Future<({List<Graphic> layers, int count})> traceImage(
  Graphic graphic,
  ProjectSettings settings,
  Map<String, dynamic> args,
) async {
  final data = rasterArtwork(graphic);
  if (data == null ||
      graphic.svg != null ||
      graphic.text != null ||
      data.containsKey('crop') ||
      ImageElement.of(graphic) != null ||
      ElementExitSettings.of(graphic) != null ||
      graphic.sourceJson.containsKey(graphicSynchronizationKey) ||
      graphic.duration < .25 ||
      settings.entrance != Entrance.handDrawn) {
    throw const EditFailure('UNSUPPORTED_TRACE');
  }
  final (finish, color, limit) = traceOptions(settings, args);
  final bytes = rasterBytes(data);
  final size = rasterDimensions(bytes);
  final colorDuration = finish ? graphic.duration * .2 : 0.0;
  final budget = math.min(
    limit,
    math.max(1, ((graphic.duration - colorDuration) * 16).floor()),
  );
  final (svg, count) = args.containsKey('guide')
      ? guidedOutline(
          args['guide'],
          limit,
          math.max(1, (960 * size.height / size.width).round()),
          color,
          settings.strokeWidth.clamp(1.0, 12.0),
        )
      : await _automatic(bytes, size, budget, color, settings.strokeWidth);
  if (count == 0) throw const EditFailure('NO_OUTLINES');
  final owner = finish ? newId() : null;
  final ink = graphic.copyWith(
    svg: svg,
    duration: graphic.duration - colorDuration,
    sourceJson: {...graphic.sourceJson, traceOwnerKey: ?owner}
      ..remove(rasterArtworkKey),
  );
  final layers = [
    ink,
    if (finish)
      Graphic(
        id: owner,
        name: '${graphic.name} · RGB',
        x: graphic.x,
        y: graphic.y,
        width: graphic.width,
        height: graphic.height,
        rotation: graphic.rotation,
        duration: colorDuration,
        sourceJson: {
          traceFinishKey: true,
          colorSweepKey: true,
          rasterArtworkKey: data,
          imageElementKey: const ImageElement(entrance: Entrance.fadeIn)
              .toJson(),
        },
      ),
  ];
  return (layers: layers, count: count);
}

Future<(String, int)> _automatic(
  Uint8List bytes,
  ui.Size size,
  int budget,
  String color,
  double strokeWidth,
) async {
  final scale = math.min(1.0, 384 / size.longestSide);
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: math.max(1, (size.width * scale).round()),
    targetHeight: math.max(1, (size.height * scale).round()),
  );
  final ui.Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  final w = image.width, h = image.height;
  final ByteData pixels;
  try {
    pixels = (await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!;
  } finally {
    image.dispose();
  }

  final width = (strokeWidth * scale).clamp(.8, 4.0);
  return compute(_convert, (
    Uint8List.sublistView(pixels),
    w,
    h,
    budget,
    color,
    width,
  ));
}

(String, int) _convert((Uint8List, int, int, int, String, double) request) {
  final (pixels, w, h, limit, color, width) = request;
  final loops = inkContours(pixels, w, h, limit);
  return (
    loops.isEmpty ? '' : outlineSvg(loops, w, h, color, width),
    loops.length,
  );
}

(bool, String, int) traceOptions(
  ProjectSettings settings,
  Map<String, dynamic> args,
) {
  final finish = args['keepColor'] ?? true;
  final color =
      args['color'] ??
      '#${(settings.strokeColor & 0xffffff).toRadixString(16).padLeft(6, '0')}';
  final limit = args['maxStrokes'] ?? 48;
  if (finish is! bool ||
      color is! String ||
      !RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(color) ||
      limit is! int ||
      limit < 1 ||
      limit > 96) {
    throw const EditFailure('INVALID_TRACE_OPTIONS');
  }
  return (finish, color, limit);
}
