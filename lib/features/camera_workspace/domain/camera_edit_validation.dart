import '../../../core/document/domain/project.dart';
import '../../focus/domain/focus_effect.dart';

/// Validates values returned by the existing camera dialog against the scene
/// selected by its caller at the original post-dialog validation boundary.
CameraMove validateCameraEdit(Map<String, dynamic> values, Scene scene) {
  if (number(values['StartTime']) < 0 ||
      number(values['EndTime']) <= number(values['StartTime'])) {
    throw const FormatException('Camera end must follow its start.');
  }
  final result = CameraMove.fromJson(values);
  if (!result.enabled) return result;
  for (final existing in scene.cameras) {
    final focus = FocusEffect.of(existing);
    if (focus != null &&
        result.start < (focus.returnToStart ? focus.end : double.infinity) &&
        result.end > focus.start) {
      throw const FormatException(
        'Focus overlaps an existing camera effect. Choose another time.',
      );
    }
  }
  return result;
}
