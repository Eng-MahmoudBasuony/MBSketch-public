part of '../director_automatic_production.dart';

extension _ReviewBoards on _ProductionAttempt {
  Future<({Map<String, Scene> boardScenes, Set<String> reusedIds})>
  _reviewBoards(
    DirectorStoryPlan story,
    ReferenceProductionResult prepared,
    List<Map<String, Object?>> notes,
  ) async {
    final preparations = this.preparations;
    final boardScenes = <String, Scene>{};
    final workingBoards = [...prepared.document.boards];
    final reusedIds = {...prepared.reusedBoardIds};
    final correctionAttempts = <String, int>{};
    var qualificationAttempts = 0;
    Future<({ReferenceBoard board, Scene scene})> correctBoard(
      ReferenceBoard board,
      List<String> issues,
    ) async {
      final attempts = correctionAttempts[board.id] ?? 0;
      if (attempts >= directorMaxAutomaticBoardCorrections) {
        throw const FormatException(directorSeparationRejected);
      }
      correctionAttempts[board.id] = attempts + 1;
      await spending?.replacingBoard(board.id);
      return DirectorBoardCorrection(production).revise(
        board: board,
        issues: issues,
        reference: reference.png,
        canvas: source.settings.size,
        model: model,
        direction: '$direction\n$directorIndependentArtworkDirection',
        providedSourceMaterial: providedSourceMaterial,
        active: active,
        progress: progress,
        onClassified: spending?.classified,
        onGenerated: (candidate) async {
          await spending?.imageReady(candidate.id);
        },
        onPrepared: (candidate) async {
          if (candidate.parts.isNotEmpty) {
            await spending?.completed(
              candidate.id,
              DirectorEstimatedStep.regions,
            );
          }
        },
      );
    }

    progress('Checking generated artwork integrity…');
    for (var i = 0; i < story.boards.length; i++) {
      var board = workingBoards[i];
      var separated = prepared.scenes[i];
      var reused = reusedIds.contains(board.id);
      var corrected = false;
      while (true) {
        if (!reused) {
          try {
            await DirectorSeparationReview(planner.ai)
                .verify(board: board, model: model, active: active);
          } on DirectorSeparationRejected catch (failure) {
            if (failure.requiresSourceCorrection &&
                !corrected &&
                (correctionAttempts[board.id] ?? 0) <
                    directorMaxAutomaticBoardCorrections) {
              final replacement = await correctBoard(board, failure.issues);
              check();
              board = replacement.board;
              separated = replacement.scene;
              workingBoards[i] = board;
              reused = false;
              corrected = true;
              reusedIds.remove(board.id);
              continue;
            }
            // Preserve an older reviewed corrective source; this region-only
            // path owns fresh pending boards, not replacement approval history.
            if (corrected ||
                !production.supportsRegionRevision ||
                (checkpoint.separationRepairs[board.id] ?? 0) >=
                    directorMaxSeparationRepairs) {
              rethrow;
            }
            await spending?.replacingRegions(board.id);
            checkpoint = checkpoint.separationRepairStarted(board.id);
            // Persist the bounded attempt before dispatch, including cancellation
            // or an unknown outcome. Reopening cannot restart an automatic loop.
            await _savePending();
            progress('Refining complete scene elements without redrawing…');
            final revision = await production.reviseRegions(
              board: board,
              issues: failure.issues,
              model: model,
              reference: reference.png,
              canvas: source.settings.size,
              active: active,
              onPrepared: (candidate) async {
                checkpoint = checkpoint.pending(candidate);
                await _savePending();
                await spending?.completed(
                  candidate.id,
                  DirectorEstimatedStep.regions,
                );
              },
            );
            check();
            board = revision.board;
            separated = revision.scene;
            workingBoards[i] = board;
            continue;
          }
          await spending?.completed(board.id, DirectorEstimatedStep.separation);
        }
        check();
        final checked = await integrity.prepare(
          project: source,
          board: board,
          separated: separated,
          active: active,
        );
        check();
        if (checked.intactFallback) {
          // Automatic independent animation cannot silently become a single
          // flattened board. The shared manual studio's fallback stays available.
          throw const FormatException(directorSeparationRejected);
        }
        // Save only reviewed complete source/regions. New native routes and final
        // composed pixels are still reviewed below, and speech is always rerun.
        if (!reused && !corrected) {
          checkpoint = checkpoint.reviewed(board);
        }
        // Matching source/regions already exist in this checkpoint. Rewriting an
        // unchanged reused board would reorder it even if content review rejects.
        if (preparations != null && !reused && !corrected) {
          progress('Saving reviewed scene preparation…');
          try {
            await preparations.write(source.id, checkpoint, active: active);
          } catch (_) {
            notes.add({'reviewedPreparationSaved': false});
          }
          check();
        }
        progress('Connecting the illustrated teaching units…');
        try {
          boardScenes[story.boards[i].key] =
              await DirectorIllustratedConnections(planner.ai).compose(
                board: board,
                scene: checked.scene,
                canvas: source.settings.size,
                model: model,
                active: active,
              );
        } on DirectorIllustratedLayoutRejected catch (failure) {
          if ((correctionAttempts[board.id] ?? 0) >=
              directorMaxAutomaticBoardCorrections) {
            rethrow;
          }
          // Only this generated candidate is retried. Existing source, saved
          // project and manual-studio assets remain protected until all gates
          // approve a distinct replacement; ordinary router callers still fail.
          final replacement = await correctBoard(board, failure.issues);
          check();
          board = replacement.board;
          separated = replacement.scene;
          workingBoards[i] = board;
          reused = false;
          corrected = true;
          reusedIds.remove(board.id);
          continue;
        }
        check();
        await spending?.completed(
          board.id,
          DirectorEstimatedStep.relationships,
        );
        // Current visual/content review is never waived by saved source/regions.
        // Native examples also need conditional and factual accuracy checks.
        progress('Reviewing the connected illustration…');
        try {
          while (true) {
            try {
              await DirectorIllustrationReview(
                planner.ai,
                integrity.art,
              ).verify(
                source: source,
                scene: boardScenes[story.boards[i].key]!,
                narration: board.narration!,
                sourceNarration: track.text,
                providedSourceMaterial: providedSourceMaterial,
                lessonBoards: [
                  for (final companion in workingBoards)
                    {
                      'key': companion.id,
                      'title': companion.title,
                      'narration': companion.narration,
                      'nativeContent': companion
                          .editableScene
                          ?.sourceJson[technicalBoardKey],
                      'nativeText': [
                        for (final g
                            in companion.editableScene?.graphics ?? <Graphic>[])
                          if (g.text != null) g.text,
                      ],
                    },
                ],
                visits: [
                  for (final visit in story.scenes)
                    {
                      'board': visit.board,
                      'focus': visit.focus,
                      'narration': story.correctedWords
                          .sublist(visit.first, visit.last + 1)
                          .map((w) => w.text)
                          .join(' '),
                    },
                ],
                model: model,
                active: active,
                reference: reference.png,
                profile: board.profile,
              );
              await spending?.completed(
                board.id,
                DirectorEstimatedStep.content,
              );
              break;
            } on DirectorIllustrationRejected catch (failure) {
              if (failure.structureTargets.isEmpty ||
                  qualificationAttempts >=
                      directorMaxAutomaticExampleQualifications) {
                rethrow;
              }
              qualificationAttempts++;
              // Re-review is another transport turn even though qualification
              // itself is local. Stop before it when the remainder cannot fit.
              await spending?.verifyRemaining();
              boardScenes[story.boards[i].key] =
                  await DirectorExampleQualification(integrity.art).compose(
                    scene: boardScenes[story.boards[i].key]!,
                    settings: source.settings,
                    targets: failure.structureTargets,
                    narration: board.narration!,
                    active: active,
                  );
              check();
            }
          }
        } on DirectorIllustrationRejected catch (failure) {
          final attempts = correctionAttempts[board.id] ?? 0;
          if (attempts >= directorMaxAutomaticBoardCorrections) {
            rethrow;
          }
          final replacement = await correctBoard(board, failure.issues);
          check();
          board = replacement.board;
          separated = replacement.scene;
          workingBoards[i] = board;
          reused = false;
          corrected = true;
          reusedIds.remove(board.id);
          continue;
        }
        check();
        if (corrected && preparations != null) {
          // A rejected replacement must not overwrite the previous preparation.
          // Only the newly verified board changes; all other source/regions stay.
          checkpoint = checkpoint.reviewed(board);
          try {
            await preparations.write(source.id, checkpoint, active: active);
          } catch (_) {
            notes.add({'reviewedPreparationSaved': false});
          }
          check();
        }
        break;
      }
    }
    return (boardScenes: boardScenes, reusedIds: reusedIds);
  }
}
