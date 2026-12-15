import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/generation/contracts/studio_generation_stopped.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_profiles/domain/profile_generation_failure.dart';
import '../../../design_profiles/domain/profile_generation_snapshot.dart';
import '../../../design_profiles/domain/profile_visual_review.dart';
import '../../../technical_studio/domain/composition/technical_board_production.dart';
import '../../../technical_studio/domain/technical_board_geometry.dart';
import '../animation/reference_animation_checkpoint.dart';
import '../contracts/reference_animation_preparer.dart';
import '../contracts/reference_vectorizer.dart';
import '../processing/reference_board_cutouts.dart';
import '../processing/reference_image_normalizer.dart';
import '../reference_document.dart';
import '../reference_document_edits.dart';
import '../reference_draft_edits.dart';
import '../reference_generation_identity.dart';
import '../reference_narration.dart';
import '../reference_svg_archive.dart';
import '../use_cases/generation/generate_reference_board.dart';
import '../use_cases/generation/resolve_generation_model.dart';
import '../use_cases/generation/revise_reference_part.dart';
import '../use_cases/planning/plan_reference_scenes.dart';
import '../use_cases/preparation/prepare_reference_scenes.dart';
import '../use_cases/preparation/reference_preparation_progress.dart';
import '../use_cases/regions/reference_cutout_edits.dart';
import '../use_cases/regions/reference_regions.dart';
import 'reference_draft_writer.dart';
import 'reference_generation_sessions.dart';
import 'reference_operation_controller.dart';

export '../use_cases/preparation/reference_preparation_progress.dart';

part 'reference_state.dart';
part 'reference_draft_session.dart';
part 'reference_failure.dart';

/// Shared command surface for the visual editor and headless production.
/// Draft writes, generation checkpoints and cancellation are per session.
class ReferenceCubit extends Cubit<ReferenceState> {
  ReferenceCubit({
    required this.projectId,
    required this.repository,
    required this.images,
    required this.planner,
    required this.model,
    this.initialReference,
    this.initialProfile,
    this.modelProvider,
    this.vectorizer,
    this.ownsImages = true,
    this.isOperationCurrent,
    this.technical,
    this.canvas,
    this.initialTechnicalStyle = false,
    this.providedMaterial,
    this.onBoardClassified,
    this.knownBoardKinds = const {},
    this.generationSessions,
    this.generationScope,
    this.animationProduction,
    this.writeArchive,
  }) : super(ReferenceState());
  final ReferenceArchiveWriter? writeArchive;
  final ReferenceAnimationPreparer? animationProduction;
  final String projectId, model;
  final ProfileGenerationSessionRepository? generationSessions;
  final String? generationScope;
  // The manual studio owns its image connection; automated sessions borrow it.
  final bool ownsImages;
  final bool Function()? isOperationCurrent;
  final String? initialReference;
  final DesignProfile? initialProfile;
  final String Function()? modelProvider;
  final ReferenceRepository repository;
  final ReferenceImageAi images;
  final ReferenceVectorizer? vectorizer;
  final TechnicalBoardProduction? technical;
  final Size? canvas;
  final bool initialTechnicalStyle;

  /// Null identifies the manual studio's own user script/revision fields.
  /// Automated callers provide human messages separately from generated briefs.
  final String? providedMaterial;
  final Future<void> Function(String id, bool native)? onBoardClassified;
  final Map<String, bool> knownBoardKinds;
  final StudioAi planner;

  late final _operations = ReferenceOperationController(
    isCurrent: isOperationCurrent,
  );

  late final _generation = ReferenceGenerationSessions(
    repository:
        generationSessions ??
        (repository is ProfileGenerationSessionRepository
            ? repository as ProfileGenerationSessionRepository
            : null),
    scope: generationScope ?? 'reference:$projectId',
    images: images,
    reviewer: planner,
    active: () => !_obsolete,
    normalize: normalize,
    onProgress: (message) => emit(state._working(message)),
    onRefresh: (subject, info) => emit(state._refreshed(subject, info)),
    onFailure: (error) => emit(state._generationFailed(error)),
  );

  late final _draft = _ReferenceDraftSession(
    read: () => state,
    publish: emit,
    operations: _operations,
    writer: ReferenceDraftWriter(repository, projectId),
    generation: _generation,
    images: images,
    planner: planner,
    vectorizer: vectorizer,
  );

  bool get _obsolete => _operations.obsolete;
  bool get canUndoClear => _draft.canUndoClear;
  Future<bool> clearDraft() => _draft.clearDraft();
  Future<bool> undoClear() => _draft.undoClear();
  Future<void> run(Future<void> Function() work, {String busyMessage = ''}) =>
      _draft.run(work, busyMessage: busyMessage);

  Future<String> _generationModel({String fallback = ''}) =>
      resolveGenerationModel(
        planner: planner,
        selected: modelProvider?.call() ?? model,
        fallback: fallback,
      );

  Future<void> load() => _draft.load(
    readDocument: () => repository.read(projectId),
    initialReference: initialReference,
    initialProfile: initialProfile,
    initialTechnicalStyle: initialTechnicalStyle,
  );

  Future<void> exportSvgElements(String boardId) => run(() async {
    final destination = writeArchive;
    if (destination == null) {
      throw StateError('No archive destination configured');
    }
    final board = state.document.boardById(boardId);
    await destination(ReferenceSvgArchive.fromBoard(board));
  });

  Future<void> setProfile(DesignProfile profile) =>
      _draft.edit((doc) => doc.withProfile(profile));

  Future<void> setTechnicalStyle(bool enabled) => run(() async {
    if (technical == null || (enabled && state.document.profile != null)) {
      return;
    }
    await _draft.save(state.document.copyWith(technicalStyle: enabled));
  });

  Future<void> setReference(String name, Uint8List bytes) => run(() async {
    if (_obsolete) return;
    final png = await normalize(bytes);
    await _draft.save(state.document.withReference(name, png));
  });

  Future<Uint8List> normalize(Uint8List bytes) =>
      normalizeReferenceImage(bytes);

  Future<void> plan(
    String script, {
    int sceneCount = 0,
    int transition = 3,
    List<String>? narrationWords,
    List<ReferenceWordTiming>? narrationTimings,
    String direction = '',
  }) => run(() async {
    final plan = await planReferenceScenes(
      document: state.document,
      planner: planner,
      resolveModel: _generationModel,
      isObsolete: () => _obsolete,
      technicalAvailable: technical != null,
      script: script,
      sceneCount: sceneCount,
      transition: transition,
      narrationWords: narrationWords,
      narrationTimings: narrationTimings,
      direction: direction,
    );
    if (plan != null && !_obsolete) await _draft.save(plan);
  });

  Future<void> setSceneTransition(int value) =>
      _draft.edit((doc) => doc.withTransition(value));

  Future<void> addScene(String brief, {int transition = 3}) =>
      _draft.edit((doc) => doc.appendScene(brief, transition: transition));

  // Board and part generation share the same resumable checkpoint store.
  Future<void> generate(
    String id,
    String revision, {
    bool resumeOnly = false,
    bool startNew = false,
    bool recompose = false,
  }) => run(
    () => generateReferenceBoard(
      document: state.document,
      id: id,
      revision: revision,
      sessions: _generation,
      resolveModel: () => _generationModel(
        fallback: resumeOnly ? boardGeneration(id)?.model ?? '' : '',
      ),
      save: _draft.save,
      resumeOnly: resumeOnly,
      startNew: startNew,
      recompose: recompose,
      independent: animationProduction != null,
      technical: technical,
      knownTechnical: knownBoardKinds[id],
      canvas: canvas,
      providedMaterial: providedMaterial,
      onClassified: onBoardClassified,
    ),
  );

  ProfileGenerationSessionInfo? boardGeneration(String id) =>
      state.boardGeneration(id);
  bool hasPendingBoardGeneration(String id) =>
      state.hasPendingBoardGeneration(id);
  bool canResumeBoardGeneration(String id) =>
      state.canResumeBoardGeneration(id);
  Future<void> resumeGeneration(String id) =>
      generate(id, boardGeneration(id)?.intent ?? '', resumeOnly: true);
  Future<void> restartGeneration(String id, String revision) =>
      generate(id, revision, startNew: true);

  Future<void> revisePart(
    String board,
    String part,
    String instruction, {
    bool resumeOnly = false,
    bool startNew = false,
  }) => run(
    () => reviseReferencePart(
      document: state.document,
      boardId: board,
      partId: part,
      instruction: instruction,
      sessions: _generation,
      crop: cropImage,
      resolveModel: () => _generationModel(
        fallback: resumeOnly ? partGeneration(board, part)?.model ?? '' : '',
      ),
      save: _draft.save,
      resumeOnly: resumeOnly,
      startNew: startNew,
    ),
  );

  Future<void> acceptPart(String board, String part) => _draft.edit(
    (doc) => doc.editPart(board, part, (value) => value.accept()),
  );

  ProfileGenerationSessionInfo? partGeneration(String board, String part) =>
      state.partGeneration(board, part);
  bool hasPendingPartGeneration(String board, String part) =>
      state.hasPendingPartGeneration(board, part);
  bool canResumePartGeneration(String board, String part) =>
      state.canResumePartGeneration(board, part);
  Future<void> restartPartGeneration(
    String board,
    String part,
    String instruction,
  ) => revisePart(board, part, instruction, startNew: true);
  Future<void> resumePartGeneration(String board, String part) => revisePart(
    board,
    part,
    partGeneration(board, part)?.intent ?? '',
    resumeOnly: true,
  );

  // Approval and region editing.
  ReferenceRegions get _regions {
    final epoch = _operations.epoch;
    return ReferenceRegions(
      document: () => state.document,
      save: _draft.save,
      active: () => epoch == _operations.epoch && !_obsolete,
      images: images,
      resolveModel: _generationModel,
      cropImage: cropImage,
      vectorizer: vectorizer,
    );
  }

  late final _cutouts = ReferenceCutoutEdits(cropImage);

  Future<void> approve(String id) => _draft.edit((doc) => doc.approveBoard(id));

  Future<void> addRegion(String id, String name, Rect crop) =>
      _draft.edit((doc) => doc.addRegion(id, name, crop));

  Future<void> suggestRegions(String id) => run(
    () => _regions.suggest(id),
    busyMessage: 'Analyzing detailed element boundaries. This may take several minutes; you can cancel. Saved artwork is unchanged.',
  );

  /// Region-only correction in an isolated production draft. The previous
  /// source and regions remain intact until a real complete proposal returns.
  Future<void> reviseRegions(String id, List<String> issues) => run(
    () => _regions.suggest(id, revisionIssues: List.unmodifiable(issues)),
  );

  Future<void> repairApprovedArtwork() => run(() async {
    final repaired = await _cutouts.repairApprovedArtwork(state.document);
    await _draft.save(repaired);
  });

  Future<void> traceRegions(String boardId) =>
      run(() => _regions.trace(boardId));

  Future<void> acceptSvg(String boardId, String partId) => _draft.edit(
    (doc) => doc.editPart(boardId, partId, (part) => part.acceptSvg()),
  );

  Future<Uint8List> cutoutSource(String boardId, String partId) async =>
      _cutouts.source(state.document.boardById(boardId), partId);

  Future<void> setCutout(
    String boardId,
    String partId,
    List<List<Offset>> contours,
  ) => run(() async {
    final result = await _cutouts.apply(
      state.document,
      boardId,
      partId,
      contours,
    );
    await _draft.save(result);
  });

  Future<void> removeRegion(String board, String part) =>
      _draft.edit((doc) => doc.removeRegion(board, part));

  Future<Uint8List> cropImage(String png, Rect r) => cropReferenceImage(png, r);

  /// The default add action never falls back silently to bitmap graphics.
  /// Persist each completed conversion so a retry does not retrace saved work.
  Future<List<Scene>?> prepareScenes(
    Size canvas, {
    bool separateElements = false,
    Future<void> Function(ReferenceBoard)? onPreparedBoard,
  }) async {
    List<Scene>? result;
    await run(() async {
      try {
        final prepare = PrepareReferenceScenes(
          projectId: projectId,
          regions: _regions,
          animation: animationProduction,
          report: _reportPreparation,
        );
        final scenes = await prepare(
          canvas,
          separateElements: separateElements,
          onPreparedBoard: onPreparedBoard,
        );
        if (!_obsolete) result = scenes;
      } catch (error) {
        final failure = _preparationFailure(error, state.preparation?.stage);
        if (identical(failure, error)) rethrow;
        throw failure;
      }
    });
    return result;
  }

  void _reportPreparation(
    ReferencePreparationProgress progress, {
    String message = '',
  }) {
    if (!_obsolete) emit(state._preparing(progress, message));
  }

  /// Invalidate late network/native results before allowing another attempt.
  Future<void> cancelPreparation() => state.preparation == null
      ? Future.value()
      : _draft.cancel(
          'Preparation stopped. Completed elements are saved; continue to finish the remaining scenes.',
        );

  Future<void> cancelGeneration() =>
      _draft.cancel('Generation stopped. Saved artwork is unchanged.');

  @override
  Future<void> close() async {
    _operations.close();
    _generation.clear();
    if (ownsImages) await images.close();
    return super.close();
  }
}
