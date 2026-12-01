part of 'text_editor_cubit.dart';

class TextEditorState {
  const TextEditorState({
    required this.graphic,
    this.preview,
    this.busy = false,
    this.error,
  });
  final Graphic graphic;
  final TextPreview? preview;
  final bool busy;
  final String? error;
  bool get valid =>
      (graphic.text ?? '').trim().isNotEmpty &&
      graphic.fontSize >= 1 &&
      graphic.fontSize <= 1000 &&
      graphic.fontSize.isFinite;
  TextEditorState copyWith({
    Graphic? graphic,
    TextPreview? preview,
    bool? busy,
    String? error,
    bool clearPreview = false,
  }) => TextEditorState(
    graphic: graphic ?? this.graphic,
    preview: clearPreview ? null : preview ?? this.preview,
    busy: busy ?? this.busy,
    error: error,
  );
}
