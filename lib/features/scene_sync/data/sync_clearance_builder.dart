import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/artwork.dart';
import '../../../core/rendering/artwork_placement.dart';
import '../domain/sync_clearance.dart';

const _maxMaskPixels = 8 * 1024 * 1024;
// A pale paper/highlighter fill can receive ink inside its own target. Dark
// lettering, frames and saturated drawing ink remain obstacles. Neighboring
// artwork continues to protect all fills through the full alpha mask.
const _annotationSurfaceLuminance = 205.0;
const _annotationSurfaceMinChannel = 120;
const _surfaceColorTolerance = 12;
const _minSurfacePixels = 64;
const _minSurfaceFraction = .01;
const _wideSurfaceAspect = 3;
const _minSurfaceBandHeight = 8;
const _minWideSurfaceDensity = .6;
const _largeSurfaceFraction = .25;
const _minLargeSurfaceDensity = .85;

typedef SyncCoveragePixels = ({
  Uint8List rgba,
  int width,
  int height,
  int? background,
});

Uint8List extractSyncAlpha(SyncCoveragePixels input) {
  final rgba = input.rgba;
  final result = Uint8List(rgba.length ~/ 4);
  for (var i = 0; i < result.length; i++) {
    result[i] = rgba[i * 4 + 3];
  }
  final background = input.background;
  if (background == null) return result;
  bool matches(int pixel) =>
      rgba[pixel * 4 + 3] <= 8 ||
      (rgba[pixel * 4 + 3] > 248 &&
          (rgba[pixel * 4] - ((background >> 16) & 255)).abs() <= 12 &&
          (rgba[pixel * 4 + 1] - ((background >> 8) & 255)).abs() <= 12 &&
          (rgba[pixel * 4 + 2] - (background & 255)).abs() <= 12);
  final corners = [
    0,
    input.width - 1,
    (input.height - 1) * input.width,
    result.length - 1,
  ];
  // Only verified reference padding matching all corners qualifies. Completely
  // blank/white artwork stays protected. Enclosed white card fills stay intact.
  if (!corners.every(matches)) return result;
  var hasForeground = false;
  for (var i = 0; i < result.length; i++) {
    if (result[i] > 8 && !matches(i)) {
      hasForeground = true;
      break;
    }
  }
  if (!hasForeground) return result;
  final queue = Uint32List(result.length);
  final visited = Uint8List(result.length);
  var read = 0, write = 0;
  void visit(int i) {
    if (visited[i] == 0 && matches(i)) {
      visited[i] = 1;
      result[i] = 0;
      queue[write++] = i;
    }
  }

  for (final corner in corners) {
    visit(corner);
  }
  while (read < write) {
    final i = queue[read++], x = i % input.width;
    if (x > 0) visit(i - 1);
    if (x + 1 < input.width) visit(i + 1);
    if (i >= input.width) visit(i - input.width);
    if (i + input.width < result.length) visit(i + input.width);
  }
  return result;
}

/// Borrows shared settled artwork. GPU readback is asynchronous; RGBA reduction
/// is a worker job. Temporary images/pictures are disposed after each element.
Future<SyncInkClearance> buildSyncInkClearance(
  Scene scene,
  ArtworkStore store,
  ProjectSettings settings,
  bool Function() isCurrent,
) async {
  final visible = scene.graphics.where((g) => g.visible).toList();
  final masks = <String, SyncInkMask>{};
  final budget = _maxMaskPixels / (2 * math.max(1, visible.length));
  for (final g in visible) {
    if (!isCurrent()) break;
    if (g.width <= 0 || g.height <= 0) continue;
    final resolution = math.min(2.0, math.sqrt(budget / (g.width * g.height)));
    if (resolution < .5) continue;
    final width = math.max(1, (g.width * resolution).floor());
    final height = math.max(1, (g.height * resolution).floor());
    final art = await store.load(g);
    if (!isCurrent()) break;
    final placement = ArtworkPlacement.fit(art.size, g.rect.size);
    final centered = g.sourceJson['FlutterContentAlignment'] == 'center';
    final scale = centered && g.text != null
        ? placement.scale.clamp(0.0, 1.0)
        : placement.scale;
    final painted = art.size * scale;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..scale(width / g.width, height / g.height);
    if (centered) {
      canvas.translate(
        (g.width - painted.width) / 2,
        (g.height - painted.height) / 2,
      );
    }
    canvas.scale(scale);
    art.paint(canvas, usePreviewCache: false);
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (bytes != null && isCurrent()) {
        final mask = await compute(_prepareCoveragePacket, (
          surfaceBackground: settings.backgroundColor,
          input: (
            rgba: bytes.buffer.asUint8List(),
            width: width,
            height: height,
            background:
                g.sourceJson['FlutterReferenceSource'] is Map &&
                    const {
                      BoardBackground.solid,
                      BoardBackground.board,
                      BoardBackground.quietPaper,
                      BoardBackground.warmwhite,
                      BoardBackground.cream,
                    }.contains(settings.boardBackground)
                ? settings.backgroundColor
                : null,
          ),
        ));
        if (isCurrent()) {
          masks[g.id] = mask;
        }
      }
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }
  return SyncInkClearance(masks);
}

/// Pale paper/highlighter fills inside the target can receive annotations. This
/// secondary mask is used only for that target's internal mark; neighboring
/// artwork still uses full coverage, including intentional white fills.
SyncInkMask prepareSyncInkCoverage(
  SyncCoveragePixels input, {
  int surfaceBackground = 0xffffffff,
}) {
  final alpha = extractSyncAlpha(input);
  final details = Uint8List.fromList(alpha);
  final colors = Uint8List(alpha.length * 3);
  final candidates = Uint8List(alpha.length);
  final paper = surfaceBackground;
  for (var i = 0; i < details.length; i++) {
    final opacity = input.rgba[i * 4 + 3] / 255;
    final red =
        input.rgba[i * 4] * opacity + ((paper >> 16) & 255) * (1 - opacity);
    final green =
        input.rgba[i * 4 + 1] * opacity + ((paper >> 8) & 255) * (1 - opacity);
    final blue =
        input.rgba[i * 4 + 2] * opacity + (paper & 255) * (1 - opacity);
    colors[i * 3] = red.round();
    colors[i * 3 + 1] = green.round();
    colors[i * 3 + 2] = blue.round();
    final luminance = .2126 * red + .7152 * green + .0722 * blue;
    if (math.min(red, math.min(green, blue)) >= _annotationSurfaceMinChannel &&
        luminance >= _annotationSurfaceLuminance) {
      candidates[i] = 1;
    }
  }
  // Color alone cannot distinguish a pale fill from light-colored lettering.
  // Only a sufficiently large, dense, similarly colored connected surface is
  // available for annotation. Small details and sparse glyphs remain protected.
  final visited = Uint8List(alpha.length);
  final queue = Uint32List(alpha.length);
  final minArea = math.max(
    _minSurfacePixels,
    (alpha.length * _minSurfaceFraction).ceil(),
  );
  for (var seed = 0; seed < alpha.length; seed++) {
    if (candidates[seed] == 0 || visited[seed] != 0) continue;
    var read = 0, count = 0;
    var left = input.width, top = input.height, right = 0, bottom = 0;
    void visit(int i) {
      if (visited[i] != 0 || candidates[i] == 0) return;
      for (var channel = 0; channel < 3; channel++) {
        if ((colors[i * 3 + channel] - colors[seed * 3 + channel]).abs() >
            _surfaceColorTolerance) {
          return;
        }
      }
      visited[i] = 1;
      queue[count++] = i;
    }

    visit(seed);
    while (read < count) {
      final i = queue[read++], x = i % input.width, y = i ~/ input.width;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
      if (x > 0) visit(i - 1);
      if (x + 1 < input.width) visit(i + 1);
      if (y > 0) visit(i - input.width);
      if (y + 1 < input.height) visit(i + input.width);
    }
    final boxArea = (right - left + 1) * (bottom - top + 1);
    final boxWidth = right - left + 1, boxHeight = bottom - top + 1;
    final density = count / boxArea;
    final wideSurface =
        boxWidth >= boxHeight * _wideSurfaceAspect &&
        boxHeight >= _minSurfaceBandHeight &&
        density >= _minWideSurfaceDensity;
    final largeSurface =
        boxArea >= alpha.length * _largeSurfaceFraction &&
        density >= _minLargeSurfaceDensity;
    if (count < minArea || !(wideSurface || largeSurface)) continue;
    for (var i = 0; i < count; i++) {
      details[queue[i]] = 0;
    }
  }
  return SyncInkMask(input.width, input.height, alpha, detailAlpha: details);
}

SyncInkMask _prepareCoveragePacket(
  ({SyncCoveragePixels input, int surfaceBackground}) packet,
) => prepareSyncInkCoverage(
  packet.input,
  surfaceBackground: packet.surfaceBackground,
);
