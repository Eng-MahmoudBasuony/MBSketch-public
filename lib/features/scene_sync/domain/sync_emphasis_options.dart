import '../../../core/document/domain/project.dart';
import 'sync_clearance.dart';
import 'sync_document.dart';
import 'sync_emphasis.dart';

const compactSyncClearance = .4;
const shortSyncUnderlineInset = .2;
const tightSyncUnderlineInset = .3;
const fineSyncClearance = .2;

/// Shared by semantic capability hints and draft preparation. A short underline
/// stays below the protected element; it never moves inside lettering.
({SyncCue cue, Graphic graphic, bool adjusted})? safeSyncAccent(
  Scene scene,
  ProjectSettings settings,
  Graphic target,
  SyncCue cue,
  SyncInkClearance? coverage, {
  List<Graphic> activeAccents = const [],
}) {
  final kinds = [cue.emphasis];
  if (!cue.pinStart && !cue.pinDuration && !cue.pinEmphasis) {
    kinds.addAll(switch (cue.emphasis) {
      SyncEmphasis.ring => [
        SyncEmphasis.corners,
        SyncEmphasis.underline,
        SyncEmphasis.pointer,
      ],
      SyncEmphasis.corners => [SyncEmphasis.underline, SyncEmphasis.pointer],
      SyncEmphasis.underline => [SyncEmphasis.corners, SyncEmphasis.pointer],
      SyncEmphasis.pointer => [SyncEmphasis.underline, SyncEmphasis.corners],
      SyncEmphasis.none => <SyncEmphasis>[],
    });
  }
  for (final kind in kinds) {
    final variants = [
      if (kind == SyncEmphasis.pointer)
        (2.0, 0.0, false, SyncEmphasisGeometry.strokeWidth),
      if (kind == SyncEmphasis.pointer)
        (
          SyncEmphasisGeometry.maxClearanceScale,
          0.0,
          false,
          SyncEmphasisGeometry.strokeWidth,
        ),
      (1.0, 0.0, false, SyncEmphasisGeometry.strokeWidth),
      (compactSyncClearance, 0.0, false, SyncEmphasisGeometry.strokeWidth),
      if (kind == SyncEmphasis.underline)
        (
          compactSyncClearance,
          shortSyncUnderlineInset,
          false,
          SyncEmphasisGeometry.strokeWidth,
        ),
      if (kind == SyncEmphasis.underline)
        (1.0, shortSyncUnderlineInset, true, SyncEmphasisGeometry.strokeWidth),
      if (kind == SyncEmphasis.underline)
        (
          compactSyncClearance,
          shortSyncUnderlineInset,
          true,
          SyncEmphasisGeometry.strokeWidth,
        ),
      if (kind == SyncEmphasis.underline)
        (
          .2,
          shortSyncUnderlineInset,
          true,
          SyncEmphasisGeometry.minAutomaticStrokeWidth,
        ),
      if (kind == SyncEmphasis.underline)
        (
          fineSyncClearance,
          tightSyncUnderlineInset,
          true,
          SyncEmphasisGeometry.minAutomaticStrokeWidth,
        ),
    ];
    for (final (clearance, inset, straight, width) in variants) {
      final candidate = cue.copyWith(emphasis: kind);
      final graphic = const SyncEmphasisGeometry().generate(
        target: target,
        cue: candidate,
        neighbors: scene.graphics,
        canvas: settings.size,
        background: settings.backgroundColor,
        boardBackground: settings.boardBackground,
        inkClearance: coverage,
        clearanceScale: clearance,
        underlineInset: inset,
        straightUnderline: straight,
        penWidth: width,
        activeAccents: activeAccents,
      );
      if (graphic != null) {
        return (
          cue: candidate,
          graphic: graphic,
          adjusted:
              kind != cue.emphasis ||
              clearance != 1 ||
              inset != 0 ||
              straight ||
              width != SyncEmphasisGeometry.strokeWidth,
        );
      }
    }
  }
  return null;
}

Map<String, List<SyncEmphasis>> safeSyncEmphasisOptions(
  Scene scene,
  ProjectSettings settings,
  SyncInkClearance? coverage,
) => {
  for (final g in scene.graphics.where((g) => g.visible && !g.locked))
    g.id: [
      for (final kind in SyncEmphasis.values.where(
        (k) => k != SyncEmphasis.none,
      ))
        if (safeSyncAccent(
              scene,
              settings,
              g,
              SyncCue(
                id: 'sync-emphasis:${g.id}',
                graphicId: g.id,
                start: 0,
                duration: .65,
                firstWord: 0,
                lastWord: 0,
                emphasis: kind,
                pinEmphasis: true,
              ),
              coverage,
            ) !=
            null)
          kind,
    ],
};
