import 'dart:math' as math;

import 'grip_obstacles.dart';
import 'contour_ink.dart';
import 'hand_silhouette.dart';
import 'pen_transfer.dart';
import 'wrist_motion.dart';
import 'scene_transfers.dart';
import '../document/domain/project.dart';
import '../document/domain/export_clock.dart';
import '../document/domain/scene_audio_rules.dart';
import '../document/domain/element_exit.dart';
import 'element_exit_plan.dart';
import 'artwork.dart';
import 'object_guides.dart';
import 'object_color.dart';
import 'reference_compositing.dart';
import 'stroke_reveal.dart';
import 'parchment_background.dart';
import 'camera_timeline.dart';
export 'camera_timeline.dart';
import 'pen_pacing.dart';
import 'voice_clock.dart';

part 'graphic_plan.dart';
part 'scene_plan.dart';
part 'scene_reuse.dart';
part 'scene_paint_order.dart';

class ProjectPlan {
  ProjectPlan(this.project, this.segments, this.duration)
    : _store = null,
      exportClock = _prepareExportClock(project, segments);
  ProjectPlan._compiled(this.project, this.segments, this.duration, this._store)
    : exportClock = _prepareExportClock(project, segments);
  final ArtworkStore? _store;
  final ExportClock exportClock;
  final DoodleProject project;
  final List<SceneSegment> segments;
  final double duration;
  static Future<ProjectPlan> build(
    DoodleProject project,
    ArtworkStore store, {
    bool Function()? isCurrent,
    ProjectPlan? previous,
  }) async {
    _checkBuild(isCurrent);
    if (store.isDisposed) throw StateError('Artwork store is closed');
    if (project.settings.boardBackground == BoardBackground.parchment) {
      await ParchmentBackground.ensureLoaded();
    }
    final segments = <SceneSegment>[];
    final reusable =
        identical(previous?._store, store) &&
            previous!.project.settings.entrance == project.settings.entrance
        ? previous
        : null;
    final prior = reusable?.project.settings;
    final sameHand =
        prior?.hand == project.settings.hand &&
        prior?.customHand == project.settings.customHand &&
        prior?.customHandPlacement == project.settings.customHandPlacement;
    final byScene = {
      for (final s in reusable?.segments ?? <SceneSegment>[])
        if (sameHand || s.plan.scene.sourceJson[silhouetteKey] != true)
          s.plan.scene: s.plan,
    };
    final byId = <String, ScenePlan>{};
    final ambiguous = <String>{};
    for (final s in reusable?.segments ?? <SceneSegment>[]) {
      if (byId.containsKey(s.plan.scene.id)) ambiguous.add(s.plan.scene.id);
      byId[s.plan.scene.id] = s.plan;
    }
    double cursor = 0;
    for (var i = 0; i < project.scenes.length; i++) {
      _checkBuild(isCurrent);
      final source = project.scenes[i];
      final scene =
          byScene[source] ??
          await ScenePlan.build(
            source,
            project.settings,
            store,
            isCurrent: isCurrent,
            previous: ambiguous.contains(source.id) ? null : byId[source.id],
          );
      var transition = Transition.none;
      if (i > 0) {
        final override = project.scenes[i - 1].transitionOverride;
        transition = override == 0
            ? project.settings.transition
            : Transition.values[override - 1];
      }
      final d = transition == Transition.none
          ? 0.0
          : math.max(.05, project.settings.transitionDuration);
      final segment = SceneSegment(scene, cursor, d, transition);
      segments.add(segment);
      cursor = segment.end;
    }
    return ProjectPlan._compiled(
      project,
      List.unmodifiable(segments),
      cursor,
      store,
    );
  }

  int indexAt(double t) {
    for (var i = 0; i < segments.length - 1; i++) {
      if (t < segments[i].end) return i;
    }
    return segments.length - 1;
  }
}

// WPF BackEase defaults to amplitude=1, with EaseOut reversing EaseInCore.
double popEase(double t) {
  if (t <= 0) return 0;
  if (t >= 1) return 1;
  final u = 1 - t;
  return 1 - (u * u * u - u * math.sin(math.pi * u));
}

ExportClock _prepareExportClock(
  DoodleProject project,
  List<SceneSegment> segments,
) => ExportClock([
  for (final segment in segments)
    ExportClockInput(
      segment.plan.duration,
      segment.transitionDuration,
      completeSceneNarrationGroup(segment.plan.scene, segment.plan.duration),
    ),
], project.settings.videoRate.fps);

class SceneSegment {
  const SceneSegment(
    this.plan,
    this.start,
    this.transitionDuration,
    this.transition,
  );
  final ScenePlan plan;
  final double start, transitionDuration;
  final Transition transition;
  double get contentStart => start + transitionDuration;
  double get end => contentStart + plan.duration;
}
