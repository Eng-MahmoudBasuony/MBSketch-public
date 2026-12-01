import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/document/domain/project.dart';

/// Crop placements refer to the selected source's local normalized coordinates.
/// Source pixels and SVGs are prepared before entering the document owner.
class ArtworkSeparationPart {
  const ArtworkSeparationPart(this.graphic, this.crop);
  final Graphic graphic;
  final Rect crop;
}

List<Graphic> separateArtwork(
  Graphic original,
  List<ArtworkSeparationPart> parts,
) {
  if (original.locked ||
      !original.visible ||
      original.text != null ||
      original.sourceJson['FlutterReferenceSource'] is! Map ||
      parts.length < 2 ||
      parts.length > 32 ||
      parts.map((p) => p.graphic.id).toSet().length != parts.length ||
      parts.skip(1).any((p) => p.graphic.id == original.id) ||
      !original.duration.isFinite ||
      original.duration < 0 ||
      parts.any(
        (p) =>
            p.graphic.svg?.isNotEmpty != true ||
            p.graphic.sourceJson['FlutterReferenceSource'] is! Map ||
            ![
              p.crop.left,
              p.crop.top,
              p.crop.right,
              p.crop.bottom,
            ].every((n) => n.isFinite && n >= 0 && n <= 1) ||
            p.crop.width <= 0 ||
            p.crop.height <= 0,
      )) {
    throw const FormatException('Invalid artwork separation');
  }
  final duration = original.duration / parts.length;
  return List.unmodifiable([
    for (final (index, part) in parts.indexed)
      () {
        final crop = part.crop;
        final local = Offset(
          (crop.center.dx - .5) * original.width,
          (crop.center.dy - .5) * original.height,
        );
        final center =
            original.rect.center +
            Offset(
              local.dx * math.cos(original.rotation) -
                  local.dy * math.sin(original.rotation),
              local.dx * math.sin(original.rotation) +
                  local.dy * math.cos(original.rotation),
            );
        final width = crop.width * original.width,
            height = crop.height * original.height;
        return original.copyWith(
          id: index == 0 ? original.id : part.graphic.id,
          name: part.graphic.name,
          svg: part.graphic.svg,
          x: center.dx - width / 2,
          y: center.dy - height / 2,
          width: width,
          height: height,
          delay: index == 0 ? original.delay : 0,
          duration: index == parts.length - 1
              ? original.duration - duration * (parts.length - 1)
              : duration,
          sourceJson: {
            ...original.sourceJson,
            if (index != 0) graphicSynchronizationKey: null,
            'FlutterReferenceSource':
                part.graphic.sourceJson['FlutterReferenceSource'],
            'FlutterArtworkSeparation': {'sourceId': original.id, 'version': 1},
          },
        );
      }(),
  ]);
}

Scene replaceSeparatedArtwork(Scene scene, String id, List<Graphic> parts) =>
    scene.copyWith(
      graphics: [
        for (final graphic in scene.graphics)
          if (graphic.id == id) ...parts else graphic,
      ],
    );
