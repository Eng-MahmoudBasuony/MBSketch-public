import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/project.dart';
import 'artwork.dart';
import 'grip_footprint.dart';
import 'ink_hand_painter.dart';
import 'wrist_edge.dart';

const silhouetteKey = 'MBSketchHandSilhouetteV1';

/// Alpha samples in logical hand coordinates relative to the calibrated nib.
/// The source is rendered once with the same orientation as the final sprite.
class HandSilhouette {
  HandSilhouette(this.shape, this.samples);
  final GripShape shape;
  final List<Offset> samples;
  static final _cache = Expando<HandSilhouette>();

  static Future<HandSilhouette?> prepare(
    ArtworkStore store,
    ProjectSettings settings,
  ) async {
    final shape = gripShape(store, settings);
    final image = settings.hand == 5
        ? store.customHands[settings.customHand]
        : store.hands[settings.hand];
    if (shape == null || image == null || shape.radius <= 0) return null;
    final cached = _cache[image];
    if (cached != null && cached.shape == shape) return cached;
    final size = settings.hand == 5
        ? store.customHandSizes[settings.customHand]!
        : store.handSizes[settings.hand]!;
    final extent =
        shape.radius / .19 * math.sqrt(1 + math.pow(size.aspectRatio, 2));
    if (!extent.isFinite) return null;
    const side = 96;
    final unit = extent * 2 / side;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..translate(side / 2, side / 2)
      ..scale(1 / unit);
    paintInkHand(canvas, store, settings, const InkHandPose(Offset.zero, 1));
    if (settings.hand < 4) {
      softenWristEdge(
        canvas,
        Rect.fromCircle(center: Offset.zero, radius: extent),
        Offset.zero,
        shape.radius * 5,
      );
    }
    final picture = recorder.endRecording();
    Image? mask;
    try {
      mask = await picture.toImage(side, side);
      final pixels = await mask.toByteData();
      if (pixels == null) return null;
      final points = <Offset>[];
      for (int y = 0; y < side; y++) {
        for (int x = 0; x < side; x++) {
          if (pixels.getUint8(4 * (y * side + x) + 3) < 96) continue;
          points.add(
            Offset((x + .5 - side / 2) * unit, (y + .5 - side / 2) * unit),
          );
        }
      }
      if (points.isEmpty) return null;
      return _cache[image] = HandSilhouette(shape, List.unmodifiable(points));
    } on Exception {
      return null;
    } finally {
      mask?.dispose();
      picture.dispose();
    }
  }
}
