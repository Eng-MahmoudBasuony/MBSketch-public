import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/drawing_recent_colors_store.dart';
export '../domain/drawing_recent_colors_store.dart';

class DrawingRecentColorsState {
  DrawingRecentColorsState(Iterable<int> colors, {this.saveFailed = false})
    : colors = List.unmodifiable(colors);
  final List<int> colors;
  final bool saveFailed;
}

/// A bounded MRU preference, independent of artwork and pointer drafts.
/// At most one write and one latest snapshot are retained during slow storage.
class DrawingRecentColorsCubit extends Cubit<DrawingRecentColorsState> {
  DrawingRecentColorsCubit({this.store})
    : super(DrawingRecentColorsState(const [])) {
    _loading = store != null;
    ready = store == null ? Future.value() : _load();
  }
  static const limit = drawingRecentColorLimit;
  final DrawingRecentColorsStore? store;
  late final Future<void> ready;
  bool _loading = true, _closing = false, _failed = false;
  List<int> _colors = const [];
  List<int>? _pending;
  Future<void>? _writer;

  static List<int> _bounded(Iterable<int> values) {
    final colors = <int>[];
    for (final value in values) {
      if (value < 0 || value > 0xffffffff) continue;
      final color = 0xff000000 | (value & 0xffffff);
      if (!colors.contains(color)) colors.add(color);
      if (colors.length == limit) break;
    }
    return List.unmodifiable(colors);
  }

  void _publish() {
    if (!_closing && !isClosed) {
      emit(DrawingRecentColorsState(_colors, saveFailed: _failed));
    }
  }

  void record(int color) {
    if (_closing || isClosed || color < 0 || color > 0xffffffff) return;
    final opaque = 0xff000000 | (color & 0xffffff);
    if (_colors.isNotEmpty && _colors.first == opaque && !_failed) return;
    _colors = _bounded([opaque, ..._colors]);
    _failed = false;
    _publish();
    if (store != null && !_loading) _save();
  }

  Future<void> _load() async {
    try {
      final saved = await store!.read();
      final changed = _colors.isNotEmpty;
      _colors = _bounded([..._colors, ...saved]);
      _loading = false;
      if (changed) _save();
    } catch (_) {
      _failed = true;
      _loading = false;
      if (_colors.isNotEmpty) _save();
    }
    _publish();
  }

  void _save() {
    _pending = _colors;
    _writer ??= _drain();
  }

  Future<void> _drain() async {
    // The first await also ensures _writer is assigned before it is cleared.
    await Future<void>.value();
    while (_pending != null) {
      final colors = _pending!;
      _pending = null;
      try {
        await store!.write(colors);
        _failed = false;
      } catch (_) {
        _failed = true;
      }
      _publish();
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
