import 'dart:ui';

import '../../../../../core/document/domain/project.dart';
import '../../contracts/reference_animation_preparer.dart';
import '../../reference_document.dart';
import '../../reference_document_edits.dart';
import '../regions/reference_regions.dart';
import 'build_reference_scenes.dart';
import 'convert_reference_board.dart';
import 'reference_preparation_progress.dart';

/// Scoped to one operation. Each checkpoint can replace the draft, so keep
/// board identities stable and resolve their latest contents as work proceeds.
final class PrepareReferenceScenes {
  const PrepareReferenceScenes({
    required this.projectId,
    required this.regions,
    required this.animation,
    required this.report,
  });
  final String projectId;
  final ReferenceRegions regions;
  final ReferenceAnimationPreparer? animation;
  final void Function(ReferencePreparationProgress progress, {String message})
  report;

  Future<List<Scene>?> call(
    Size canvas, {
    bool separateElements = false,
    Future<void> Function(ReferenceBoard)? onPreparedBoard,
  }) async {
    final ids = [
      for (final board in regions.document().boards)
        if (board.approved) board.id,
    ];
    final animated = <String, Scene>{};
    for (final (index, id) in ids.indexed) {
      if (!regions.active()) return null;
      var board = regions.document().boardById(id);
      if (board.editableScene != null) continue;
      final step = _BoardProgress(index + 1, ids.length, report);
      final production = animation;
      if (separateElements &&
          production != null &&
          board.independentAnimation) {
        step.separating();
        final model = await regions.resolveModel();
        if (!regions.active()) return null;
        animated[id] = await production.prepare(
          projectId: projectId,
          board: board,
          reference: regions.document().reference!,
          canvas: canvas,
          model: model,
          active: regions.active,
          progress: (phase) {
            if (regions.active()) step.animation(phase);
          },
        );
        if (!regions.active()) return null;
        continue;
      }
      if (separateElements && board.parts.isEmpty) {
        step.separating();
        await regions.suggest(id, approvedOnly: true);
        if (!regions.active()) return null;
        board = regions.document().boardById(id);
      }
      await onPreparedBoard?.call(board);
      if (!regions.active()) return null;
      if (separateElements) step.converting(0, board.parts.length);
      await convertReferenceBoard(
        board,
        vectorizer: regions.vectorizer,
        checkCutouts: regions.checkCutouts,
        cropImage: regions.cropImage,
        save: regions.saveBoard,
        active: regions.active,
        progress: separateElements ? step.converting : null,
      );
      if (!regions.active()) return null;
    }
    // The final pass also visits already editable boards and completed traces.
    for (final board in regions.document().boards) {
      await onPreparedBoard?.call(board);
      if (!regions.active()) return null;
    }
    if (!regions.active()) return null;
    return buildReferenceScenes(
      regions.document(),
      canvas,
      separateElements: separateElements,
      animated: animated,
    );
  }
}

final class _BoardProgress {
  const _BoardProgress(this.index, this.count, this.report);
  final int index, count;
  final void Function(ReferencePreparationProgress progress, {String message})
  report;

  void separating() => report(
    ReferencePreparationProgress(
      index,
      count,
      ReferencePreparationStage.separating,
    ),
  );
  void converting(int element, int total) => report(
    ReferencePreparationProgress(
      index,
      count,
      ReferencePreparationStage.converting,
      element: element,
      elements: total,
    ),
  );
  void animation(ReferenceAnimationStep step) => report(
    ReferencePreparationProgress(
      index,
      count,
      step == ReferenceAnimationStep.converting
          ? ReferencePreparationStage.converting
          : ReferencePreparationStage.separating,
    ),
    message: step.label,
  );
}
