import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/project.dart';
import 'artwork.dart';
import 'artwork_placement.dart';
import 'contour_ink.dart';
import 'stroke_reveal.dart';

const penPacingKey = 'FlutterPenPacingV1';

/// Measured in canvas units, independent of output resolution and zoom.
/// The same clock drives both suggested duration and normalized playback.
final class PenPacing {
  const PenPacing._(
    this.motion,
    this.seconds,
    this.distance,
    this.travelSeconds,
  );
  final InkMotion motion;
  final double seconds, distance, travelSeconds;

  static PenPacing? build(Graphic graphic, Artwork art) {
    final ink = CenterlineInk.parse(graphic.svg);
    final strokes = art.penStrokes;
    if (ink == null ||
        strokes.isEmpty ||
        strokes.length != art.metrics.length ||
        art.strokeClips.any((clip) => clip != null) ||
        art.writing != null ||
        art.contourReveal != null) {
      return null;
    }

    final scale = ArtworkPlacement.fit(art.size, graphic.rect.size).scale;
    if (!scale.isFinite || scale <= 0) return null;
    final builder = InkMotionBuilder();
    var seconds = 0.0, distance = 0.0, travel = 0.0;
    Offset? previous;
    for (final stroke in strokes) {
      final line = art.metrics[stroke.id.abs() - 1];
      final length = line.length * scale;
      if (!length.isFinite || length <= 0) return null;
      final gap = previous == null
          ? 0.0
          : (stroke.start - previous).distance * scale;
      // A tap still needs contact time. Longer transfers take a lifted arc.
      final lift = gap < .5 ? 0.0 : .035 + math.sqrt(gap) / 125;
      final draw = .075 + length / 720;
      final reverse = stroke.id < 0;
      final steps = (length / 4).ceil().clamp(2, 384);
      final samples = <Offset>[];
      for (var i = 0; i <= steps; i++) {
        final fraction = (reverse ? steps - i : i) / steps;
        final tangent = line.getTangentForOffset(line.length * fraction);
        if (tangent == null) return null;
        samples.add(tangent.position);
      }
      builder.add(
        line,
        ink.width,
        samples: samples,
        reverse: reverse,
        seconds: draw,
        transferSeconds: lift,
      );
      travel += lift;
      seconds += draw + lift;
      distance += length;
      previous = stroke.end;
    }
    return PenPacing._(builder.build()!, seconds, distance, travel);
  }

  double duration(double fps) => (seconds * fps).ceil() / fps;
}
