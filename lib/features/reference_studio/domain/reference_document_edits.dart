import 'dart:ui';

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/raster_artwork.dart';
import 'reference_document.dart';

/// Board edits preserve order, other boards and any unrelated draft settings.
extension ReferenceDocumentEdits on ReferenceDocument {
  ReferenceBoard boardById(String id) => boards.firstWhere((b) => b.id == id);

  ReferenceDocument editBoard(
    String id,
    ReferenceBoard Function(ReferenceBoard) edit,
  ) => copyWith(
    boards: [for (final board in boards) board.id == id ? edit(board) : board],
  );

  ReferenceDocument editPart(
    String boardId,
    String partId,
    ReferencePart Function(ReferencePart) edit,
  ) => editBoard(
    boardId,
    (board) => board.copyWith(
      parts: [
        for (final part in board.parts) part.id == partId ? edit(part) : part,
      ],
    ),
  );

  ReferenceDocument approveBoard(String id) => editBoard(id, (board) {
    if (board.candidate == null) return board;
    return board.copyWith(
      image: board.candidate,
      clearWholeSvg: true,
      clearCandidate: true,
      approved: true,
      independentAnimation: board.independentCandidate,
      independentCandidate: false,
      editableScene: board.editableCandidate,
      clearEditableScene: board.editableCandidate == null,
      clearEditableCandidate: true,
    );
  });

  ReferenceDocument addRegion(String id, String name, Rect crop) {
    rasterCrop({
      'crop': [crop.left, crop.top, crop.width, crop.height],
    });
    final board = boardById(id);
    if (!board.approved ||
        board.editableScene != null ||
        board.image == null ||
        board.parts.length >= 32 ||
        name.trim().isEmpty) {
      throw StateError('Approve first');
    }
    final part = ReferencePart(id: newId(), name: name.trim(), crop: crop);
    return editBoard(id, (item) => item.copyWith(parts: [...item.parts, part]));
  }

  ReferenceDocument removeRegion(String id, String partId) => editBoard(
    id,
    (board) => board.copyWith(
      parts: board.parts.where((part) => part.id != partId).toList(),
    ),
  );
}
