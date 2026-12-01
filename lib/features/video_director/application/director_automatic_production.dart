import 'use_cases/director_spend_operation.dart';
import '../domain/director_spend_estimate.dart';
import '../../../core/document/domain/project.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;

import '../domain/director_preparation.dart';
import '../../../core/document/domain/graphic_connections.dart';
import '../../../core/document/domain/scene_audio_rules.dart';
import '../../reference_studio/domain/reference_document.dart';
import '../../design_profiles/domain/design_profile.dart';
import '../../reference_studio/application/reference_production.dart';
import '../../reference_studio/domain/reference_region_policy.dart';
import '../../scene_sync/domain/sync_scheduler.dart';
import '../domain/director_protocol.dart';
import '../domain/director_recording.dart';
import '../domain/director_reference.dart';
import '../domain/director_storyboard.dart';
import 'director_story_planner.dart';
import 'director_board_integrity.dart';
import 'director_attention_review.dart';
import 'director_separation_review.dart';
import 'director_illustrated_connections.dart';
import '../../reference_studio/application/reviews/illustration_review.dart';
import 'director_board_correction.dart';
import 'director_example_qualification.dart';
import '../domain/director_example_qualification.dart';
import '../../technical_studio/domain/technical_board.dart';
import '../../../core/generation/contracts/studio_generation_stopped.dart';

// Bound correction per board in this attempt; the durable transport ledger
// bounds total spending across attempts. Never retry an entire video.
const directorMaxAutomaticBoardCorrections = 1;
const directorMaxAutomaticExampleQualifications = 1;

typedef DirectorStorySynchronize =
    Future<({Scene scene, List<Map<String, Object?>> notes})> Function(
      Scene scene,
      DirectorStoryAudio audio,
    );

class DirectorAutomaticResult {
  const DirectorAutomaticResult(
    this.scenes,
    this.notes, {
    this.reusedStoryboard = false,
    this.reusedBoardIds = const {},
    this.reusedPendingBoardIds = const {},
  });
  final List<Scene> scenes;
  final List<Map<String, Object?>> notes;
  final bool reusedStoryboard;
  final Set<String> reusedBoardIds, reusedPendingBoardIds;
}

/// Owns an uncommitted production attempt. Shared studio preparation and scene
/// synchronization own artwork/timing; the document host owns the single commit.
class DirectorAutomaticProduction {
  const DirectorAutomaticProduction(
    this.planner,
    this.production,
    this.integrity,
    this.attention,
  );
  final DirectorStoryPlanner planner;
  final ReferenceProduction production;
  final DirectorBoardIntegrity integrity;
  final DirectorAttentionReview attention;

  Future<DirectorAutomaticResult> run({
    required DoodleProject source,
    required DirectorNarrationTrack track,
    required DirectorReference reference,
    required String direction,
    required String model,
    required String effort,
    required String backup,
    required String identity,
    required bool Function() active,
    required void Function(String) progress,
    required DirectorStorySynchronize synchronize,
    String providedSourceMaterial = '',
    DesignProfile? profile,
    DirectorPreparationRepository? preparations,
    DirectorSpendOperation? spending,
  }) async {
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    check();
    final fingerprints = preparations == null
        ? <String, String>{'bound': '', 'legacyReviewed': ''}
        : await compute(directorPreparationFingerprints, {
            'identity': identity,
            if (spending != null)
              'operation': {
                'id': spending.snapshot.record!.operationId,
                'account': spending.snapshot.record!.account,
                'input': spending.snapshot.record!.inputFingerprint,
              },
            'model': model,
            'effort': effort,
            'direction': direction,
            'sourceMaterial': providedSourceMaterial,
            'settings': source.settings.toJson(),
            'sources': track.sources,
            // Prepared artwork/story ownership follows exact recorded content. All
            // spoken times/confidence are recomputed, never restored from this cache.
            'words': track.words.map((w) => w.text).toList(),
            'audio': track.encodedAudioSources,
            'reference': reference.png,
            if (profile != null) 'designProfile': profile.toJson(),
            'unitReviewPolicy': completeTeachingUnitContract,
            'artworkDirection': directorIndependentArtworkDirection,
            'nativeCapabilities':
                production.technical == null || profile != null
                ? null
                : technicalTeachingCapabilities,
          });
    final fingerprint = fingerprints['bound']!;
    check();
    final referenceDigest = directorReferenceDigest(reference.png);
    final stored = await preparations?.read(source.id);
    check();
    final legacy =
        spending != null &&
        stored != null &&
        stored.operationBinding == null &&
        stored.input == fingerprints['legacyReviewed'] &&
        stored.reference == referenceDigest;
    final legacyPending =
        stored != null &&
        stored.input != fingerprint &&
        canRetainBoundLegacyPending(
          stored: stored,
          source: source,
          track: track,
          operationBinding: spending?.preparationBinding,
          referenceDigest: referenceDigest,
        );
    if (stored != null &&
        spending != null &&
        stored.operationBinding == spending.preparationBinding &&
        stored.input != fingerprint &&
        !legacyPending) {
      // Never spend on fresh planning or overwrite paid pending source when a
      // same-operation context cannot be matched or safely migrated.
      throw const StudioGenerationStopped(directorPreparationChanged);
    }
    // A v1 reviewed asset may be retained as SOURCE under an exact legacy
    // input match, but its account-less approval cannot cross the new binding.
    // It enters pending and repeats current separation/content/integrity review.
    final cached = legacy || legacyPending
        ? DirectorPreparation(
            projectId: source.id,
            input: fingerprint,
            reference: referenceDigest,
            operationBinding: spending?.preparationBinding,
            story: stored.story,
            pendingBoards: legacyPending ? stored.pendingBoards : stored.boards,
            classifiedKinds: legacyPending ? stored.classifiedKinds : const {},
            separationRepairs: legacyPending
                ? stored.separationRepairs
                : const {},
          )
        : stored != null &&
              stored.input == fingerprint &&
              stored.reference == referenceDigest &&
              (spending == null ||
                  stored.operationBinding == spending.preparationBinding)
        ? stored
        : null;
    if (cached != null) {
      progress(
        cached.pendingBoards.isEmpty
            ? 'Reusing reviewed scene preparation…'
            : 'Restoring pending preparation for review…',
      );
    }
    progress('Planning connected scenes from the recording…');
    final story = await planner.plan(
      track,
      model: model,
      effort: effort,
      direction: '$direction\n$directorIndependentArtworkDirection',
      active: active,
      nativeCapabilities: production.technical == null || profile != null
          ? null
          : technicalTeachingCapabilities,
      preparedPlan: cached?.story,
      profile: profile,
    );
    check();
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
    var checkpoint = DirectorPreparation(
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
    Future<void> savePending() async {
      if (preparations != null) {
        try {
          await preparations.write(source.id, checkpoint, active: active);
        } catch (_) {
          // Legacy hosts treated optional checkpoints as best effort. A guarded
          // resumable operation instead fails closed before further spending.
          if (spending != null) rethrow;
        }
      }
      check();
    }

    // Persist validated coverage before any classification/image. Pending
    // artifacts are never inserted into the reviewed collection.
    await savePending();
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
        await savePending();
        await spending?.classified(id, native);
      },
      onGenerated: (board) async {
        checkpoint = checkpoint.pending(board);
        await savePending();
        await spending?.imageReady(board.id);
      },
      onPrepared: (board) async {
        if (!checkpoint.boards.any((b) => b.id == board.id)) {
          checkpoint = checkpoint.pending(board);
          await savePending();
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
    check();
    final visited = <String>{};
    final narrationGroup = newId();
    final scenes = <Scene>[];
    final notes = <Map<String, Object?>>[];
    if (legacyPending) {
      notes.add({
        'pendingLegacyVoiceoverMigration': true,
        'transferredApprovals': false,
      });
    }
    final boardScenes = <String, Scene>{};
    final boardTopics = {for (final b in story.boards) b.key: b.topic};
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
            await savePending();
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
                await savePending();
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
    for (var i = 0; i < story.scenes.length; i++) {
      check();
      final visit = story.scenes[i], audio = story.audio[i];
      final board = boardScenes[visit.board]!;
      final returning = !visited.add(visit.board);
      final nativeBoard = board.sourceJson[technicalBoardKey] is Map;
      final groups = <String, String>{};
      final graphicIds = {for (final g in board.graphics) g.id: newId()};
      var scene = Scene(
        name: board.name,
        audioClips: audio.clips,
        transitionOverride: 1,
        holdDuration: 0,
        graphics: [
          for (final g in board.graphics)
            g.copyWith(
              id: graphicIds[g.id],
              sourceJson: remapDirectorExampleQualification(
                g,
                graphicIds,
                remapGraphicConnections(g, graphicIds),
              ),
              groupId: g.groupId == null
                  ? null
                  : groups.putIfAbsent(g.groupId!, newId),
              duration:
                  returning ||
                      isDirectorExampleQualification(g) ||
                      (nativeBoard && g.duration == 0)
                  ? 0
                  : WhiteboardSyncPolicy.minDrawingSeconds,
              delay: 0,
            ),
        ],
        sourceJson: {
          ...board.sourceJson,
          sceneNarrationGroupKey: narrationGroup,
          directorStoryKey: {
            'identity': identity,
            'backup': backup,
            'board': visit.board,
            'topic': boardTopics[visit.board],
            'returning': returning,
            'focus': visit.focus,
            'firstWord': visit.first,
            'lastWord': visit.last,
            'duration': audio.duration,
            'sources': track.sources,
            'corrections': story.corrections,
            'originalWords': track.words
                .sublist(visit.first, visit.last + 1)
                .map((w) => w.text)
                .toList(),
          },
        },
      );
      progress('Synchronizing drawings with the recording…');
      final synced = await synchronize(scene, audio);
      check();
      await spending?.synchronizedVisit();
      final fitted = fitDirectorRecordingScene(
        synced.scene,
        audio.duration,
        minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
            ? 0
            : .1,
      );
      scene = fitted.scene;
      validateDirectorExampleQualifications(scene);
      notes.addAll([...synced.notes, ...fitted.notes]);
      progress('Reviewing attention without unnecessary camera movement…');
      final reviewed = await attention.review(
        source: source,
        scene: scene,
        transcript: audio.transcript,
        model: model,
        intact: false,
        returning: returning,
        active: active,
        direction: direction,
      );
      check();
      scene = reviewed.scene;
      validateDirectorExampleQualifications(scene);
      await verifyDirectorExampleQualificationTiming(
        scene: scene,
        settings: source.settings,
        art: integrity.art,
        active: active,
      );
      check();
      notes.add(reviewed.note);
      scenes.add(scene);
      if (scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
          directorMaxElements) {
        throw const FormatException('Too many generated elements.');
      }
    }
    return DirectorAutomaticResult(
      List.unmodifiable(scenes),
      List.unmodifiable(notes),
      reusedStoryboard:
          cached != null &&
          jsonEncode(story.proposal) == jsonEncode(cached.story),
      reusedBoardIds: Set.unmodifiable(reusedIds),
      reusedPendingBoardIds: prepared.reusedPendingBoardIds,
    );
  }
}
