import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/project.dart';

import '../../drawing/domain/drawing_geometry.dart';
import '../../drawing/domain/drawing_stroke.dart';
import '../domain/annotation_timing.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_path.dart';
import '../domain/video_annotation_document.dart';

/// Immutable gesture context freezes the image/target the user drew on. Playback
/// must be paused while editing; a changed target cannot adopt an old gesture.
class VideoDrawingAnchor {
  VideoDrawingAnchor._(
    this.documentId,
    this.fingerprint,
    this.frame,
    this.targetId,
    this.targetIdentity,
    this.transform,
  );
  final String documentId, fingerprint;
  final Duration frame;
  final String? targetId;
  final TrackingIdentity? targetIdentity;
  final FrameTransform transform;

  factory VideoDrawingAnchor.capture(
    VideoAnnotationDocument document,
    Duration displayedFrame, {
    String? targetId,
  }) {
    if (document.source.frameAt(displayedFrame) != displayedFrame) {
      throw ArgumentError('Drawing must address a displayed source frame.');
    }
    TrackingIdentity? identity;
    var transform = FrameTransform.identity;
    if (targetId != null) {
      final target = document.targets.where((t) => t.id == targetId).single;
      final sample = target.path?.sampleAtFrame(displayedFrame);
      if (target.identity.videoFingerprint != document.source.fingerprint ||
          sample?.status != TrackingStatus.valid) {
        throw StateError('Cannot draw on an unavailable target.');
      }
      identity = target.identity;
      transform = sample!.transform!;
    }
    return VideoDrawingAnchor._(
      document.id,
      document.source.fingerprint,
      displayedFrame,
      targetId,
      identity,
      transform,
    );
  }

  void validate(VideoAnnotationDocument document) {
    final current = VideoDrawingAnchor.capture(
      document,
      frame,
      targetId: targetId,
    );
    if (document.id != documentId ||
        current.fingerprint != fingerprint ||
        current.targetIdentity != targetIdentity ||
        current.transform != transform) {
      throw StateError(
        'Drawing gesture belongs to a changed source or target.',
      );
    }
  }

  double supportedDrawingScale() {
    final scale = math.sqrt(
      transform.a * transform.a + transform.c * transform.c,
    );
    // The qualified tracker produces rotation plus uniform zoom. Skew or
    // reflection requires affine geometry editing rather than preset distortion.
    const similarityTolerance = 1e-8;
    if ((transform.a - transform.d).abs() > similarityTolerance ||
        (transform.b + transform.c).abs() > similarityTolerance ||
        scale == 0) {
      throw UnsupportedError(
        'Drawing on skewed or reflected targets is not qualified.',
      );
    }
    return scale;
  }
}

/// Reuses established vector geometry and returns a new independent document.
/// Pointer moves never enter document history; the completed stroke commits once.
class VideoAnnotationEdits {
  /// A library asset is copied, never moved from or written back to its owner.
  /// Placement is authored on the paused image and saved in target coordinates.
  static VideoAnnotationDocument addGraphic({
    required VideoAnnotationDocument document,
    required VideoDrawingAnchor anchor,
    required Graphic graphic,
    required Rect displayedBounds,
    required AnnotationTiming timing,
  }) {
    anchor.validate(document);
    if (!displayedBounds.isFinite ||
        displayedBounds.isEmpty ||
        displayedBounds.left < 0 ||
        displayedBounds.top < 0 ||
        displayedBounds.right > document.source.width ||
        displayedBounds.bottom > document.source.height ||
        !graphic.width.isFinite ||
        graphic.width <= 0 ||
        !graphic.height.isFinite ||
        graphic.height <= 0 ||
        !graphic.rotation.isFinite ||
        (graphic.svg == null && graphic.text == null)) {
      throw ArgumentError('Invalid library placement.');
    }
    final inverse = anchor.transform.inverse;
    final scale = anchor.supportedDrawingScale();
    final center = inverse.map(
      displayedBounds.center.dx,
      displayedBounds.center.dy,
    );
    final width = displayedBounds.width / scale;
    final height = displayedBounds.height / scale;
    final placed = graphic.copyWith(
      id: newId(),
      clearGroup: true,
      visible: true,
      locked: false,
      x: center.x - width / 2,
      y: center.y - height / 2,
      width: width,
      height: height,
      fontSize: graphic.fontSize * width / graphic.width,
      rotation: graphic.rotation + math.atan2(inverse.c, inverse.a),
    );
    return document.copyWith(
      annotations: [
        ...document.annotations,
        VideoAnnotation(
          graphic: placed,
          timing: timing,
          targetId: anchor.targetId,
        ),
      ],
    );
  }

  /// Timing edits preserve artwork, target identity and exit configuration. The
  /// caller commits this once, after reviewing conflicts against source duration.
  static VideoAnnotationDocument retime(
    VideoAnnotationDocument document,
    String annotationId,
    AnnotationTiming timing,
  ) {
    final previous = document.annotations
        .where((a) => a.id == annotationId)
        .single;
    if (previous.graphic.locked) {
      throw StateError('Locked annotation cannot be retimed.');
    }
    final old = previous.timing;
    if (old.start == timing.start &&
        old.drawDuration == timing.drawDuration &&
        old.hold == timing.hold &&
        old.exitDuration == timing.exitDuration) {
      return document;
    }
    return document.copyWith(
      annotations: [
        for (final annotation in document.annotations)
          identical(annotation, previous)
              ? VideoAnnotation(
                  graphic: annotation.graphic,
                  timing: timing,
                  targetId: annotation.targetId,
                  exitMotion: annotation.exitMotion,
                  exitDirection: annotation.exitDirection,
                )
              : annotation,
      ],
    );
  }

  static VideoAnnotationDocument addStroke({
    required VideoAnnotationDocument document,
    required VideoDrawingAnchor anchor,
    required DrawingStroke stroke,
    required AnnotationTiming timing,
    required String name,
  }) {
    anchor.validate(document);
    if (stroke.tool == DrawingTool.select ||
        stroke.points.length < 2 ||
        !stroke.style.width.isFinite ||
        stroke.style.width <= 0 ||
        stroke.points.any(
          (p) =>
              !p.dx.isFinite ||
              !p.dy.isFinite ||
              p.dx < 0 ||
              p.dy < 0 ||
              p.dx > document.source.width ||
              p.dy > document.source.height,
        )) {
      throw ArgumentError('Invalid video drawing stroke.');
    }
    final transform = anchor.transform;
    final scale = anchor.supportedDrawingScale();
    // Generate the exact displayed shape first, then map its geometry back.
    // Transforming only two pointer endpoints would change rotated presets.
    final displayed = DrawingGeometry.graphic(stroke, name: name);
    final inverse = transform.inverse;
    final center = inverse.map(
      displayed.rect.center.dx,
      displayed.rect.center.dy,
    );
    final width = displayed.width / scale, height = displayed.height / scale;
    final graphic = displayed.copyWith(
      x: center.x - width / 2,
      y: center.y - height / 2,
      width: width,
      height: height,
      rotation: math.atan2(inverse.c, inverse.a),
    );
    return document.copyWith(
      annotations: [
        ...document.annotations,
        VideoAnnotation(
          graphic: graphic,
          timing: timing,
          targetId: anchor.targetId,
        ),
      ],
    );
  }

  /// Coordinates remain in the saved target anchor (or source pixels when
  /// unlinked). Geometry changes never rewrite artwork, timing or tracking.
  static VideoAnnotation changeGeometry(
    VideoAnnotation annotation, {
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
  }) {
    if (annotation.graphic.locked) {
      throw StateError('Locked annotation cannot be transformed.');
    }
    if ([x, y, width, height, rotation].any((v) => v != null && !v.isFinite) ||
        (width != null && width <= 0) ||
        (height != null && height <= 0)) {
      throw ArgumentError('Invalid annotation geometry.');
    }
    final graphic = annotation.graphic;
    if ((x == null || x == graphic.x) &&
        (y == null || y == graphic.y) &&
        (width == null || width == graphic.width) &&
        (height == null || height == graphic.height) &&
        (rotation == null || rotation == graphic.rotation)) {
      return annotation;
    }
    return VideoAnnotation(
      graphic: graphic.copyWith(
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
      ),
      timing: annotation.timing,
      targetId: annotation.targetId,
      exitMotion: annotation.exitMotion,
      exitDirection: annotation.exitDirection,
    );
  }

  static VideoAnnotationDocument remove(
    VideoAnnotationDocument document,
    String annotationId,
  ) {
    final matching = document.annotations.where((a) => a.id == annotationId);
    if (matching.isEmpty) return document;
    if (matching.single.graphic.locked) {
      throw StateError('Locked annotation cannot be removed.');
    }
    return document.copyWith(
      annotations: document.annotations.where((a) => a.id != annotationId),
    );
  }
}
