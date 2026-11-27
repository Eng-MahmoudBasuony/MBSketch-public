import 'package:flutter_bloc/flutter_bloc.dart';

import 'drawing_stroke.dart';
import 'drawing_tool_catalog.dart';

abstract interface class DrawingFavoritesStore {
  Future<List<String>> read();
  Future<void> write(List<String> tools);
}

class DrawingFavoritesState {
  DrawingFavoritesState(Iterable<DrawingTool> tools, {this.saveFailed = false})
    : tools = Set.unmodifiable(tools);
  final Set<DrawingTool> tools;
  final bool saveFailed;
}

/// Preferences contain at most the catalog's tool IDs, never project artwork.
/// Writes are coalesced: one in flight and one latest bounded snapshot.
class DrawingFavoritesCubit extends Cubit<DrawingFavoritesState> {
  DrawingFavoritesCubit({this.store}) : super(DrawingFavoritesState(const [])) {
    _loading = store != null;
    ready = store == null ? Future.value() : _load();
  }
  final DrawingFavoritesStore? store;
  late final Future<void> ready;
  Set<DrawingTool> _tools = const {};
  final Map<DrawingTool, bool> _changesDuringLoad = {};
  Set<DrawingTool>? _pendingSave;
  Future<void>? _saveTask;
  bool _loading = false, _saving = false, _closing = false;
  bool _saveFailed = false;

  void _publish() {
    if (!_closing && !isClosed) {
      emit(DrawingFavoritesState(_tools, saveFailed: _saveFailed));
    }
  }

  void toggle(DrawingTool tool) {
    if (_closing || isClosed || DrawingToolCatalog.preset(tool) == null) return;
    final tools = {..._tools};
    tools.contains(tool) ? tools.remove(tool) : tools.add(tool);
    _tools = Set.unmodifiable(tools);
    _saveFailed = false;
    _publish();
    if (_loading) {
      _changesDuringLoad[tool] = tools.contains(tool);
    } else {
      _queueSave();
    }
  }

  Future<void> _load() async {
    try {
      final allowed = DrawingToolCatalog.presets
          .map((p) => p.tool.name)
          .toSet();
      final names = {
        for (final name in await store!.read())
          if (allowed.contains(name)) name,
      };
      final tools = DrawingToolCatalog.presets
          .where((p) => names.contains(p.tool.name))
          .map((p) => p.tool)
          .toSet();
      for (final entry in _changesDuringLoad.entries) {
        entry.value ? tools.add(entry.key) : tools.remove(entry.key);
      }
      _tools = Set.unmodifiable(tools);
    } catch (_) {
      _saveFailed = true;
    } finally {
      _loading = false;
      _publish();
      if (_changesDuringLoad.isNotEmpty) _queueSave();
      _changesDuringLoad.clear();
    }
  }

  void _queueSave() {
    if (store == null) return;
    _pendingSave = _tools;
    if (!_saving) {
      _saving = true;
      _saveTask = _drain();
    }
  }

  Future<void> _drain() async {
    try {
      while (_pendingSave != null) {
        final tools = _pendingSave!;
        _pendingSave = null;
        try {
          await store!.write([
            for (final preset in DrawingToolCatalog.presets)
              if (tools.contains(preset.tool)) preset.tool.name,
          ]);
          _saveFailed = false;
        } catch (_) {
          _saveFailed = true;
        }
        _publish();
      }
    } finally {
      _saving = false;
    }
  }

  @override
  Future<void> close() async {
    _closing = true;
    await ready;
    await _saveTask;
    await super.close();
  }
}
