/// Minimum successful-path requests, excluding retries and optional repairs.
/// Unknown/native boards require classification/composition plus content review;
/// an illustration additionally needs region, separation and relationship turns.
enum DirectorEstimatedBoardKind { unknown, native, illustration }

enum DirectorEstimatedStep {
  classified,
  regions,
  separation,
  relationships,
  content,
}

class DirectorEstimatedBoard {
  DirectorEstimatedBoard({
    this.kind = DirectorEstimatedBoardKind.unknown,
    this.hasImage = false,
    Set<DirectorEstimatedStep> completed = const {},
  }) : completed = Set.unmodifiable(completed);
  final DirectorEstimatedBoardKind kind;
  final bool hasImage;
  final Set<DirectorEstimatedStep> completed;
  int get textRemaining =>
      (completed.contains(DirectorEstimatedStep.classified) ? 0 : 1) +
      (completed.contains(DirectorEstimatedStep.content) ? 0 : 1) +
      (kind == DirectorEstimatedBoardKind.illustration
          ? [
              DirectorEstimatedStep.regions,
              DirectorEstimatedStep.separation,
              DirectorEstimatedStep.relationships,
            ].where((s) => !completed.contains(s)).length
          : 0);
  int get imagesRemaining =>
      kind == DirectorEstimatedBoardKind.illustration && !hasImage ? 1 : 0;
  DirectorEstimatedBoard classified(bool native) => DirectorEstimatedBoard(
    kind: native
        ? DirectorEstimatedBoardKind.native
        : DirectorEstimatedBoardKind.illustration,
    hasImage: hasImage,
    completed: {...completed, DirectorEstimatedStep.classified},
  );
  DirectorEstimatedBoard withImage() =>
      DirectorEstimatedBoard(kind: kind, hasImage: true, completed: completed);
  DirectorEstimatedBoard finish(DirectorEstimatedStep step) =>
      DirectorEstimatedBoard(
        kind: kind,
        hasImage: hasImage,
        completed: {...completed, step},
      );
  DirectorEstimatedBoard withoutRegions() => DirectorEstimatedBoard(
    kind: kind,
    hasImage: hasImage,
    completed: completed
        .where((s) => s == DirectorEstimatedStep.classified)
        .toSet(),
  );
}

class DirectorSpendEstimate {
  DirectorSpendEstimate({
    required Map<String, DirectorEstimatedBoard> boards,
    required this.visits,
    this.syncedVisits = 0,
    this.planningPending = false,
    this.finishPending = true,
  }) : boards = Map.unmodifiable(boards) {
    if (boards.isEmpty ||
        visits < 1 ||
        syncedVisits < 0 ||
        syncedVisits > visits) {
      throw const FormatException('Invalid operation estimate');
    }
  }
  final Map<String, DirectorEstimatedBoard> boards;
  final int visits, syncedVisits;
  final bool planningPending, finishPending;
  int get textRemaining =>
      (planningPending ? 1 : 0) +
      (finishPending ? 1 : 0) +
      visits -
      syncedVisits +
      boards.values.fold<int>(0, (n, b) => n + b.textRemaining);
  int get imagesRemaining =>
      boards.values.fold<int>(0, (n, b) => n + b.imagesRemaining);

  /// All still-unknown boards may need the illustration path. This is a
  /// successful-path range, not an upper bound including retries or repairs.
  int get illustrationTextRemaining =>
      textRemaining +
      boards.values
              .where((b) => b.kind == DirectorEstimatedBoardKind.unknown)
              .length *
          3;
  DirectorSpendEstimate board(String id, DirectorEstimatedBoard value) {
    if (!boards.containsKey(id)) {
      throw const FormatException('Invalid operation estimate');
    }
    return DirectorSpendEstimate(
      boards: {...boards, id: value},
      visits: visits,
      syncedVisits: syncedVisits,
      planningPending: planningPending,
      finishPending: finishPending,
    );
  }

  DirectorSpendEstimate synchronizedVisit() => DirectorSpendEstimate(
    boards: boards,
    visits: visits,
    syncedVisits: syncedVisits + 1,
    planningPending: planningPending,
    finishPending: finishPending,
  );
}
