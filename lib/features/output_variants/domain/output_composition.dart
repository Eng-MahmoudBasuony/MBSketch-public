import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/output_variant.dart';
import '../../../core/rendering/graphic_transform.dart';
import '../../../core/rendering/timeline.dart';

const outputNameLimit = 80;

/// Changing the target size creates another version, preserving the approved one.
String? outputDraftId(OutputVariant? existing, int width, int height) =>
    existing?.width == width && existing?.height == height
    ? existing?.id
    : null;

class OutputValidationFailure implements Exception {
  const OutputValidationFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// AI chooses a group anchor; local arithmetic preserves every member offset.
/// Missing or duplicate members remain errors rather than being invented.
OutputScene resolveOutputGroups(Scene scene, OutputScene proposal) {
  final placements = {for (final p in proposal.placements) p.graphicId: p};
  if (proposal.placements.length != scene.graphics.length ||
      placements.length != scene.graphics.length ||
      scene.graphics.any((g) => !placements.containsKey(g.id))) {
    throw const OutputValidationFailure(
      'The output must retain every element exactly once.',
    );
  }
  final anchors = <String, Graphic>{};
  for (final g in scene.graphics) {
    if (g.groupId != null) anchors.putIfAbsent(g.groupId!, () => g);
  }
  return OutputScene(
    sceneId: proposal.sceneId,
    cameras: proposal.cameras,
    placements: [
      for (final g in scene.graphics)
        if (g.groupId == null)
          placements[g.id]!
        else
          (() {
            final anchor = anchors[g.groupId]!, a = placements[anchor.id]!;
            if ((a.rotation - anchor.rotation).abs() > 1e-6) {
              throw const OutputValidationFailure(
                'Keep grouped artwork together.',
              );
            }
            return OutputPlacement(
              graphicId: g.id,
              x: a.x + (g.x - anchor.x) * a.scale,
              y: a.y + (g.y - anchor.y) * a.scale,
              scale: a.scale,
              rotation: g.rotation,
            );
          })(),
    ],
  );
}

/// Resolves presentation overrides into the existing planner's input. Source
/// objects and all timing/audio settings are retained. No alternate renderer.
DoodleProject composeOutput(DoodleProject source, OutputVariant variant) {
  if (variant.id.trim().isEmpty ||
      variant.name.trim().isEmpty ||
      variant.name.length > outputNameLimit) {
    throw const OutputValidationFailure('Enter a valid output name.');
  }
  if (variant.sourceRevision != outputRevision(source)) {
    throw const OutputValidationFailure(
      'This output needs updating. The source project changed.',
    );
  }
  if (!validVideoDimensions(variant.width, variant.height)) {
    throw const OutputValidationFailure('Invalid output dimensions.');
  }
  if (variant.scenes.length != source.scenes.length ||
      variant.scenes.map((s) => s.sceneId).toSet().length !=
          source.scenes.length) {
    throw const OutputValidationFailure(
      'The output must retain every scene exactly once.',
    );
  }
  final settings = source.settings.copyWith(
    videoWidth: variant.width,
    videoHeight: variant.height,
  );
  final scenes = <Scene>[];
  for (final scene in source.scenes) {
    final overrides = variant.scenes
        .where((s) => s.sceneId == scene.id)
        .firstOrNull;
    if (overrides == null ||
        overrides.placements.length != scene.graphics.length ||
        overrides.placements.map((p) => p.graphicId).toSet().length !=
            scene.graphics.length) {
      throw const OutputValidationFailure(
        'The output must retain every element exactly once.',
      );
    }
    final placements = {for (final p in overrides.placements) p.graphicId: p};
    final graphics = <Graphic>[];
    for (final g in scene.graphics) {
      final p = placements[g.id];
      if (p == null ||
          ![p.x, p.y, p.scale, p.rotation].every((v) => v.isFinite) ||
          p.scale <= 0 ||
          p.scale > 16) {
        throw const OutputValidationFailure('Invalid element placement.');
      }
      final mapped = g.copyWith(
        x: p.x,
        y: p.y,
        width: g.width * p.scale,
        height: g.height * p.scale,
        rotation: p.rotation,
      );
      final b = graphicBounds(mapped);
      if (g.visible &&
          (b.left < -0.01 ||
              b.top < -0.01 ||
              b.right > settings.size.width + .01 ||
              b.bottom > settings.size.height + .01)) {
        throw const OutputValidationFailure(
          'Some artwork lies outside the output frame.',
        );
      }
      graphics.add(mapped);
    }
    final groups = <String, List<Graphic>>{};
    for (final g in scene.graphics) {
      if (g.groupId != null) groups.putIfAbsent(g.groupId!, () => []).add(g);
    }
    for (final group in groups.values) {
      final anchor = group.first, a = placements[anchor.id]!;
      if (group.any((g) {
        final p = placements[g.id]!;
        return (p.scale - a.scale).abs() > 1e-6 ||
            (p.rotation - g.rotation).abs() > 1e-6 ||
            (p.x - g.x * a.scale - (a.x - anchor.x * a.scale)).abs() > 1e-5 ||
            (p.y - g.y * a.scale - (a.y - anchor.y * a.scale)).abs() > 1e-5;
      })) {
        throw const OutputValidationFailure('Keep grouped artwork together.');
      }
    }
    // Existing camera paths are transformed with a whole-scene uniform mapping.
    // Nonuniform layouts require a separately reviewed camera plan; never retain
    // coordinates from the old layout silently.
    final first = scene.graphics.firstOrNull;
    final firstP = first == null ? null : placements[first.id];
    final uniform =
        firstP == null ||
        scene.graphics.every((g) {
          final p = placements[g.id]!;
          return (p.scale - firstP.scale).abs() < 1e-6 &&
              (p.rotation - g.rotation).abs() < 1e-6 &&
              (p.x - g.x * p.scale - (firstP.x - first!.x * firstP.scale))
                      .abs() <
                  1e-6 &&
              (p.y - g.y * p.scale - (firstP.y - first.y * firstP.scale))
                      .abs() <
                  1e-6;
        });
    if (scene.cameras.isNotEmpty && !uniform) {
      throw const OutputValidationFailure(
        'This scene has manual camera movement. Keep its layout together or review its camera first.',
      );
    }
    var cameras = firstP == null
        ? scene.cameras
        : scene.cameras.map((c) {
            final dx = firstP.x - first!.x * firstP.scale,
                dy = firstP.y - first.y * firstP.scale;
            final zoomScale =
                settings.size.width / source.settings.size.width / firstP.scale;
            return CameraMove(
              sourceJson: c.sourceJson,
              id: c.id,
              start: c.start,
              end: c.end,
              fromX: c.fromX * firstP.scale + dx,
              fromY: c.fromY * firstP.scale + dy,
              toX: c.toX * firstP.scale + dx,
              toY: c.toY * firstP.scale + dy,
              fromZoom: c.fromZoom * zoomScale,
              toZoom: c.toZoom * zoomScale,
              ease: c.ease,
            );
          }).toList();
    if (overrides.cameras.isNotEmpty) {
      if (scene.cameras.isNotEmpty) {
        throw const OutputValidationFailure(
          'Manual camera movement must be preserved.',
        );
      }
      double duration = 0;
      for (final g in scene.graphics.where((g) => g.visible)) {
        duration +=
            g.delay +
            math.max(
              source.settings.entrance == Entrance.handDrawn ? 0 : .1,
              g.duration,
            );
      }
      double previousEnd = 0;
      final generated = <CameraMove>[];
      for (final c in overrides.cameras) {
        final values = [
          c.start,
          c.end,
          c.fromX,
          c.fromY,
          c.toX,
          c.toY,
          c.fromZoom,
          c.toZoom,
        ];
        if (!values.every((v) => v.isFinite) ||
            c.start < previousEnd ||
            c.end <= c.start ||
            c.end > duration + 1e-6 ||
            c.fromZoom < 1 ||
            c.toZoom < 1 ||
            c.fromZoom > 4 ||
            c.toZoom > 4) {
          throw const OutputValidationFailure(
            'Camera timing must stay inside the original scene.',
          );
        }
        for (final view in [
          (c.fromX, c.fromY, c.fromZoom),
          (c.toX, c.toY, c.toZoom),
        ]) {
          final hw = settings.size.width / (2 * view.$3),
              hh = settings.size.height / (2 * view.$3);
          if (view.$1 - hw < -.01 ||
              view.$2 - hh < -.01 ||
              view.$1 + hw > settings.size.width + .01 ||
              view.$2 + hh > settings.size.height + .01) {
            throw const OutputValidationFailure(
              'Camera framing must stay inside the output.',
            );
          }
        }
        final previous = generated.lastOrNull;
        final expectedX = previous?.toX ?? settings.size.width / 2;
        final expectedY = previous?.toY ?? settings.size.height / 2;
        final expectedZoom = previous?.toZoom ?? 1;
        if ((c.fromX - expectedX).abs() > .01 ||
            (c.fromY - expectedY).abs() > .01 ||
            (c.fromZoom - expectedZoom).abs() > 1e-6) {
          throw const OutputValidationFailure(
            'Camera movements must connect smoothly.',
          );
        }
        generated.add(
          CameraMove(
            id: '${variant.id}:${scene.id}:${generated.length}',
            start: c.start,
            end: c.end,
            fromX: c.fromX,
            fromY: c.fromY,
            toX: c.toX,
            toY: c.toY,
            fromZoom: c.fromZoom,
            toZoom: c.toZoom,
            ease: CameraEase.easeInOut,
          ),
        );
        previousEnd = c.end;
      }
      cameras = generated;
      final timeline = CameraTimeline(cameras);
      final reveals = <({Graphic graphic, double start})>[];
      double cursor = 0;
      for (final g in graphics.where((g) => g.visible)) {
        cursor += g.delay;
        reveals.add((graphic: g, start: cursor));
        cursor += math.max(
          source.settings.entrance == Entrance.handDrawn ? 0 : .1,
          g.duration,
        );
      }
      for (final c in cameras) {
        for (var sample = 0; sample <= 8; sample++) {
          final t = c.start + (c.end - c.start) * sample / 8;
          final view = timeline.resolve(settings.size, t);
          if (view.scale <= 1.05) continue;
          final rect = Rect.fromLTWH(
            -view.translate.dx / view.scale,
            -view.translate.dy / view.scale,
            settings.size.width / view.scale,
            settings.size.height / view.scale,
          );
          if (!reveals.any(
            (r) => r.start <= t && graphicBounds(r.graphic).overlaps(rect),
          )) {
            throw const OutputValidationFailure(
              'A camera move focuses on artwork before it appears.',
            );
          }
        }
      }
    }
    scenes.add(scene.copyWith(graphics: graphics, cameras: cameras));
  }
  return source.copyWith(settings: settings, scenes: scenes);
}

/// Conservative offline fallback and starting point: keep relationships intact,
/// uniformly fit each scene's visible artwork and center it in the new frame.
OutputVariant fitOutput(
  DoodleProject source,
  int width,
  int height, {
  String? id,
  String? name,
}) {
  final target = source.settings
      .copyWith(videoWidth: width, videoHeight: height)
      .size;
  final scenes = <OutputScene>[];
  const marginFraction = .07;
  for (final s in source.scenes) {
    final visible = s.graphics.where((g) => g.visible).toList();
    Rect? bounds;
    for (final g in visible) {
      final b = graphicBounds(g);
      bounds = bounds == null ? b : bounds.expandToInclude(b);
    }
    bounds ??= Offset.zero & source.settings.size;
    final sameAspect =
        (target.aspectRatio - source.settings.size.aspectRatio).abs() < 1e-9;
    final scale = sameAspect
        ? target.width / source.settings.size.width
        : math.min(
            target.width * (1 - 2 * marginFraction) / math.max(1, bounds.width),
            target.height *
                (1 - 2 * marginFraction) /
                math.max(1, bounds.height),
          );
    final dx = sameAspect ? 0.0 : target.width / 2 - bounds.center.dx * scale,
        dy = sameAspect ? 0.0 : target.height / 2 - bounds.center.dy * scale;
    scenes.add(
      OutputScene(
        sceneId: s.id,
        placements: [
          for (final g in s.graphics)
            OutputPlacement(
              graphicId: g.id,
              x: g.x * scale + dx,
              y: g.y * scale + dy,
              scale: scale,
              rotation: g.rotation,
            ),
        ],
      ),
    );
  }
  return OutputVariant(
    id: id ?? newId(),
    name: name ?? '$width × $height',
    width: width,
    height: height,
    sourceRevision: outputRevision(source),
    scenes: scenes,
  );
}

final _revisions = Expando<String>();
String outputRevision(DoodleProject source) =>
    _revisions[source] ??= outputSourceRevision(source.toJson());
