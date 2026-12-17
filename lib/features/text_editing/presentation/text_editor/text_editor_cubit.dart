import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';

part 'text_editor_state.dart';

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

class TextEditorCubit extends Cubit<TextEditorState> {
  TextEditorCubit(
    Graphic graphic, {
    TextPreviewLoader? loader,
    this.resolveFonts,
  }) : loader = loader ?? renderTextPreview,
       super(TextEditorState(graphic: graphic));
  final TextPreviewLoader loader;
  final Future<Graphic> Function(Graphic)? resolveFonts;
  bool _matchFonts = false;

  Timer? _timer;
  int _revision = 0;
  void update(Graphic graphic, {bool matchFonts = false}) {
    _matchFonts |= matchFonts;
    _timer?.cancel();
    final revision = ++_revision;
    emit(state.copyWith(graphic: graphic, busy: true, clearPreview: true));
    if (!state.valid) {
      emit(state.copyWith(busy: false));
      return;
    }
    _timer = Timer(const Duration(milliseconds: 220), () async {
      try {
        final prepared = _matchFonts && resolveFonts != null
            ? await resolveFonts!(graphic)
            : graphic;
        if (isClosed || revision != _revision) return;
        final preview = await loader(prepared);
        if (!isClosed && revision == _revision) {
          _matchFonts = false;
          emit(
            state.copyWith(graphic: prepared, preview: preview, busy: false),
          );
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
