part of 'sync_scheduler.dart';

extension _RevealOrder on _SyncPlan {
  bool _orderReveals() {
    var originalCursor = 0.0;
    for (final g in scene.graphics.where((g) => g.visible)) {
      originalStarts[g.id] = originalCursor + g.delay;
      originalCursor += g.delay + math.max(minEntranceSeconds, g.duration);
    }
    if (resyncIds != null && previous.isNotEmpty) {
      final ranks = {
        for (var i = 0; i < previous.length; i++)
          if (!previous[i].isEmphasis) previous[i].graphicId: i,
      };
      order.sort((a, b) => (ranks[a.id] ?? 0).compareTo(ranks[b.id] ?? 0));
    } else if (semanticOrder) {
      // Groups remain consecutive and keep their internal source order.
      final units = <List<Graphic>>[];
      final groups = <String, List<Graphic>>{};
      for (final g in order) {
        if (g.groupId == null) {
          units.add([g]);
        } else if (!groups.containsKey(g.groupId)) {
          groups[g.groupId!] = [g];
          units.add(groups[g.groupId]!);
        } else {
          groups[g.groupId!]!.add(g);
        }
      }
      int first(List<Graphic> unit) =>
          unit.map((g) => linked[g.id]!.firstWord).reduce(math.min);
      int rank(List<Graphic> unit) =>
          unit.every((g) => g.duration == 0 && originalStarts[g.id] == 0)
          ? -1
          : first(unit);
      units.sort((a, b) {
        final byStart = rank(a).compareTo(rank(b));
        if (byStart != 0) return byStart;
        // An earlier phrase deadline takes priority within the same mention.
        // Dependencies still determine the final stable topological order.
        int last(List<Graphic> unit) =>
            unit.map((g) => linked[g.id]!.lastWord).reduce(math.max);
        return last(a).compareTo(last(b));
      });
      // Stable topological order, including explicit and inferred connectors.
      final pending = [...units], arranged = <Graphic>[], done = <String>{};
      while (pending.isNotEmpty) {
        final index = pending.indexWhere((unit) {
          final own = unit.map((g) => g.id).toSet();
          return unit.every(
            (g) => syncRevealDependencies(
              g,
              linked[g.id]!,
            ).every((id) => done.contains(id) || own.contains(id)),
          );
        });
        if (index < 0) {
          return false;
        }
        final unit = pending.removeAt(index);
        arranged.addAll(unit);
        done.addAll(unit.map((g) => g.id));
      }
      order
        ..clear()
        ..addAll(arranged);
    }
    return true;
  }
}
