import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/project.dart';
import '../engine/artwork.dart';

class TextPreview {
  const TextPreview(this.png, this.size, this.warnings);
  final Uint8List png;
  final ui.Size size;
  final List<String> warnings;
}

typedef TextPreviewLoader = Future<TextPreview> Function(Graphic graphic);

/// Rasterizes the actual export artwork, rather than a substitute UI font.
Future<TextPreview> renderTextPreview(Graphic graphic) async {
  final store = ArtworkStore();
  try {
    final artwork = await store.load(graphic);
    final scale = math.min(
      2.0,
      math.min(1200 / artwork.size.width, 480 / artwork.size.height),
    );
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..scale(scale)
      ..drawPicture(artwork.picture);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        math.max(1, (artwork.size.width * scale).ceil()),
        math.max(1, (artwork.size.height * scale).ceil()),
      );
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        return TextPreview(
          bytes!.buffer.asUint8List(),
          artwork.size,
          List.unmodifiable(artwork.warnings),
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    await store.dispose();
  }
}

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

class TextEditorCubit extends Cubit<TextEditorState> {
  TextEditorCubit(Graphic graphic, {TextPreviewLoader? loader})
    : loader = loader ?? renderTextPreview,
      super(TextEditorState(graphic: graphic));
  final TextPreviewLoader loader;
  Timer? _timer;
  int _revision = 0;
  void update(Graphic graphic) {
    _timer?.cancel();
    final revision = ++_revision;
    emit(state.copyWith(graphic: graphic, busy: true, clearPreview: true));
    if (!state.valid) {
      emit(state.copyWith(busy: false));
      return;
    }
    _timer = Timer(const Duration(milliseconds: 220), () async {
      try {
        final preview = await loader(graphic);
        if (!isClosed && revision == _revision) {
          emit(state.copyWith(preview: preview, busy: false));
        }
      } catch (_) {
        if (!isClosed && revision == _revision) {
          emit(
            state.copyWith(
              busy: false,
              error: 'Unable to render this font. Choose another font file.',
            ),
          );
        }
      }
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _revision++;
    return super.close();
  }
}
