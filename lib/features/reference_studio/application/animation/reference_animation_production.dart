import 'dart:math' as math;

import '../../../design_profiles/domain/design_profile.dart'
    show designReferenceEdge;
import '../../../design_profiles/domain/profile_generation_snapshot.dart';
import '../reviews/illustration_review.dart';
import '../ports/reference_animation_preparer.dart';

import 'dart:convert';
import 'dart:ui';

import 'package:crypto/crypto.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../reviews/illustration_integrity.dart';
import '../reference_cubit.dart';
import '../../domain/reference_document.dart';
import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../ports/reference_vectorizer.dart';
import 'illustrated_connections.dart';
import '../reviews/illustration_separation_review.dart';
import '../../domain/animation/reference_animation_checkpoint.dart';

/// Borrows providers and the shared renderer. All changes belong to a separate
/// persisted preparation draft; approved boards and editor history are untouched.
class ReferenceAnimationProduction implements ReferenceAnimationPreparer {
  const ReferenceAnimationProduction({
    required this.repository,
    required this.images,
    required this.planner,
    required this.vectorizer,
    required this.artworks,
  });
  final ReferenceRepository repository;
  final ReferenceImageAi images;
  final StudioAi planner;
  final ReferenceVectorizer vectorizer;
  final ArtworkStore artworks;

  @override
  Future<Scene> prepare({
    required String projectId,
    required ReferenceBoard board,
    required String reference,
    required Size canvas,
    required String model,
    required bool Function() active,
    void Function(ReferenceAnimationStep)? progress,
  }) async {
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    check();
    if (board.editableScene != null) return board.toScene(canvas, reference);
    // Preparation consumes approved pixels only. A pending user revision is
    // neither converted nor discarded, and cannot invalidate ready source work.
    final approved = board.copyWith(
      clearCandidate: true,
      clearEditableCandidate: true,
      independentCandidate: false,
    );
    // Include the complete immutable input, policy and destination geometry.
    // A changed manual crop, profile, SVG, source or canvas cannot reuse approval.
    final key = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              'policy': 7,
              'model': model,
              'board': approved.toJson(),
              'reference': reference,
              'canvas': [canvas.width, canvas.height],
            }),
          ),
        )
        .toString();
    final scope = 'animation:$projectId:${board.id}:$key';
    final store = repository;
    final lease = store is ProfileGenerationSessionRepository
        ? await (store as ProfileGenerationSessionRepository).open(
            'prepare:$scope',
          )
        : null;
    try {
      return await _prepare(
        scope: scope,
        board: approved,
        reference: reference,
        canvas: canvas,
        model: model,
        active: active,
        progress: progress,
      );
    } finally {
      await lease?.close();
    }
  }

  Future<Scene> _prepare({
    required String scope,
    required ReferenceBoard board,
    required String reference,
    required Size canvas,
    required String model,
    required bool Function() active,
    void Function(ReferenceAnimationStep)? progress,
  }) async {
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    void completed(ReferenceCubit draft) {
      check();
      final failure = draft.state.generationFailure;
      if (failure != null) throw failure;
      if (draft.state.message.isNotEmpty) {
        throw const FormatException(referenceAnimationPreparationFailed);
      }
    }

    var doc = await repository.read(scope);
    check();
    if (doc == null) {
      doc = ReferenceDocument(
        reference: reference,
        script: board.sourceScript ?? board.prompt,
        boards: [board],
        animationPreparation: const ReferenceAnimationCheckpoint(),
      );
      await repository.write(scope, doc);
      check();
    }
    final draft = ReferenceCubit(
      projectId: scope,
      repository: repository,
      images: images,
      planner: planner,
      model: model,
      vectorizer: vectorizer,
      ownsImages: false,
      isOperationCurrent: active,
    );
    try {
      await draft.load();
      completed(draft);
      Future<void> save(
        ReferenceAnimationCheckpoint checkpoint, {
        ReferenceBoard? replacement,
      }) async {
        check();
        await repository.write(
          scope,
          draft.state.document.copyWith(
            animationPreparation: checkpoint,
            boards: replacement == null ? null : [replacement],
          ),
        );
        check();
        await draft.load();
        completed(draft);
      }

      while (true) {
        check();
        var checkpoint = draft.state.document.animationPreparation!;
        if (checkpoint.scene != null) return checkpoint.scene!;
        var source = draft.state.document.boards.single;
        if (checkpoint.pendingSourceRepair.isNotEmpty) {
          progress?.call(ReferenceAnimationStep.correcting);
          // A delivered candidate survives a stop between generation/approval.
          if (source.candidate == null) {
            await draft.generate(
              source.id,
              '$directorIndependentArtworkDirection\nSource correction ${checkpoint.sourceRepairs} of $referenceAnimationRepairLimit.\n${checkpoint.pendingSourceRepair}',
              recompose: true,
            );
            completed(draft);
          }
          await draft.approve(source.id);
          completed(draft);
          await save(
            checkpoint.copyWith(pendingSourceRepair: '', reviewed: false),
          );
          continue;
        }
        Future<void> correctSource(List<String> issues) async {
          checkpoint = draft.state.document.animationPreparation!;
          if (board.parts.isNotEmpty) {
            throw const FormatException(
              referenceManualAnimationPreparationFailed,
            );
          }
          if (checkpoint.sourceRepairs >= referenceAnimationRepairLimit) {
            throw const FormatException(referenceAnimationPreparationFailed);
          }
          source = draft.state.document.boards.single;
          // Preserve the successful original regions/traces before attempting
          // a different source layout. Failure must not discard completed work.
          await repository.write(
            '$scope:source:${checkpoint.sourceRepairs}',
            draft.state.document,
          );
          check();
          await save(
            checkpoint.copyWith(
              sourceRepairs: checkpoint.sourceRepairs + 1,
              reviewed: false,
              clearPendingScene: true,
              pendingSourceRepair: issues.join('\n'),
            ),
            replacement: source.copyWith(
              parts: const [],
              clearWholeSvg: true,
              clearCandidate: true,
            ),
          );
        }

        if (source.parts.isEmpty) {
          progress?.call(ReferenceAnimationStep.separating);
          await draft.suggestRegions(source.id);
          completed(draft);
          source = draft.state.document.boards.single;
        }
        if (!checkpoint.reviewed) {
          progress?.call(ReferenceAnimationStep.reviewing);
          try {
            await IllustrationSeparationReview(planner)
                .verify(board: source, model: model, active: active);
            await save(checkpoint.copyWith(reviewed: true));
          } on DirectorSeparationRejected catch (error) {
            if (board.parts.isEmpty &&
                !error.requiresSourceCorrection &&
                checkpoint.regionRepairs < referenceAnimationRepairLimit &&
                images is ReferenceRegionRevisionAi) {
              await save(
                checkpoint.copyWith(
                  regionRepairs: checkpoint.regionRepairs + 1,
                ),
              );
              await draft.reviseRegions(source.id, error.issues);
              completed(draft);
            } else {
              await correctSource(error.issues);
            }
            continue;
          }
        }
        progress?.call(ReferenceAnimationStep.converting);
        final scenes = await draft.prepareScenes(
          canvas,
          separateElements: true,
        );
        completed(draft);
        if (scenes == null || scenes.length != 1) {
          throw const FormatException(referenceAnimationPreparationFailed);
        }
        source = draft.state.document.boards.single;
        final project = DoodleProject(
          settings: ProjectSettings(
            videoWidth: canvas.width.round(),
            videoHeight: canvas.height.round(),
          ),
        );
        final intact = await IllustrationIntegrity(artworks, vectorizer)
            .prepare(
              project: project,
              board: source,
              separated: scenes.single,
              active: active,
            );
        check();
        if (intact.intactFallback) {
          await correctSource(const [
            'Separate complete teaching units without losing any source ink. '
                'Do not hide missing details in one flattened whole-board element.',
          ]);
          continue;
        }
        try {
          progress?.call(ReferenceAnimationStep.connecting);
          final scene =
              draft.state.document.animationPreparation!.pendingScene ??
              await IllustratedConnections(planner).compose(
                board: source,
                scene: intact.scene,
                canvas: canvas,
                model: model,
                active: active,
                preserveUnitLayout: board.parts.isNotEmpty,
                allowDensePreparation: true,
                revisionIssues: draft
                    .state
                    .document
                    .animationPreparation!
                    .relationshipIssues,
              );
          check();
          await save(
            draft.state.document.animationPreparation!.copyWith(
              pendingScene: scene,
            ),
          );
          progress?.call(ReferenceAnimationStep.finalReview);
          await DirectorIllustrationReview(planner, artworks).verify(
            source: project,
            scene: scene,
            narration: source.narration ?? source.sourceScript ?? source.prompt,
            sourceNarration: source.sourceScript ?? source.prompt,
            model: model,
            active: active,
            distinguishRelationshipRepair: true,
            profile: source.profile,
            // Whole manual boards are reviewed at their actual destination
            // width, bounded by the reference image budget. A mobile thumbnail
            // is not the requested output and must not force source redraws.
            reviewWidth: referenceAnimationReviewWidth(canvas),
          );
          await save(
            draft.state.document.animationPreparation!.copyWith(
              scene: scene,
              clearPendingScene: true,
            ),
          );
          return scene;
        } on DirectorIllustratedLayoutRejected catch (error) {
          await correctSource(error.issues);
        } on DirectorIllustrationRejected catch (error) {
          final checkpoint = draft.state.document.animationPreparation!;
          if (error.repairRelationshipsOnly) {
            if (checkpoint.relationshipRepairs >=
                referenceAnimationRepairLimit) {
              throw const FormatException(referenceAnimationPreparationFailed);
            }
            await save(
              checkpoint.copyWith(
                relationshipRepairs: checkpoint.relationshipRepairs + 1,
                relationshipIssues: List.unmodifiable(error.issues),
                clearPendingScene: true,
              ),
            );
          } else {
            await correctSource(error.issues);
          }
        }
      }
    } finally {
      // The temporary controller does not own inference, tracing or rendering.
      await draft.close();
    }
  }
}

/// Preserve requested readability scale while bounding visual inference pixels.
double referenceAnimationReviewWidth(Size canvas) =>
    math.min(canvas.width, designReferenceEdge.toDouble());
