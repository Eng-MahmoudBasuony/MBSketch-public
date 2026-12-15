import '../../../../core/document/domain/graphic.dart';

/// A bounded, derived index for one immutable scene and one active query.
/// It owns no document state, artwork, subscription or history. Preparing it is
/// an input-change operation; consumers reuse its immutable view while painting.
class LayerCatalog {
  List<Graphic>? _graphics;
  String? _query;
  Map<String, Graphic> _byId = const {};
  Map<String, int> _positions = const {};
  Map<String, String> _searchNames = const {};
  List<String> _ids = const [];
  Set<String>? _filteredSelection;
  List<String>? _filteredSource;
  List<String> _filteredIds = const [];

  Map<String, Graphic> get byId => _byId;
  Map<String, int> get positions => _positions;
  List<String> get ids => _ids;

  void prepare(List<Graphic> graphics, String query) {
    final normalized = query.toLowerCase();
    if (!identical(_graphics, graphics)) {
      _graphics = graphics;
      _query = null;
      _byId = Map.unmodifiable({for (final g in graphics) g.id: g});
      _positions = Map.unmodifiable({
        for (var i = 0; i < graphics.length; i++) graphics[i].id: i + 1,
      });
      _searchNames = {for (final g in graphics) g.id: g.name.toLowerCase()};
    }
    if (_query == normalized) return;
    _query = normalized;
    _ids = List.unmodifiable(
      graphics.reversed
          .where((g) => _searchNames[g.id]!.contains(normalized))
          .map((g) => g.id),
    );
  }

  List<String> visibleIds({
    required bool selectionOnly,
    required Set<String> selection,
  }) {
    if (!selectionOnly) return _ids;
    if (!identical(selection, _filteredSelection) ||
        !identical(_ids, _filteredSource)) {
      _filteredSelection = selection;
      _filteredSource = _ids;
      _filteredIds = List.unmodifiable(_ids.where(selection.contains));
    }
    return _filteredIds;
  }
}
