part of '../director_automatic_production.dart';

extension _PrepareBoards on _ProductionAttempt {
  Future<ReferenceProductionResult> _prepareBoards(
    DirectorStoryPlan story,
    _Resume resume,
  ) async {
    final (:fingerprint, :referenceDigest, :cached, legacyPending: _) = resume;
    final boards = [
      for (final b in story.boards)
        ReferenceBoard(
          id: b.key,
          profile: profile,
          title: b.title,
          prompt: b.prompt,
          sourceScript: track.text,
          narration: [
            for (final s in story.scenes.where((s) => s.board == b.key))
              story.correctedWords
                  .sublist(s.first, s.last + 1)
                  .map((w) => w.text)
                  .join(' '),
          ].join(' '),
        ),
    ];
    bool matching(ReferenceBoard b) => boards.any(
      (target) =>
          target.profile?.artworkKey == b.profile?.artworkKey &&
          target.id == b.id &&
          target.title == b.title &&
          target.prompt == b.prompt &&
          target.sourceScript == b.sourceScript &&
          target.narration == b.narration,
    );
    checkpoint = DirectorPreparation(
      projectId: source.id,
      input: fingerprint,
      reference: referenceDigest,
      operationBinding: spending?.preparationBinding,
      story: story.proposal,
      boards: cached?.boards.where(matching).toList() ?? const [],
      pendingBoards: cached?.pendingBoards.where(matching).toList() ?? const [],
      classifiedKinds: {
        for (final entry
            in cached?.classifiedKinds.entries ?? <MapEntry<String, bool>>[])
          if (boards.any((b) => b.id == entry.key)) entry.key: entry.value,
      },
      separationRepairs: {
        for (final entry
            in cached?.separationRepairs.entries ?? <MapEntry<String, int>>[])
          if (boards.any((b) => b.id == entry.key)) entry.key: entry.value,
      },
    );

    // Persist validated coverage before any classification/image. Pending
    // artifacts are never inserted into the reviewed collection.
    await _savePending();
    final estimates = <String, DirectorEstimatedBoard>{};
    for (final b in boards) {
      final reviewed = checkpoint.boards.where((p) => p.id == b.id).firstOrNull;
      final pending = checkpoint.pendingBoards
          .where((p) => p.id == b.id)
          .firstOrNull;
      final artifact = reviewed ?? pending;
      final native =
          artifact?.editableScene != null ||
          artifact?.editableCandidate != null;
      final hasImage = artifact?.image != null || artifact?.candidate != null;
      final knownIllustration =
          checkpoint.classifiedKinds[b.id] == false ||
          (hasImage && !native) ||
          production.technical == null ||
          profile != null;
      estimates[b.id] = DirectorEstimatedBoard(
        kind: native
            ? DirectorEstimatedBoardKind.native
            : knownIllustration
            ? DirectorEstimatedBoardKind.illustration
            : DirectorEstimatedBoardKind.unknown,
        hasImage: hasImage,
        completed: {
          if (native || knownIllustration) DirectorEstimatedStep.classified,
          if (artifact?.parts.isNotEmpty ?? false)
            DirectorEstimatedStep.regions,
          if (reviewed != null) DirectorEstimatedStep.separation,
        },
      );
    }
    await spending?.plan(
      boards.map((b) => b.id),
      story.scenes.length,
      prepared: estimates,
    );
    final prepared = await production.produce(
      model: model,
      script: track.text,
      direction: '$direction\n$directorIndependentArtworkDirection',
      reference: reference.png,
      canvas: source.settings.size,
      active: active,
      progress: progress,
      plannedBoards: boards,
      profile: profile,
      preparedBoards: checkpoint.boards,
      pendingBoards: checkpoint.pendingBoards,
      knownBoardKinds: checkpoint.classifiedKinds,
      onClassified: (id, native) async {
        checkpoint = checkpoint.classified(id, native);
        await _savePending();
        await spending?.classified(id, native);
      },
      onGenerated: (board) async {
        checkpoint = checkpoint.pending(board);
        await _savePending();
        await spending?.imageReady(board.id);
      },
      onPrepared: (board) async {
        if (!checkpoint.boards.any((b) => b.id == board.id)) {
          checkpoint = checkpoint.pending(board);
          await _savePending();
        }
        if (board.parts.isNotEmpty) {
          await spending?.completed(board.id, DirectorEstimatedStep.regions);
        }
      },
      providedMaterial: providedSourceMaterial,
      validateNarration: (parts) {
        if (parts.length != boards.length ||
            parts.indexed.any((p) => p.$2 != boards[p.$1].narration)) {
          throw const FormatException('Invalid automatic direction plan.');
        }
      },
    );
    return prepared;
  }
}
