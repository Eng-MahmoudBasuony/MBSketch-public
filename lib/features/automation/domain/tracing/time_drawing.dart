import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/pen_pacing.dart';
import '../drawing_style.dart';

/// Keep the document's normal duration field authoritative. A later manual
/// duration change stretches the motion without rewriting the user's timing.
({Graphic graphic, ProjectSettings settings, Map<String, dynamic> details})
timeDrawing(Graphic graphic, Artwork artwork, ProjectSettings settings) {
  if (settings.entrance != Entrance.handDrawn ||
      graphic.sourceJson.containsKey(graphicSynchronizationKey) ||
      graphic.sourceJson.containsKey('FlutterConnection')) {
    throw const EditFailure('UNSUPPORTED_TIMING');
  }
  final pacing = PenPacing.build(graphic, artwork);
  if (pacing == null) throw const EditFailure('UNSUPPORTED_TIMING');
  final duration = pacing.duration(settings.videoRate.fps);
  if (duration > 60) throw const EditFailure('DRAWING_TOO_LONG');
  final unchanged =
      graphic.duration == duration && graphic.sourceJson[penPacingKey] == true;
  return (
    graphic: unchanged
        ? graphic
        : graphic.copyWith(
            duration: duration,
            sourceJson: {...graphic.sourceJson, penPacingKey: true},
          ),
    settings: settings,
    details: {
      'penSeconds': duration,
      'strokeCount': artwork.penStrokes.length,
      'canvasLength': pacing.distance,
      'travelSeconds': pacing.travelSeconds,
    },
  );
}
