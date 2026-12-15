import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/rendering/artwork.dart';
import '../../domain/animation/artwork_separation_policy.dart';
import '../../domain/animation/reference_animation_checkpoint.dart';
import '../../domain/contracts/reference_vectorizer.dart';
import '../../domain/processing/connector_pixel_ownership.dart';
import '../../domain/reference_document.dart';
import '../../domain/reviews/illustration_integrity.dart';
import '../../domain/sessions/reference_cubit.dart';
import '../../domain/reviews/artwork_separation_review.dart';
import '../../domain/use_cases/load_repair_sources.dart';

export '../../domain/reviews/artwork_separation_review.dart'
    show
        artworkSeparationFailed,
        artworkSeparationUnsafe,
        validateArtworkSeparationReview;

class ArtworkSeparationState {
  const ArtworkSeparationState({
    this.busy = false,
    this.parts = const [],
    this.error = '',
    this.details = const [],
  });
  final bool busy;
  final List<ArtworkSeparationPart> parts;
  final String error;
  final List<String> details;
}

/// Owns a structural proposal only. It has no image-generation or document
/// mutation path: ambiguous occlusion fails closed instead of redrawing artwork.
class ArtworkSeparationCubit extends Cubit<ArtworkSeparationState> {
  ArtworkSeparationCubit({
    required this.original,
    required this.images,
    required this.planner,
    required this.model,
    required this.vectorizer,
    required this.artworks,
  }) : super(const ArtworkSeparationState());
  final Graphic original;
  final ReferenceImageAi images;
  final StudioAi planner;
  final String model;
  final ReferenceVectorizer vectorizer;
  final ArtworkStore artworks;
  int _epoch = 0;

  Future<void> prepare() async {
    if (state.busy || isClosed) return;
    final token = ++_epoch;
    bool active() => !isClosed && token == _epoch;
    void check() {
      if (!active()) throw const FormatException('stale_project');
    }

    emit(const ArtworkSeparationState(busy: true));
    ReferenceCubit? draft;
    List<String> reviewIssues = const [];
    try {
      // Reuse the established exact source-crop and supported-trace contract.
      final sources = await loadRepairSources([original], active: active);
      check();
      final pixels = sources.single.original;
      final board = ReferenceBoard(
        title: original.name,
        prompt: original.name,
        image: base64Encode(pixels),
        approved: true,
      );
      final repo = _SeparationDraftRepository(
        ReferenceDocument(reference: base64Encode(pixels), boards: [board]),
      );
      draft = ReferenceCubit(
        projectId: board.id,
        repository: repo,
        images: images,
        planner: planner,
        model: model,
        vectorizer: vectorizer,
        ownsImages: false,
        isOperationCurrent: active,
      );
      await draft.load();
      await draft.suggestRegions(board.id);
      check();
      if (draft.state.message.isNotEmpty) {
        throw const FormatException(artworkSeparationFailed);
      }
      String? primary;
      var refinedOwnership = false;
      for (
        var attempt = 0;
        attempt <= referenceAnimationRepairLimit + 1;
        attempt++
      ) {
        final source = draft.state.document.boards.single;
        final review = await reviewArtworkSeparation(
          planner: planner,
          model: model,
          source: source,
          pixels: pixels,
          cropImage: draft.cropImage,
        );
        check();
        try {
          primary = validateArtworkSeparationReview(
            review,
            source.parts.map((p) => p.id).toSet(),
          );
          break;
        } on FormatException {
          final issues = review['issues'];
          final reviewed = review['reviewedPartIds'];
          final ids = source.parts.map((p) => p.id).toSet();
          if (images is! ReferenceRegionRevisionAi ||
              review['approved'] != false ||
              reviewed is! List ||
              reviewed.length != ids.length ||
              reviewed.toSet().length != ids.length ||
              reviewed.any((id) => !ids.contains(id)) ||
              issues is! List ||
              issues.isEmpty ||
              issues.length > 12 ||
              issues.any((v) => v is! String || v.isEmpty || v.length > 4000)) {
            rethrow;
          }
          reviewIssues = List.unmodifiable(issues.cast<String>());
          final connectorIds = review['connectors'];
          final primaryId = review['primaryPartId'];
          if (!refinedOwnership &&
              connectorIds is List &&
              connectorIds.isNotEmpty &&
              connectorIds.toSet().length == connectorIds.length &&
              connectorIds.every(ids.contains) &&
              primaryId is String &&
              ids.contains(primaryId) &&
              !connectorIds.contains(primaryId)) {
            final arrows = [
              for (final id in connectorIds)
                source.parts.firstWhere((p) => p.id == id),
            ];
            final layers = await extractConnectorPixels(
              original: pixels,
              connectors: arrows.map((p) => p.originalCrop ?? p.crop).toList(),
              subjects: source.parts
                  .where((p) => !connectorIds.contains(p.id))
                  .map((p) => p.originalCrop ?? p.crop)
                  .toList(),
            );
            check();
            if (layers != null) {
              refinedOwnership = true;
              final replacement = source.copyWith(
                parts: [
                  ReferencePart(
                    id: primaryId,
                    name: original.name,
                    crop: layers.first.crop,
                    image: base64Encode(layers.first.png),
                  ),
                  for (var i = 0; i < arrows.length; i++)
                    ReferencePart(
                      id: arrows[i].id,
                      name: arrows[i].name,
                      crop: layers[i + 1].crop,
                      image: base64Encode(layers[i + 1].png),
                    ),
                ],
              );
              await repo.write(
                board.id,
                draft.state.document.copyWith(boards: [replacement]),
              );
              await draft.load();
              check();
              continue;
            }
          }
          if (attempt >= referenceAnimationRepairLimit) rethrow;
          await draft.reviseRegions(board.id, reviewIssues);
          check();
          if (draft.state.message.isNotEmpty) {
            throw const FormatException(artworkSeparationFailed);
          }
        }
      }
      final settings = const ProjectSettings();
      final scenes = await draft.prepareScenes(
        settings.size,
        separateElements: true,
      );
      check();
      if (scenes == null || scenes.length != 1) {
        throw const FormatException(artworkSeparationFailed);
      }
      final prepared = draft.state.document.boards.single;
      final intact = await IllustrationIntegrity(artworks, vectorizer).prepare(
        project: DoodleProject(settings: settings),
        board: prepared,
        separated: scenes.single,
        active: active,
      );
      check();
      if (intact.intactFallback) {
        throw const FormatException(artworkSeparationUnsafe);
      }
      final ordered = [
        prepared.parts.firstWhere((p) => p.id == primary),
        ...prepared.parts.where((p) => p.id != primary),
      ];
      final parts = List<ArtworkSeparationPart>.unmodifiable([
        for (final part in ordered)
          ArtworkSeparationPart(
            scenes.single.graphics.firstWhere(
              (g) => g.id == '${board.id}-${part.id}',
            ),
            part.crop,
          ),
      ]);
      separateArtwork(
        original,
        parts,
      ); // Same validation used by document commit.
      emit(ArtworkSeparationState(parts: parts));
    } catch (error) {
      if (active()) {
        emit(
          ArtworkSeparationState(
            details: reviewIssues,
            error:
                error is FormatException &&
                    error.message == artworkSeparationUnsafe
                ? artworkSeparationUnsafe
                : artworkSeparationFailed,
          ),
        );
      }
    } finally {
      await draft?.close();
    }
  }

  Future<void> cancel() async {
    ++_epoch;
    await Future.wait([
      images.cancel(),
      planner.cancel(),
      if (vectorizer case CancellableReferenceVectorizer native)
        native.cancel(),
    ]);
  }

  @override
  Future<void> close() {
    ++_epoch;
    return super.close();
  }
}

class _SeparationDraftRepository implements ReferenceRepository {
  _SeparationDraftRepository(this.document);
  ReferenceDocument document;
  @override
  Future<ReferenceDocument?> read(String id) async => document;
  @override
  Future<void> write(String id, ReferenceDocument doc) async {
    document = doc;
  }
}
