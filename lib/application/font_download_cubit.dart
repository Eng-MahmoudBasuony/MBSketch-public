import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../infrastructure/downloadable_fonts.dart';

class FontDownloadState {
  const FontDownloadState({
    this.fonts = const [],
    this.saved = const {},
    this.busy,
    this.error,
    this.loading = true,
  });
  final List<DownloadableFont> fonts;
  final Set<String> saved;
  final String? busy, error;
  final bool loading;
  FontDownloadState copyWith({
    List<DownloadableFont>? fonts,
    Set<String>? saved,
    String? busy,
    String? error,
    bool? loading,
  }) => FontDownloadState(
    fonts: fonts ?? this.fonts,
    saved: saved ?? this.saved,
    busy: busy,
    error: error,
    loading: loading ?? this.loading,
  );
}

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
