import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../sessions/scene_sync_state.dart';
import '../sessions/sync_scene_artwork.dart';
import '../sync_composition.dart';
import '../sync_document.dart';
import '../sync_draft_preparation.dart';
import '../sync_scheduler.dart';

/// All scheduling and compilation happens before playback. No frame callbacks
/// or editor mutations participate in this workflow.
final class PrepareSyncPreview {
  const PrepareSyncPreview(this.source, this.artwork);
  final DoodleProject source;
  final SyncSceneArtwork artwork;

  SyncSchedule schedule(
    SceneSyncState draft,
    List<SyncCue> previous, {
    Set<String>? resyncIds,
  }) => const WhiteboardSyncPolicy().schedule(
    scene: artwork.scene,
    transcript: draft.transcript!,
    links: draft.links,
    drawingCosts: artwork.costs,
    previous: previous,
    resyncIds: resyncIds,
    semanticOrder: draft.semanticOrder,
    preserveExisting: draft.preserveExisting,
    minEntranceSeconds: artwork.minimumEntrance,
  );

  PreparedSyncGeometry geometry(SceneSyncState draft, SyncSchedule schedule) =>
      prepareSyncGeometry(
        artwork.scene,
        source.settings,
        draft.links,
        schedule,
        inkClearance: artwork.coverage,
      );

  ({Scene scene, Future<ProjectPlan> preview}) compile({
    required SceneSyncState draft,
    required PreparedSyncGeometry preparation,
    required String? semanticIdentity,
    required bool Function() active,
  }) {
    final scene = composeSyncedScene(
      source: artwork.scene,
      schedule: SyncSchedule(preparation.schedule.cues, const []),
      transcript: draft.transcript!,
      script: draft.script,
      semanticIdentity: semanticIdentity,
      language: draft.language,
      emphasisGraphics: preparation.graphics,
      links: draft.links,
      audioClips: draft.clips,
      minEntranceSeconds: artwork.minimumEntrance,
    );
    final preview = ProjectPlan.build(
      source.copyWith(scenes: [scene]),
      artwork.store,
      isCurrent: active,
    );
    return (scene: scene, preview: preview);
  }
}
