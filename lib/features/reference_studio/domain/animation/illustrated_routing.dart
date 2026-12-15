part of 'illustrated_connections.dart';

/// Pure preparation for fresh, uncommitted illustrations. Existing document
/// connectors continue to use the unchanged shared resolver and saved policy.
Scene? _routeIllustratedConnections(
  ({
    Scene scene,
    Size canvas,
    List<Graphic> arrows,
    bool preserveUnitLayout,
    bool allowDensePreparation,
  })
  input,
) {
  Scene candidate(
    List<Graphic> units,
    double width, {
    double? scale,
    double gapInStrokes = directorConnectionGapInStrokes,
    int preparationOrder = 0,
  }) => input.scene.copyWith(
    graphics: [
      ...units,
      for (final arrow in input.arrows)
        arrow.copyWith(
          sourceJson: {
            ...arrow.sourceJson,
            'FlutterConnection': {
              ...arrow.sourceJson['FlutterConnection'] as Map,
              if (preparationOrder > 0)
                clearancePreparationOrderKey: preparationOrder,
              'gap': width * gapInStrokes,
              'strokeWidth': width,
            },
          },
        ),
    ],
    sourceJson: {
      ...input.scene.sourceJson,
      if (scale != null) 'FlutterDirectorUnitLayout': {'scale': scale},
    },
  );
  for (final reviewStroke in [
    directorConnectionReviewStroke,
    directorConnectionCompactReviewStroke,
  ]) {
    final width =
        input.canvas.width / directorConnectionReviewWidth * reviewStroke;
    var connected = candidate(input.scene.graphics, width);
    if (!hasUnsafeClearanceConnection([connected])) return connected;
    final layout = input.preserveUnitLayout
        ? (graphics: input.scene.graphics, scale: 1.0)
        : spreadIllustratedUnits(
            input.scene.graphics,
            gutter:
                width *
                (directorConnectionGapInStrokes * 2 +
                    clearanceEndpointRunInStrokes),
          );
    connected = candidate(layout.graphics, width, scale: layout.scale);
    if (!hasUnsafeClearanceConnection([connected])) return connected;
  }
  if (!input.allowDensePreparation) return null;
  for (final reviewStroke in [
    directorConnectionReviewStroke,
    directorConnectionCompactReviewStroke,
    directorConnectionFineReviewStroke,
  ]) {
    final width =
        input.canvas.width / directorConnectionReviewWidth * reviewStroke;
    var connected = candidate(
      input.scene.graphics,
      width,
      gapInStrokes: clearanceMinimumGapInStrokes,
    );
    if (!hasUnsafeClearanceConnection([connected])) return connected;
    final layout = input.preserveUnitLayout
        ? (graphics: input.scene.graphics, scale: 1.0)
        : spreadIllustratedUnits(
            input.scene.graphics,
            gutter:
                width *
                (clearanceMinimumGapInStrokes * 2 +
                    clearanceEndpointRunInStrokes),
          );
    connected = candidate(
      layout.graphics,
      width,
      scale: layout.scale,
      gapInStrokes: clearanceMinimumGapInStrokes,
    );
    if (!hasUnsafeClearanceConnection([connected])) return connected;
  }
  final width =
      input.canvas.width /
      directorConnectionReviewWidth *
      directorConnectionFineReviewStroke;
  final layout = input.preserveUnitLayout
      ? (graphics: input.scene.graphics, scale: 1.0)
      : spreadIllustratedUnits(
          input.scene.graphics,
          gutter:
              width *
              (clearanceMinimumGapInStrokes * 2 +
                  clearanceEndpointRunInStrokes),
        );
  for (final offset in clearancePreparationCandidates([
    ...layout.graphics,
    ...input.arrows,
  ])) {
    final connected = candidate(
      layout.graphics,
      width,
      scale: layout.scale,
      gapInStrokes: clearanceMinimumGapInStrokes,
      preparationOrder: offset,
    );
    if (!hasUnsafeClearanceConnection([connected])) return connected;
  }
  return null;
}

// Compatibility name for existing automatic-production callers.
typedef DirectorIllustratedConnections = IllustratedConnections;
