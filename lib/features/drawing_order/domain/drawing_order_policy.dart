import '../../../core/document/domain/project.dart';

enum DrawingOrderScope { scene, selection }

/// Pure sequence rules shared by existing layer moves and canvas drafts.
class DrawingOrderPolicy {
  static bool sameOrder(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool validatePermutation(List<String> source, List<String> result) {
    final ids = source.toSet();
    return ids.length == source.length &&
        result.length == source.length &&
        result.toSet().length == result.length &&
        result.every(ids.contains);
  }

  /// Existing single-row movement, including hidden and locked rows.
  static List<String>? move(List<String> source, int oldIndex, int newIndex) {
    if (!validatePermutation(source, source) ||
        oldIndex < 0 ||
        oldIndex >= source.length) {
      return null;
    }
    final result = [...source];
    final id = result.removeAt(oldIndex);
    result.insert(newIndex.clamp(0, result.length), id);
    return List.unmodifiable(result);
  }

  /// Insert selected IDs at a gap in the original drawing sequence. Both the
  /// moved block and the remainder keep their relative order. A gap is before
  /// removal, so noncontiguous selections and destinations inside them are safe.
  static List<String>? moveBlock(
    List<String> source,
    Set<String> selected,
    int gap,
  ) {
    if (!validatePermutation(source, source) ||
        selected.isEmpty ||
        !selected.every(source.contains) ||
        gap < 0 ||
        gap > source.length) {
      return null;
    }
    final block = <String>[], remainder = <String>[];
    var removedBefore = 0;
    for (var i = 0; i < source.length; i++) {
      final id = source[i];
      if (selected.contains(id)) {
        block.add(id);
        if (i < gap) removedBefore++;
      } else {
        remainder.add(id);
      }
    }
    remainder.insertAll(gap - removedBefore, block);
    return List.unmodifiable(remainder);
  }

  /// Input is the final displayed index, after ReorderableList adjustment.
  static int drawingIndexForDisplayedIndex(int index, int length) =>
      length - 1 - index;
}

/// A draft borrows only order/eligibility metadata, never artwork resources.
class DrawingOrderSpec {
  DrawingOrderSpec._(this.scope, this.sourceOrder, this.units, this._metadata);

  factory DrawingOrderSpec.fromGraphics(
    List<Graphic> graphics, {
    required DrawingOrderScope scope,
    Set<String> selection = const {},
  }) {
    final source = graphics.map((g) => g.id).toList();
    if (!DrawingOrderPolicy.validatePermutation(source, source)) {
      throw ArgumentError('Drawing order requires unique graphic IDs');
    }
    final selectedGroups = graphics
        .where((g) => selection.contains(g.id) && g.groupId != null)
        .map((g) => g.groupId)
        .toSet();
    final eligible = graphics.where(
      (g) =>
          g.visible &&
          (scope == DrawingOrderScope.scene ||
              selection.contains(g.id) ||
              (g.groupId != null && selectedGroups.contains(g.groupId))),
    );
    final units = <List<String>>[];
    final groups = <String, List<String>>{};
    for (final g in eligible) {
      if (g.groupId == null) {
        units.add([g.id]);
      } else {
        final members = groups.putIfAbsent(g.groupId!, () {
          final unit = <String>[];
          units.add(unit);
          return unit;
        });
        members.add(g.id);
      }
    }
    return DrawingOrderSpec._(
      scope,
      List.unmodifiable(source),
      List.unmodifiable(units.map((u) => List<String>.unmodifiable(u))),
      List.unmodifiable(graphics.map((g) => (g.id, g.visible, g.groupId))),
    );
  }

  final DrawingOrderScope scope;
  final List<String> sourceOrder;
  final List<List<String>> units;
  final List<(String, bool, String?)> _metadata;
  late final Map<String, List<String>> _unitById = Map.unmodifiable({
    for (final unit in units)
      for (final id in unit) id: unit,
  });
  late final Set<String> eligibleIds = Set.unmodifiable(_unitById.keys);

  List<String>? unitFor(String graphicId) => _unitById[graphicId];

  /// Already chosen units must not intercept subsequent canvas choices.
  Set<String> remainingIds(List<String> choices) {
    final chosen = {for (final id in choices) ...?unitFor(id)};
    return Set.unmodifiable(eligibleIds.difference(chosen));
  }

  /// Changes to content, geometry, timing or lock status do not stale ordering.
  bool isCompatible(List<Graphic> graphics) {
    if (graphics.length != _metadata.length) return false;
    for (var i = 0; i < graphics.length; i++) {
      final g = graphics[i];
      if (_metadata[i] != (g.id, g.visible, g.groupId)) return false;
    }
    return true;
  }

  /// Each choice is any member of an eligible unit. Repeated units are invalid.
  List<String>? result(List<String> choices) {
    if (choices.isEmpty) return sourceOrder;
    final chosen = <List<String>>[];
    final seen = <String>{};
    for (final id in choices) {
      final unit = unitFor(id);
      if (unit == null || !seen.add(unit.first)) return null;
      chosen.add(unit);
    }
    final chosenIds = {for (final u in chosen) ...u};
    // Unchosen graphics keep their exact relative order, even noncontiguous
    // group members. Only an explicitly chosen group becomes a contiguous unit
    // among eligible slots. Hidden/unselected slots never move.
    final eligible = eligibleIds;
    final permutation = [
      for (final u in chosen) ...u,
      ...sourceOrder.where(
        (id) => eligible.contains(id) && !chosenIds.contains(id),
      ),
    ];
    var next = 0;
    final result = [
      for (final id in sourceOrder)
        eligible.contains(id) ? permutation[next++] : id,
    ];
    return DrawingOrderPolicy.validatePermutation(sourceOrder, result)
        ? List.unmodifiable(result)
        : null;
  }
}
