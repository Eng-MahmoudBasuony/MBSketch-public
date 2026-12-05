import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/drawing_palette.dart';
export '../domain/drawing_palette.dart';

class DrawingPalettesState {
  DrawingPalettesState({
    Iterable<DrawingPalette> palettes = const [],
    this.loading = false,
    this.loadFailed = false,
    this.saveFailed = false,
  }) : palettes = List.unmodifiable(palettes);
  final List<DrawingPalette> palettes;
  final bool loading, loadFailed, saveFailed;
  @override
  bool operator ==(Object other) =>
      other is DrawingPalettesState &&
      loading == other.loading &&
      loadFailed == other.loadFailed &&
      saveFailed == other.saveFailed &&
      listEquals(palettes, other.palettes);
  @override
  int get hashCode =>
      Object.hash(loading, loadFailed, saveFailed, Object.hashAll(palettes));
}

enum PaletteSaveResult { saved, unavailable, invalid, duplicate, full }

enum PaletteNameIssue { invalid, duplicate, unavailable, full }

class PaletteNameValidation {
  const PaletteNameValidation(this.name, [this.issue]);
  final String name;
  final PaletteNameIssue? issue;
  bool get valid => issue == null;
}

/// Editing waits for loading, so unread stored palettes cannot be overwritten.
/// Writes are serialized with only one latest bounded snapshot pending.
class DrawingPalettesCubit extends Cubit<DrawingPalettesState> {
  DrawingPalettesCubit({this.store})
    : super(DrawingPalettesState(loading: store != null)) {
    _ready = store == null ? Future.value() : _load();
  }
  static const limit = drawingPaletteLimit;
  final DrawingPalettesStore? store;
  late Future<void> _ready;
  Future<void> get ready => _ready;
  Future<void>? _writer;
  List<DrawingPalette>? _pending;
  bool _closing = false;
  bool get editable =>
      !_closing && !isClosed && !state.loading && !state.loadFailed;

  Future<void> _load() async {
    try {
      final values = await store!.read();
      final palettes = <DrawingPalette>[];
      for (final value in values) {
        final palette = DrawingPalette.validated(value.name, value.colors);
        if (palette == null ||
            palettes.any(
              (p) => p.name.toLowerCase() == palette.name.toLowerCase(),
            )) {
          continue;
        }
        palettes.add(palette);
        if (palettes.length == limit) break;
      }
      if (!_closing && !isClosed) {
        emit(DrawingPalettesState(palettes: palettes));
      }
    } catch (_) {
      if (!_closing && !isClosed) emit(DrawingPalettesState(loadFailed: true));
    }
  }

  void retry() {
    if (_closing || isClosed || state.loading) return;
    if (state.loadFailed) {
      emit(DrawingPalettesState(loading: true));
      _ready = _load();
    } else if (state.saveFailed) {
      _save();
    }
  }

  /// Checks an uncommitted dialog name without adding a palette or writing.
  /// Name/duplicate errors retain their precedence over a temporarily disabled
  /// catalog, matching the existing editor's validation behavior.
  PaletteNameValidation validateName(String input) {
    final name = input.trim();
    if (!DrawingPalette.validName(name)) {
      return PaletteNameValidation(name, PaletteNameIssue.invalid);
    }
    if (state.palettes.any(
      (palette) => palette.name.toLowerCase() == name.toLowerCase(),
    )) {
      return PaletteNameValidation(name, PaletteNameIssue.duplicate);
    }
    if (!editable) {
      return PaletteNameValidation(name, PaletteNameIssue.unavailable);
    }
    if (state.palettes.length >= limit) {
      return PaletteNameValidation(name, PaletteNameIssue.full);
    }
    return PaletteNameValidation(name);
  }

  PaletteSaveResult save(String name, Iterable<int> colors) {
    if (!editable) return PaletteSaveResult.unavailable;
    final palette = DrawingPalette.validated(name, colors);
    if (palette == null) return PaletteSaveResult.invalid;
    if (state.palettes.any(
      (p) => p.name.toLowerCase() == palette.name.toLowerCase(),
    )) {
      return PaletteSaveResult.duplicate;
    }
    if (state.palettes.length >= limit) return PaletteSaveResult.full;
    emit(DrawingPalettesState(palettes: [...state.palettes, palette]));
    _save();
    return PaletteSaveResult.saved;
  }

  void remove(String name) {
    if (!editable || !state.palettes.any((p) => p.name == name)) return;
    emit(
      DrawingPalettesState(
        palettes: state.palettes.where((p) => p.name != name),
      ),
    );
    _save();
  }

  void _save() {
    if (store == null) return;
    _pending = state.palettes;
    _writer ??= _drain();
  }

  Future<void> _drain() async {
    await Future<void>.value();
    while (_pending != null) {
      final snapshot = _pending!;
      _pending = null;
      var failed = false;
      try {
        await store!.write(snapshot);
      } catch (_) {
        failed = true;
      }
      if (!_closing && !isClosed) {
        emit(
          DrawingPalettesState(palettes: state.palettes, saveFailed: failed),
        );
      }
    }
    _writer = null;
  }

  @override
  Future<void> close() async {
    _closing = true;
    await ready;
    await _writer;
    await super.close();
  }
}
