import 'dart:ui';

import '../../../core/document/domain/element_exit.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/rendering/artwork.dart';
import '../../../core/rendering/element_exit_plan.dart';
import '../../../core/rendering/stroke_reveal.dart';
import '../../../core/rendering/timeline.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_path.dart';
import '../domain/video_annotation_document.dart';
import '../domain/video_tracking_target.dart';

/// Document geometry is in oriented source pixels. The established ink renderer
/// uses the project's normalized canvas; tracking translations cross this same
/// boundary without depending on window size, device DPI or editor zoom.
class VideoInkCoordinates {
  VideoInkCoordinates(VideoAnnotationDocument document)
    : settings = document.drawingSettings.copyWith(
        videoWidth: document.source.width,
        videoHeight: document.source.height,
      ) {
    sourceToCanvas = settings.size.width / document.source.width;
  }
  final ProjectSettings settings;
  late final double sourceToCanvas;
  Size get size => settings.size;

  FrameTransform canvasTransform(FrameTransform source) => FrameTransform(
    source.a,
    source.b,
    source.tx * sourceToCanvas,
    source.c,
    source.d,
    source.ty * sourceToCanvas,
  );
}

class PreparedVideoInk {
  PreparedVideoInk({
    required this.annotation,
    required this.plan,
    this.target,
    this.viewport,
  }) : paintPlans = List.unmodifiable([plan]);
  final VideoAnnotation annotation;
  final GraphicPlan plan;
  final VideoTrackingTarget? target;
  final Rect? viewport;
  // Reused by the renderer; never create a single-plan list per frame.
  final List<GraphicPlan> paintPlans;

  /// A held VFR image uses its actual PTS for tracking while the drawing clock
  /// continues independently. Missing, stale and invalid tracking stays hidden.
  FrameTransform? transformAtFrame(
    Duration displayedFrame,
    String fingerprint,
  ) {
    if (target == null) return FrameTransform.identity;
    if (target!.identity.videoFingerprint != fingerprint) return null;
    final sample = target!.path?.sampleAtFrame(displayedFrame);
    return sample?.status == TrackingStatus.valid ? sample!.transform : null;
  }
}

/// Borrows the route-owned artwork store. Geometry/path compilation happens
/// during preparation only; unchanged ink survives audio and tracking edits.
class VideoInkPlan {
  VideoInkPlan._(this.document, this.coordinates, this.ink, this._store);
  final VideoAnnotationDocument document;
  final VideoInkCoordinates coordinates;
  final List<PreparedVideoInk> ink;
  final ArtworkStore _store;
  // Completed cached loads resolve as microtasks. Yield bounded batches so a
  // large document cannot starve input/native events even on a warm cache.
  static const preparationBatchSize = 16;

  static Future<VideoInkPlan> prepare(
    VideoAnnotationDocument document,
    ArtworkStore store, {
    VideoInkPlan? previous,
    bool Function()? isCurrent,
  }) async {
    void check() {
      if (store.isDisposed) throw StateError('Artwork store is closed.');
      if (isCurrent != null && !isCurrent()) throw const PlanBuildCancelled();
    }

    check();
    // Shared preview/export preparation loads custom hand assets once in the
    // borrowed store. Painting must never decode assets or silently omit them.
    if (document.drawingSettings.hand == 5) {
      await store.loadCustomHand(document.drawingSettings.customHand);
      check();
    }
    final coordinates = VideoInkCoordinates(document);
    final targets = {for (final target in document.targets) target.id: target};
    final reusable =
        identical(previous?._store, store) &&
            previous!.coordinates.sourceToCanvas == coordinates.sourceToCanvas
        ? {for (final ink in previous.ink) ink.annotation.id: ink}
        : const <String, PreparedVideoInk>{};
    final prepared = <PreparedVideoInk>[];
    // Reveal style depends only on SVG content, not placement or annotation
    // identity. This preparation-local cache is bounded by this document and
    // discarded after planning; edited SVGs cannot retain an old style.
    final revealStyles = <String?, (bool, CenterlineInk?)>{};
    var visited = 0;
    for (final annotation in document.annotations) {
      if (visited > 0 && visited % preparationBatchSize == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      visited++;
      check();
      if (!annotation.graphic.visible) continue;
      final old = reusable[annotation.id];
      final graphic = annotation.graphic;
      final scale = coordinates.sourceToCanvas;
      final unchanged = identical(old?.annotation, annotation);
      final normalized = unchanged
          ? old!.plan.graphic
          : graphic.copyWith(
              x: graphic.x * scale,
              y: graphic.y * scale,
              width: graphic.width * scale,
              height: graphic.height * scale,
              fontSize: graphic.fontSize * scale,
            );
      final reuseArtwork =
          old != null && store.key(old.plan.graphic) == store.key(normalized);
      final artwork = reuseArtwork
          ? old.plan.artwork
          : await store.load(normalized);
      check();
      final timing = annotation.timing;
      final reveal = unchanged
          ? (old!.plan.penAlignedReveal, old.plan.centerlineInk)
          : revealStyles.putIfAbsent(
              graphic.svg,
              () => old != null && old.annotation.graphic.svg == graphic.svg
                  ? (old.plan.penAlignedReveal, old.plan.centerlineInk)
                  : (
                      usesPenAlignedReveal(graphic.svg),
                      CenterlineInk.parse(graphic.svg),
                    ),
            );
      double seconds(Duration value) =>
          value.inMicroseconds / Duration.microsecondsPerSecond;
      final plan = unchanged
          ? old!.plan
          : GraphicPlan(
              normalized,
              artwork,
              seconds(timing.start),
              seconds(timing.drawDuration),
              exit: timing.hold == null
                  ? null
                  : ElementExitPlan(
                      ElementExitSettings(
                        hold: seconds(timing.hold!),
                        duration: seconds(timing.exitDuration),
                        motion: annotation.exitMotion,
                        direction: annotation.exitDirection,
                      ),
                      seconds(timing.drawEnd),
                    ),
              penAlignedReveal: reveal.$1,
              centerlineInk: reveal.$2,
            );
      final target = targets[annotation.targetId];
      prepared.add(
        unchanged && identical(old!.target, target)
            ? old
            : PreparedVideoInk(
                annotation: annotation,
                plan: plan,
                target: target,
                viewport: target == null
                    ? null
                    : Rect.fromLTWH(
                        target.viewport.x * scale,
                        target.viewport.y * scale,
                        target.viewport.width * scale,
                        target.viewport.height * scale,
                      ),
              ),
      );
    }
    return VideoInkPlan._(
      document,
      coordinates,
      List.unmodifiable(prepared),
      store,
    );
  }
}
