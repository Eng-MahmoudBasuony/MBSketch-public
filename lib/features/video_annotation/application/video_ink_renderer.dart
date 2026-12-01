import 'dart:ui';
import 'dart:typed_data';

import '../../../core/rendering/renderer.dart';
import '../domain/frame_transform.dart';
import 'video_ink_plan.dart';

/// The same overlay renderer is used for preview and exported frames. It owns
/// neither artwork nor textures. The caller paints the oriented source video,
/// then supplies its exact displayed PTS and the single media-clock position.
class VideoInkRenderer {
  VideoInkRenderer(this.inkRenderer);
  // Synchronous Canvas.transform copies this matrix. One scratch buffer belongs
  // to this renderer; it is never shared across isolates or retained by Canvas.
  final _matrix = Float64List(16);
  final DoodleRenderer inkRenderer;

  void paint(
    Canvas canvas,
    Size destination,
    VideoInkPlan prepared, {
    required Duration displayedFrame,
    required Duration clockTime,
    bool showHand = true,
    bool usePreviewCache = true,
    Map<String, Offset> annotationOffsets = const {},
  }) {
    if (destination.isEmpty || !destination.isFinite) return;
    final coordinates = prepared.coordinates;
    final time = clockTime.inMicroseconds / Duration.microsecondsPerSecond;
    InkHandPose? activeHand;
    FrameTransform? handTransform;
    Rect? handViewport;
    Offset? handOffset;
    canvas.save();
    canvas.clipRect(Offset.zero & destination);
    canvas.scale(
      destination.width / coordinates.size.width,
      destination.height / coordinates.size.height,
    );
    for (final ink in prepared.ink) {
      final transform = ink.transformAtFrame(
        displayedFrame,
        prepared.document.source.fingerprint,
      );
      if (transform == null) continue;
      canvas.save();
      if (ink.viewport != null) canvas.clipRect(ink.viewport!);
      _transform(canvas, transform, coordinates.sourceToCanvas);
      final offset = annotationOffsets[ink.annotation.id];
      if (offset != null) {
        canvas.translate(
          offset.dx * coordinates.sourceToCanvas,
          offset.dy * coordinates.sourceToCanvas,
        );
      }
      final pose = inkRenderer.paintInk(
        canvas,
        coordinates.settings,
        ink.paintPlans,
        time,
        showHand: false,
        usePreviewCache: usePreviewCache,
      );
      canvas.restore();
      if (pose != null) {
        // Timing conflicts are reported by the document and block export. A
        // draft still displays deterministically with the last active pen.
        activeHand = pose;
        handTransform = transform;
        handViewport = ink.viewport;
        handOffset = offset;
      }
    }
    if (showHand && activeHand != null) {
      canvas.save();
      if (handViewport != null) canvas.clipRect(handViewport);
      _transform(canvas, handTransform!, coordinates.sourceToCanvas);
      if (handOffset != null) {
        canvas.translate(
          handOffset.dx * coordinates.sourceToCanvas,
          handOffset.dy * coordinates.sourceToCanvas,
        );
      }
      inkRenderer.paintHand(canvas, coordinates.settings, activeHand);
      canvas.restore();
    }
    canvas.restore();
  }

  void _transform(Canvas canvas, FrameTransform value, double scale) {
    // Canvas consumes a column-major 4x4 affine transform. Tracking stays in
    // source pixels; only translations need conversion to normalized canvas.
    value.writeMatrix4(_matrix, translationScale: scale);
    canvas.transform(_matrix);
  }
}
