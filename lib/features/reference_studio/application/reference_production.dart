import '../../design_profiles/domain/profile_generation_snapshot.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../design_profiles/domain/design_profile.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/generation/contracts/studio_ai.dart';
import 'reference_cubit.dart';
import '../domain/reference_document.dart';
import '../../../core/generation/contracts/reference_image_ai.dart';
import '../domain/reference_narration.dart';
import 'ports/reference_vectorizer.dart';
import '../../technical_studio/application/technical_board_production.dart';

class ReferenceProductionResult {
  ReferenceProductionResult(
    this.document,
    List<Scene> scenes, {
    Iterable<String> reusedBoardIds = const [],
    Iterable<String> reusedPendingBoardIds = const [],
  }) : scenes = List.unmodifiable(scenes),
       reusedBoardIds = Set.unmodifiable(reusedBoardIds),
       reusedPendingBoardIds = Set.unmodifiable(reusedPendingBoardIds);
  final ReferenceDocument document;
  final List<Scene> scenes;
  final Set<String> reusedBoardIds, reusedPendingBoardIds;
  List<String> get narration => [
    for (final board in document.boards) board.narration!,
  ];
}

/// Automates the very same planning, full-board rendering, separation, repair
/// and vector preparation used by the manual studio. It owns an isolated draft
/// session only; inference and the native vectorizer belong to composition.
class ReferenceProduction {
  ReferenceProduction({
    required this.planner,
    required this.images,
    required this.vectorizer,
    this.technical,
    this.generationSessions,
    this.generationDrafts,
    this.generationScope = 'reference-production',
  });
  final ProfileGenerationSessionRepository? generationSessions;
  final ReferenceRepository? generationDrafts;
  final String generationScope;
  final StudioAi planner;
  final ReferenceImageAi images;
  final ReferenceVectorizer vectorizer;
  final TechnicalBoardProduction? technical;
  int _epoch = 0;
  bool _busy = false;

  bool get supportsRegionRevision => images is ReferenceRegionRevisionAi;

  /// Borrows the unchanged source, dependencies and existing studio validation.
  /// It never enters the generation path or changes other boards.
  Future<({ReferenceBoard board, Scene scene})> reviseRegions({
    required ReferenceBoard board,
    required List<String> issues,
    required String model,
    required Uint8List reference,
    required Size canvas,
    required bool Function() active,
    required Future<void> Function(ReferenceBoard) onPrepared,
  }) async {
    if (_busy) throw StateError('Reference production is already running');
    if (!supportsRegionRevision ||
        !board.approved ||
        board.parts.length < 2 ||
        board.candidate != null ||
        board.image == null ||
        board.editableScene != null ||
        issues.isEmpty) {
      throw const FormatException('Invalid region-only revision');
    }
    _busy = true;
    final epoch = ++_epoch;
    final session = ReferenceCubit(
      projectId: newId(),
      repository: _ProductionDraft(
        ReferenceDocument(
          reference: base64Encode(reference),
          script: board.sourceScript ?? board.narration ?? '',
          boards: [board],
          profile: board.profile,
        ),
      ),
      planner: planner,
      images: images,
      vectorizer: vectorizer,
      model: model,
      ownsImages: false,
      isOperationCurrent: () => epoch == _epoch && active(),
      canvas: canvas,
    );
    void check() {
      if (epoch != _epoch || !active()) {
        throw const FormatException('stale_project');
      }
      if (session.state.generationFailure != null) {
        throw session.state.generationFailure!;
      }
      if (session.state.message.isNotEmpty) {
        throw FormatException(session.state.message);
      }
    }

    try {
      check();
      await session.load();
      await session.reviseRegions(board.id, issues);
      check();
      String geometry(ReferenceBoard value) {
        final regions = [
          for (final part in value.parts)
            jsonEncode({
              'crop': [
                part.crop.left,
                part.crop.top,
                part.crop.width,
                part.crop.height,
              ],
              'contours': [
                for (final loop in part.contours)
                  [
                    for (final point in loop) [point.dx, point.dy],
                  ],
              ],
            }),
        ]..sort();
        return jsonEncode(regions);
      }

      if (geometry(session.state.document.boards.single) == geometry(board)) {
        throw const FormatException('Region revision did not change geometry');
      }
      await onPrepared(session.state.document.boards.single);
      check();
      final scenes = await session.prepareScenes(
        canvas,
        separateElements: true,
        onPreparedBoard: onPrepared,
      );
      check();
      if (scenes == null || scenes.length != 1) {
        throw const FormatException('Invalid region-only revision');
      }
      final result = session.state.document.boards.single;
      if (result.image != board.image ||
          result.id != board.id ||
          result.narration != board.narration ||
          result.title != board.title ||
          result.prompt != board.prompt ||
          result.sourceScript != board.sourceScript) {
        throw const FormatException('Region revision changed source identity');
      }
      return (board: result, scene: scenes.single);
    } finally {
      await session.close();
      _busy = false;
    }
  }

  Future<ReferenceProductionResult> produce({
    required String model,
    required String script,
    required String direction,
    required Uint8List reference,
    required Size canvas,
    required bool Function() active,
    required void Function(String) progress,
    required void Function(List<String>) validateNarration,
    List<String>? words,
    List<ReferenceWordTiming>? timings,
    int sceneCount = 0,
    List<ReferenceBoard>? plannedBoards,
    List<ReferenceBoard> preparedBoards = const [],
    List<ReferenceBoard> pendingBoards = const [],
    Map<String, bool> knownBoardKinds = const {},
    Future<void> Function(String, bool)? onClassified,
    Future<void> Function(ReferenceBoard)? onGenerated,
    Future<void> Function(ReferenceBoard)? onPrepared,
    String providedMaterial = '',
    DesignProfile? profile,
  }) async {
    if (_busy) throw StateError('Reference production is already running');
    _busy = true;
    final epoch = ++_epoch;
    final reused = <String, ReferenceBoard>{};
    final resumedPending = <String>{};
    final seeds = plannedBoards == null
        ? null
        : [
            for (final board in plannedBoards)
              () {
                final cached = preparedBoards
                    .where(
                      (b) =>
                          b.profile?.artworkKey == board.profile?.artworkKey &&
                          b.id == board.id &&
                          b.title == board.title &&
                          b.prompt == board.prompt &&
                          b.narration == board.narration &&
                          b.sourceScript == board.sourceScript &&
                          b.approved &&
                          b.image != null &&
                          (b.editableScene != null ||
                              (b.parts.length >= 2 &&
                                  b.parts.every((p) => p.svg != null))),
                    )
                    .firstOrNull;
                if (cached != null) reused[board.id] = cached;
                final pending = pendingBoards
                    .where(
                      (b) =>
                          b.profile?.artworkKey == board.profile?.artworkKey &&
                          b.id == board.id &&
                          b.title == board.title &&
                          b.prompt == board.prompt &&
                          b.narration == board.narration &&
                          b.sourceScript == board.sourceScript,
                    )
                    .firstOrNull;
                if (pending != null && cached == null) {
                  resumedPending.add(board.id);
                }
                return cached ?? pending ?? board;
              }(),
          ];
    // A stable isolated draft retains scene IDs and completed processing stages.
    // Its key contains the exact source inputs; it never reads the manual studio.
    final productionKey = profileGenerationDigest(
      utf8.encode(
        jsonEncode({
          'owner': generationScope,
          'model': model,
          'script': script,
          'direction': direction,
          'reference': profileGenerationDigest(reference),
          'profile': profile?.artworkKey,
          'size': [canvas.width, canvas.height],
          'sceneCount': sceneCount,
          'technical': technical != null,
          'material': providedMaterial,
          'words': words,
          'timings': timings?.map((t) => [t.start, t.end]).toList(),
          'plan': plannedBoards?.map((b) => b.toJson()).toList(),
        }),
      ),
    );
    final session = ReferenceCubit(
      projectId: productionKey,
      generationSessions: generationSessions,
      generationScope: '$generationScope:$productionKey',
      repository: _ProductionDraft(
        plannedBoards == null
            ? null
            : ReferenceDocument(
                reference: base64Encode(reference),
                script: script,
                boards: seeds!,
                profile: profile,
                technicalStyle: technical != null && profile == null,
              ),
        backing: generationDrafts,
      ),
      planner: planner,
      images: images,
      vectorizer: vectorizer,
      model: model,
      ownsImages: false,
      isOperationCurrent: () => epoch == _epoch && active(),
      initialReference: base64Encode(reference),
      initialProfile: profile,
      technical: technical,
      canvas: canvas,
      initialTechnicalStyle: technical != null && profile == null,
      providedMaterial: providedMaterial,
      knownBoardKinds: knownBoardKinds,
      onBoardClassified: onClassified,
    );
    void check() {
      if (epoch != _epoch || !active()) {
        throw const FormatException('stale_project');
      }
      if (session.state.generationFailure != null) {
        throw session.state.generationFailure!;
      }
      if (session.state.message.isNotEmpty) {
        throw FormatException(session.state.message);
      }
    }

    final subscription = session.stream.listen((state) {
      if (epoch != _epoch || !active()) return;
      if (state.busy && state.message.isNotEmpty) progress(state.message);
      final preparation = state.preparation;
      if (preparation != null) {
        progress(
          preparation.stage == ReferencePreparationStage.separating
              ? 'Separating visual scene elements…'
              : 'Preparing visual scene elements…',
        );
      }
    });
    try {
      check();
      await session.load();
      check();
      final boards = session.state.document.boards;
      final needsFreshImages =
          boards.isEmpty ||
          boards.any(
            (b) =>
                !reused.containsKey(b.id) &&
                b.candidate == null &&
                b.image == null &&
                b.editableCandidate == null &&
                b.editableScene == null &&
                session.boardGeneration(b.id) == null,
          );
      if ((technical == null || profile != null) &&
          needsFreshImages &&
          !await images.available()) {
        throw const FormatException(
          'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.',
        );
      }
      check();
      progress('Planning visual scenes from narration…');
      if (plannedBoards == null && session.state.document.boards.isNotEmpty) {
        resumedPending.addAll(session.state.document.boards.map((b) => b.id));
      }
      if (plannedBoards == null && session.state.document.boards.isEmpty) {
        await session.plan(
          script,
          sceneCount: sceneCount,
          transition: 0,
          direction: direction,
          narrationWords: words ?? script.trim().split(RegExp(r'\s+')),
          narrationTimings: timings,
        );
      }
      check();
      // Validate exact recorded partitions before spending image requests.
      validateNarration([
        for (final board in session.state.document.boards) board.narration!,
      ]);
      final ids = session.state.document.boards.map((b) => b.id).toList();
      for (final id in ids) {
        check();
        if (reused.containsKey(id)) continue;
        progress('Generating complete visual scenes…');
        final board = session.state.document.boards.firstWhere(
          (b) => b.id == id,
        );
        if (!resumedPending.contains(id) ||
            (board.image == null &&
                board.candidate == null &&
                board.editableScene == null &&
                board.editableCandidate == null)) {
          await session.generate(id, direction);
          check();
        }
        await onGenerated?.call(
          session.state.document.boards.firstWhere((b) => b.id == id),
        );
        check();
        await session.approve(id);
        check();
      }
      final scenes = await session.prepareScenes(
        canvas,
        separateElements: true,
        onPreparedBoard: onPrepared,
      );
      check();
      if (scenes == null || scenes.length != ids.length || scenes.isEmpty) {
        throw const FormatException('Visual scene preparation needs review.');
      }
      return ReferenceProductionResult(
        session.state.document,
        scenes,
        reusedPendingBoardIds: resumedPending,
        reusedBoardIds: [
          for (final board in session.state.document.boards)
            if (reused.containsKey(board.id) &&
                jsonEncode(board.toJson()) ==
                    jsonEncode(reused[board.id]!.toJson()))
              board.id,
        ],
      );
    } finally {
      await subscription.cancel();
      await session.close();
      _busy = false;
    }
  }

  Future<void> cancel() async {
    ++_epoch;
    await Future.wait([
      planner.cancel(),
      images.cancel(),
      if (vectorizer is CancellableReferenceVectorizer)
        (vectorizer as CancellableReferenceVectorizer).cancel(),
    ]);
  }
}

/// A production attempt must never read or overwrite the manual studio draft.
class _ProductionDraft implements ReferenceRepository {
  _ProductionDraft(this._document, {this.backing});
  final ReferenceRepository? backing;
  ReferenceDocument? _document;
  @override
  Future<ReferenceDocument?> read(String id) async =>
      _document ??= await backing?.read(id);
  @override
  Future<void> write(String id, ReferenceDocument doc) async {
    await backing?.write(id, doc);
    _document = doc;
  }
}
