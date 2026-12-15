import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/contracts/font_download_repository.dart';

part 'font_download_state.dart';

class FontDownloadCubit extends Cubit<FontDownloadState> {
  FontDownloadCubit(this.repository) : super(const FontDownloadState());
  final FontDownloadRepository repository;
  int _loadRevision = 0;
  bool _closing = false;
  final Set<String> _downloadsSinceLoadStarted = {};

  bool _acceptsLoad(int revision) =>
      !_closing && !isClosed && revision == _loadRevision;

  Future<void> load() async {
    if (_closing || isClosed) return;
    final revision = ++_loadRevision;
    _downloadsSinceLoadStarted.clear();
    emit(state.copyWith(loading: true, clearCatalogError: true));
    try {
      final fonts = await repository.catalog();
      if (!_acceptsLoad(revision)) return;
      final saved = <String>{};
      for (final font in fonts) {
        final cached = await repository.cached(font);
        if (!_acceptsLoad(revision)) return;
        if (cached != null) saved.add(font.id);
      }
      if (_acceptsLoad(revision)) {
        emit(
          state.copyWith(
            fonts: List.unmodifiable(fonts),
            // Cache reads can overlap a successful download in this dialog.
            saved: Set.unmodifiable({...saved, ..._downloadsSinceLoadStarted}),
            loading: false,
          ),
        );
      }
    } catch (_) {
      if (_acceptsLoad(revision)) {
        emit(
          state.copyWith(
            loading: false,
            catalogError: 'Unable to load fonts. Try again.',
          ),
        );
      }
    }
  }

  Future<Uint8List?> obtain(DownloadableFont font) async {
    if (_closing || isClosed || state.busy != null) return null;
    emit(state.copyWith(busy: font.id, clearDownloadError: true));
    try {
      final bytes = await repository.obtain(font);
      if (_closing || isClosed) return null;
      _downloadsSinceLoadStarted.add(font.id);
      emit(
        state.copyWith(
          saved: Set.unmodifiable({...state.saved, font.id}),
          clearBusy: true,
        ),
      );
      return bytes;
    } catch (_) {
      if (!_closing && !isClosed) {
        emit(
          state.copyWith(
            clearBusy: true,
            downloadError: 'Could not download the font. Check your connection and try again.',
          ),
        );
      }
      return null;
    }
  }

  @override
  Future<void> close() {
    _closing = true;
    _loadRevision++;
    return super.close();
  }
}
