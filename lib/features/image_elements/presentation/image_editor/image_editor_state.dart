part of 'image_editor_cubit.dart';

class ImageEditorState {
  ImageEditorState({
    required this.crop,
    required Map<String, dynamic> style,
    required this.delay,
    required this.duration,
    Set<String> invalidColors = const {},
    this.applying = false,
    this.preparationFailed = false,
  }) : style = Map.unmodifiable(style),
       invalidColors = Set.unmodifiable(invalidColors);

  final Rect crop;
  final Map<String, dynamic> style;
  final double delay, duration;
  final Set<String> invalidColors;
  final bool applying, preparationFailed;
  bool get canApply => !applying && invalidColors.isEmpty;

  ImageEditorState copyWith({
    Rect? crop,
    Map<String, dynamic>? style,
    double? delay,
    double? duration,
    Set<String>? invalidColors,
    bool? applying,
    bool? preparationFailed,
  }) => ImageEditorState(
    crop: crop ?? this.crop,
    style: style ?? this.style,
    delay: delay ?? this.delay,
    duration: duration ?? this.duration,
    invalidColors: invalidColors ?? this.invalidColors,
    applying: applying ?? this.applying,
    preparationFailed: preparationFailed ?? this.preparationFailed,
  );
}
