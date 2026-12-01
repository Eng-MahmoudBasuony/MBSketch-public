part of 'camera_draft_cubit.dart';

class CameraDraftState {
  const CameraDraftState({
    required this.move,
    this.focus,
    this.endFrame = true,
    this.error,
  });
  final CameraMove move;
  final FocusEffect? focus;
  final bool endFrame;
  final String? error;
  CameraCreationMode get mode =>
      focus == null ? CameraCreationMode.free : CameraCreationMode.focus;
}
