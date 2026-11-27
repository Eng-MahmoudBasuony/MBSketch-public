import 'dart:math' as math;
import 'dart:ui';

import '../domain/project.dart';
import '../domain/export_clock.dart';
import '../domain/scene_audio_rules.dart';
import '../domain/element_exit.dart';
import 'element_exit_plan.dart';
import 'artwork.dart';
import 'reference_compositing.dart';
import 'stroke_reveal.dart';
import 'parchment_background.dart';
import 'brand_signature.dart';

/// A superseded editor build stops at the next bounded batch boundary.
class PlanBuildCancelled implements Exception {
  const PlanBuildCancelled();
}

void _checkBuild(bool Function()? isCurrent) {
  if (isCurrent != null && !isCurrent()) throw const PlanBuildCancelled();
}

class GraphicPlan {
  const GraphicPlan(
    this.graphic,
    this.artwork,
    this.start,
    this.duration, {
    this.penAlignedReveal = false,
    this.centerlineInk,
    this.exit,
  });
  final ElementExitPlan? exit;
  double get playbackEnd => exit?.end ?? start + duration;
  final bool penAlignedReveal;
  final CenterlineInk? centerlineInk;
  final Graphic graphic;
  final Artwork artwork;
  final double start, duration;
  double progress(double t) {
    if (duration <= 0) return t >= start ? 1 : 0;
    // Scene duration is accumulated from decimal delays and durations. Tiny
    // floating-point residue at that exact endpoint must still produce the
    // settled artwork, especially for the final exported frame.
    if (t >= start + duration - 1e-9) return 1;
    return ((t - start) / duration).clamp(0, 1);
  }
}

class ScenePlan {
  ScenePlan(this.scene, this.graphics, this.duration, {this.orderedGraphics})
    : _store = null,
      _entrance = null,
      cameraTimeline = CameraTimeline(scene.cameras);
  ScenePlan._compiled(
    this.scene,
    this.graphics,
    this.duration,
    this._store,
    this._entrance, {
    this.orderedGraphics,
  }) : cameraTimeline = CameraTimeline(scene.cameras);
  final ArtworkStore? _store;
  final Entrance? _entrance;
  final List<GraphicPlan>? orderedGraphics;
  final CameraTimeline cameraTimeline;
  final Scene scene;
  final List<GraphicPlan> graphics;
  List<GraphicPlan>? _paintOrder;
  List<GraphicPlan> get paintOrder => _paintOrder ??=
      orderedGraphics ??
      List.unmodifiable(
        referencePaintOrder(
          graphics.map((g) => g.graphic).toList(),
          graphics.map((g) => g.artwork).toList(),
        ).map((i) => graphics[i]),
      );
  final double duration;
  static Future<ScenePlan> build(
    Scene scene,
    ProjectSettings settings,
    ArtworkStore store, {
    bool Function()? isCurrent,
    ScenePlan? previous,
  }) async {
    _checkBuild(isCurrent);
    if (store.isDisposed) throw StateError('Artwork store is closed');
    if (!identical(previous?._store, store) ||
        previous?._entrance != settings.entrance) {
      previous = null;
    }
    final graphics = <GraphicPlan>[];
    double cursor = 0;
    final visible = scene.graphics.where((g) => g.visible).toList();
    final byGraphic = {
      for (final g in previous?.graphics ?? <GraphicPlan>[]) g.graphic: g,
    };
    final byId = <String, GraphicPlan>{};
    final ambiguous = <String>{};
    for (final g in previous?.graphics ?? <GraphicPlan>[]) {
      if (byId.containsKey(g.graphic.id)) ambiguous.add(g.graphic.id);
      byId[g.graphic.id] = g;
    }
    GraphicPlan? reusable(Graphic graphic) {
      final exact = byGraphic[graphic];
      if (exact != null) return exact;
      final candidate = ambiguous.contains(graphic.id)
          ? null
          : byId[graphic.id];
      return candidate != null &&
              store.key(candidate.graphic) == store.key(graphic)
          ? candidate
          : null;
    }

    // Pipeline a small batch of independent SVG compilations. Preserve source
    // order and timing; never launch an entire large document at once.
    for (var offset = 0; offset < visible.length; offset += 4) {
      _checkBuild(isCurrent);
      final batch = visible.sublist(
        offset,
        math.min(offset + 4, visible.length),
      );
      final reused = batch.map(reusable).toList();
      final artwork = await Future.wait([
        for (var i = 0; i < batch.length; i++)
          reused[i] == null
              ? store.load(batch[i])
              : Future.value(reused[i]!.artwork),
      ]);
      _checkBuild(isCurrent);
      for (var index = 0; index < batch.length; index++) {
        final graphic = batch[index];
        final art = artwork[index];
        final previousGraphic = reused[index];
        final reuseInk =
            previousGraphic != null &&
            previousGraphic.graphic.svg == graphic.svg;
        final start = cursor + graphic.delay;
        final duration = math.max(
          settings.entrance == Entrance.handDrawn ? 0.0 : .1,
          graphic.duration,
        );
        final exitSettings = ElementExitSettings.of(graphic);
        graphics.add(
          GraphicPlan(
            graphic,
            art,
            start,
            duration,
            exit: exitSettings != null
                ? ElementExitPlan(exitSettings, start + duration)
                : null,
            penAlignedReveal: reuseInk
                ? previousGraphic.penAlignedReveal
                : usesPenAlignedReveal(graphic.svg),
            centerlineInk: reuseInk
                ? previousGraphic.centerlineInk
                : CenterlineInk.parse(graphic.svg),
          ),
        );
        cursor = start + duration;
      }
    }
    for (final camera in scene.cameras) {
      cursor = math.max(cursor, camera.end);
    }
    List<GraphicPlan>? ordered;
    // Timing edits do not alter containment/compositing. Rebind an already
    // resolved order to the new plans without probing the vector masks again.
    if (previous?._paintOrder != null &&
        previous!.graphics.length == graphics.length) {
      final old = previous.graphics;
      bool samePlacement(int i) {
        final a = old[i], b = graphics[i];
        final x = a.graphic, y = b.graphic;
        return x.id == y.id &&
            identical(a.artwork, b.artwork) &&
            x.x == y.x &&
            x.y == y.y &&
            x.width == y.width &&
            x.height == y.height &&
            x.rotation == y.rotation &&
            identical(x.sourceJson, y.sourceJson);
      }

      var unchanged = true;
      for (var i = 0; i < graphics.length && unchanged; i++) {
        unchanged = samePlacement(i);
      }
      if (unchanged) {
        final replacements = {
          for (var i = 0; i < old.length; i++) old[i]: graphics[i],
        };
        ordered = List.unmodifiable(
          previous.paintOrder.map((g) => replacements[g]!),
        );
      }
    }
    // Exit previews must be ready to paint before their playback clock starts.
    // Keep legacy scenes lazy, while resolving reference compositing during the
    // prepared exit plan rather than inside its first rendered frame.
    if (ordered == null && graphics.any((g) => g.exit != null)) {
      ordered = List.unmodifiable(
        referencePaintOrder(
          visible,
          graphics.map((g) => g.artwork).toList(),
        ).map((i) => graphics[i]),
      );
      _checkBuild(isCurrent);
    }
    return ScenePlan._compiled(
      scene,
      List.unmodifiable(graphics),
      cursor + scene.holdDuration,
      store,
      settings.entrance,
      orderedGraphics: ordered,
    );
  }
}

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
    if (project.settings.showBrand) await BrandSignature.ensureLoaded();
    if (project.settings.boardBackground == BoardBackground.parchment) {
      await ParchmentBackground.ensureLoaded();
    }
    final segments = <SceneSegment>[];
    final reusable =
        identical(previous?._store, store) &&
            previous!.project.settings.entrance == project.settings.entrance
        ? previous
        : null;
    final byScene = {
      for (final s in reusable?.segments ?? <SceneSegment>[])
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

class CameraState {
  const CameraState(this.scale, this.translate);
  final double scale;
  final Offset translate;
}

double cameraEasing(double fraction, CameraEase ease) {
  final t = fraction.clamp(0.0, 1.0);
  return switch (ease) {
    CameraEase.linear => t,
    CameraEase.easeIn => t * t,
    CameraEase.easeOut => 1 - (1 - t) * (1 - t),
    CameraEase.easeInOut =>
      t < .5 ? 2 * t * t : 1 - math.pow(-2 * t + 2, 2) / 2,
  };
}

CameraState resolveCamera(Scene scene, Size size, double t) =>
    CameraTimeline(scene.cameras).resolve(size, t);

/// WPF OrderBy is stable: the last source entry at equal start time wins.
/// Compile once per scene, then locate the last started move in logarithmic time.
class CameraTimeline {
  CameraTimeline(List<CameraMove> moves) : _moves = _ordered(moves);
  final List<CameraMove> _moves;
  static List<CameraMove> _ordered(List<CameraMove> moves) {
    final indexed = moves.where((c) => c.enabled).indexed.toList()
      ..sort((a, b) {
        final order = a.$2.start.compareTo(b.$2.start);
        return order != 0 ? order : a.$1.compareTo(b.$1);
      });
    return List.unmodifiable(indexed.map((entry) => entry.$2));
  }

  CameraState resolve(Size size, double t) {
    var low = 0, high = _moves.length;
    while (low < high) {
      final middle = low + ((high - low) ~/ 2);
      if (_moves[middle].start <= t) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    final active = low == 0 ? null : _moves[low - 1];
    if (active == null) return const CameraState(1, Offset.zero);
    final p = cameraEasing(
      (t - active.start) / math.max(.01, active.end - active.start),
      active.ease,
    );
    final s = active.fromZoom + (active.toZoom - active.fromZoom) * p;
    final from = Offset(
      size.width / 2 - active.fromX * active.fromZoom,
      size.height / 2 - active.fromY * active.fromZoom,
    );
    final to = Offset(
      size.width / 2 - active.toX * active.toZoom,
      size.height / 2 - active.toY * active.toZoom,
    );
    return CameraState(s, Offset.lerp(from, to, p)!);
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
