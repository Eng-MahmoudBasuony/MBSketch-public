import 'dart:ui';

import '../document/domain/project.dart';
import 'artwork_placement.dart';
import 'graphic_transform.dart';
import 'object_color.dart';
import 'pen_transfer.dart';
import 'wrist_motion.dart';
import 'color_work.dart';
import 'color_schedule.dart';
import 'timeline.dart';
import 'trace_finish.dart';

/// Explicit narration sync upgrades the finish. Opening an old file does not.
Graphic enableNarratedColor(Graphic g) {
  final data = g.sourceJson;
  const flags = [
    narratedColorKey,
    crowdedColorKey,
    penTransferKey,
    wristMotionKey,
    handJointsKey,
    handMechanicsKey,
    strokePressureKey,
  ];
  if (data[adaptiveColorKey] != true ||
      data[traceFinishKey] != true ||
      flags.every((key) => data[key] == true)) {
    return g;
  }
  return g.copyWith(sourceJson: {...data, for (final key in flags) key: true});
}

/// Map each cropped child from its local SVG viewport into finish pixels.
/// Interior detail strokes of a closed object share its color pass.
ObjectColor? prepareObjectColor(
  Graphic finish,
  Size size,
  double seconds,
  double? fps,
  List<GraphicPlan> previous,
) {
  if (finish.sourceJson[objectColorKey] != true || size.isEmpty) return null;
  final contours = colorContours(finish, size, previous).take(96).toList();
  final adaptive = finish.sourceJson[adaptiveColorKey] == true;
  final windows =
      fps != null && adaptive && finish.sourceJson[narratedColorKey] == true
      ? allocateColor(
          size,
          seconds,
          contours,
          {
            for (final g in previous)
              if (g.graphic.sourceJson[traceOwnerKey] == finish.id &&
                  g.voiceClock != null &&
                  g.pacing != null &&
                  g.exit == null)
                g.graphic.id: (
                  start: g.start,
                  clock: g.voiceClock!,
                  ink: g.pacing!.seconds,
                ),
          },
          fps,
          crowded: finish.sourceJson[crowdedColorKey] == true,
        )
      : const <String, ColorWindow>{};
  return ObjectColor.compile(
    size,
    seconds,
    scheduledContours(contours, windows),
    adaptive: adaptive,
    windows: windows,
    smoothTransfers: fps != null && finish.sourceJson[penTransferKey] == true,
    inkEnds: {
      for (final layer in previous)
        if (windows.containsKey(layer.graphic.id))
          layer.graphic.id: _toFinish(finish, size, layer)(
            layer.pacing!.motion.at(1),
          ),
    },
  );
}

Iterable<ColorContour> colorContours(
  Graphic finish,
  Size size,
  List<GraphicPlan> previous,
) sync* {
  final placement = placedArtwork(finish, size);
  if (placement.scale <= 0) return;
  for (final layer in previous) {
    final child = layer.graphic;
    if (child.sourceJson[traceOwnerKey] != finish.id) continue;
    final map = _toFinish(finish, size, layer);
    final local = placedArtwork(child, layer.artwork.size);
    final paths = layer.artwork.metrics.take(96).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    if (paths.isEmpty) continue;
    final shells = <int, Path>{};
    final contours = <ColorContour>[];
    for (final m in paths) {
      final length = m.length * local.scale / placement.scale;
      if (!length.isFinite || length > size.longestSide * 20) continue;
      final count = (length / size.longestSide * 160).ceil().clamp(12, 100);
      final points = <Offset>[];
      for (var i = 0; i <= count; i++) {
        final sample = m.getTangentForOffset(m.length * i / count);
        if (sample != null) points.add(map(sample.position));
      }
      if (points.length < 2) continue;
      final inside = shells.entries
          .where((e) => points.every(e.value.contains))
          .firstOrNull;
      if (inside != null) {
        final shell = contours[inside.key];
        contours[inside.key] = ColorContour(
          shell.points,
          owner: child.id,
          detailLength: shell.detailLength + length,
          details: shell.details + 1,
        );
        continue;
      }
      if (isColorLoop(points, length)) {
        shells[contours.length] = Path()..addPolygon(points, true);
      }
      contours.add(ColorContour(points, owner: child.id));
    }
    yield* contours;
  }
}

Offset Function(Offset) _toFinish(
  Graphic finish,
  Size size,
  GraphicPlan layer,
) {
  final child = layer.graphic;
  final placement = placedArtwork(finish, size);
  final local = placedArtwork(child, layer.artwork.size);
  return (Offset p) {
    final world = placedTip(child, p, local.offset, local.scale);
    final image = rotatePoint(world, finish.rect.center, -finish.rotation);
    return (image - finish.rect.topLeft - placement.offset) / placement.scale;
  };
}
