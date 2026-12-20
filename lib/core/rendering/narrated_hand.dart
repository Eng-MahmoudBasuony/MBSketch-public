import '../document/domain/project.dart';
import 'contour_ink.dart';
import 'letter_strokes.dart';
import 'object_guides.dart';
import 'pen_pacing.dart';
import 'voice_clock.dart';
import 'wrist_motion.dart';

/// Opt in on explicit narration sync only. Independent pen layers need no
/// color schedule or inter-layer flight to animate their grip.
Graphic enableNarratedHand(Graphic graphic) {
  final data = graphic.sourceJson;
  if (data[voiceClockKey] == null) return graphic;
  final finish = enableNarratedColor(graphic);
  if (!identical(finish, graphic) ||
      (data[strokePressureKey] == true && data[pressureInkKey] == true) ||
      (data[penPacingKey] != true && writingGuide(graphic) == null)) {
    return finish;
  }
  return graphic.copyWith(
    sourceJson: {...data, strokePressureKey: true, pressureInkKey: true},
  );
}
