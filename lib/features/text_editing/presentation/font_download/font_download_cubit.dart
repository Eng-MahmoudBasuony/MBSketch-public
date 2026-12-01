import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/downloadable_fonts.dart';

part 'font_download_state.dart';

class FontDownloadCubit extends Cubit<FontDownloadState> {
  FontDownloadCubit(this.repository) : super(const FontDownloadState());
  final DownloadableFonts repository;
  Future<void> load() async {
    try {
      final fonts = await repository.catalog();
      final saved = <String>{};
      for (final font in fonts) {
        if (await repository.cached(font) != null) saved.add(font.id);
      }
      if (!isClosed) {
        emit(
          state.copyWith(
            fonts: List.unmodifiable(fonts),
            saved: Set.unmodifiable(saved),
            loading: false,
          ),
        );
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            loading: false,
            error: 'Unable to load fonts. Try again.',
          ),
        );
      }
    }
  }

  Future<Uint8List?> obtain(DownloadableFont font) async {
    if (state.busy != null) return null;
    emit(state.copyWith(busy: font.id));
    try {
      final bytes = await repository.obtain(font);
      if (!isClosed) {
        emit(
          state.copyWith(saved: Set.unmodifiable({...state.saved, font.id})),
        );
      }
      return bytes;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            error: 'Could not download the font. Check your connection and try again.',
          ),
        );
      }
      return null;
    }
  }
}
