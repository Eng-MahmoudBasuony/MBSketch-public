import 'dart:typed_data';
import 'dart:ui';

import '../../../../../core/generation/contracts/reference_image_ai.dart';
import '../../contracts/reference_vectorizer.dart';
import '../../processing/reference_board_cutouts.dart';
import '../../reference_document.dart';
import '../../reference_document_edits.dart';
import 'suggest_reference_regions.dart';
import 'trace_reference_regions.dart';

/// Manual edits and automated preparation share these checkpoint boundaries.
final class ReferenceRegions {
  const ReferenceRegions({
    required this.document,
    required this.save,
    required this.active,
    required this.images,
    required this.resolveModel,
    required this.cropImage,
    required this.vectorizer,
  });
  final ReferenceDocument Function() document;
  final Future<void> Function(ReferenceDocument) save;
  final bool Function() active;
  final ReferenceImageAi images;
  final Future<String> Function() resolveModel;
  final Future<Uint8List> Function(String, Rect) cropImage;
  final ReferenceVectorizer? vectorizer;

  Future<void> saveBoard(ReferenceBoard board) =>
      save(document().editBoard(board.id, (_) => board));

  Future<ReferenceBoard> checkCutouts(ReferenceBoard board) =>
      ReferenceBoardCutouts(
        persist: saveBoard,
        isObsolete: () => !active(),
        cropImage: cropImage,
      ).check(board);

  Future<void> suggest(
    String id, {
    bool approvedOnly = false,
    List<String>? revisionIssues,
  }) async {
    final doc = document();
    final parts = await suggestReferenceRegions(
      board: doc.boardById(id),
      approvedOnly: approvedOnly,
      revisionIssues: revisionIssues,
      images: images,
      resolveModel: resolveModel,
      isObsolete: () => !active(),
      cropImage: cropImage,
    );
    if (parts == null || !active()) return;
    await save(
      doc.editBoard(
        id,
        (old) =>
            old.copyWith(parts: parts, clearWholeSvg: revisionIssues != null),
      ),
    );
    if (active()) await checkCutouts(document().boardById(id));
  }

  Future<void> trace(String boardId) async {
    final tracer = vectorizer;
    if (tracer == null) throw StateError('Vector conversion unavailable');
    final doc = document();
    final proposal = await traceReferenceRegions(
      doc.boardById(boardId),
      vectorizer: tracer,
      checkCutouts: checkCutouts,
      cropImage: cropImage,
      active: active,
    );
    if (proposal != null && active()) {
      await save(doc.editBoard(boardId, (_) => proposal));
    }
  }
}
