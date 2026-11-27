import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Small value objects only: palettes never retain artwork or editor state.
class DrawingPalette {
  DrawingPalette({required this.name, required Iterable<int> colors})
    : colors = List.unmodifiable(colors);
  final String name;
  final List<int> colors;
  static const colorLimit = 8, nameLimit = 40;
  static DrawingPalette? validated(String name, Iterable<int> values) {
    final label = name.trim();
    if (label.isEmpty || label.runes.length > nameLimit) return null;
    final colors = <int>[];
    for (final value in values) {
      if (value < 0 || value > 0xffffffff) continue;
      final color = 0xff000000 | (value & 0xffffff);
      if (!colors.contains(color)) colors.add(color);
      if (colors.length == colorLimit) break;
    }
    return colors.isEmpty ? null : DrawingPalette(name: label, colors: colors);
  }

  @override
  bool operator ==(Object other) =>
      other is DrawingPalette &&
      name == other.name &&
      listEquals(colors, other.colors);
  @override
  int get hashCode => Object.hash(name, Object.hashAll(colors));
}

abstract interface class DrawingPalettesStore {
  Future<List<DrawingPalette>> read();
  Future<void> write(List<DrawingPalette> palettes);
}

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

/// Editing waits for loading, so unread stored palettes cannot be overwritten.
/// Writes are serialized with only one latest bounded snapshot pending.
class DrawingPalettesCubit extends Cubit<DrawingPalettesState> {
  DrawingPalettesCubit({this.store})
    : super(DrawingPalettesState(loading: store != null)) {
    _ready = store == null ? Future.value() : _load();
  }
  static const limit = 12;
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
