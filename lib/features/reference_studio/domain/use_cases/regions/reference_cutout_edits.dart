import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../processing/reference_cutout.dart';
import '../../reference_document.dart';
import '../../reference_document_edits.dart';

/// Always start from the original pixels when changing an existing mask.
final class ReferenceCutoutEdits {
  const ReferenceCutoutEdits(this.cropImage);
  final Future<Uint8List> Function(String, Rect) cropImage;

  Future<Uint8List> source(ReferenceBoard board, String partId) async {
    final part = board.parts.firstWhere((p) => p.id == partId);
    final source = part.cutoutSource ?? part.image;
    return source == null
        ? cropImage(board.image!, part.crop)
        : base64Decode(source);
  }

  Future<ReferenceDocument> apply(
    ReferenceDocument document,
    String boardId,
    String partId,
    List<List<Offset>> contours,
  ) async {
    final validated = readCutoutContours(cutoutJson(contours));
    if (validated.isEmpty) {
      throw const FormatException('A cutout needs a contour');
    }
    final pixels = await source(document.boardById(boardId), partId);
    final image = base64Encode(await isolateReferencePixels(pixels, validated));
    return document.editPart(
      boardId,
      partId,
      (p) => ReferencePart(
        id: p.id,
        name: p.name,
        crop: p.crop,
        originalCrop: p.originalCrop,
        image: image,
        cutoutSource: base64Encode(pixels),
        contours: validated,
      ),
    );
  }

  /// Repair legacy proposals while retaining pending image revisions.
  Future<ReferenceDocument> repairApprovedArtwork(
    ReferenceDocument document,
  ) async {
    final boards = <ReferenceBoard>[];
    for (final board in document.boards) {
      if (!board.approved ||
          board.image == null ||
          board.editableScene != null) {
        boards.add(board);
        continue;
      }
      final parts = <ReferencePart>[];
      for (final part in board.parts) {
        final original =
            part.cutoutSource ?? (part.contours.isEmpty ? part.image : null);
        parts.add(
          ReferencePart(
            id: part.id,
            name: part.name,
            crop: part.crop,
            originalCrop: part.originalCrop,
            image:
                original ??
                base64Encode(await cropImage(board.image!, part.crop)),
            candidate: part.candidate,
            contours: part.contours,
            automaticContours: part.contours.isNotEmpty,
          ),
        );
      }
      boards.add(board.copyWith(clearWholeSvg: true, parts: parts));
    }
    return document.copyWith(boards: boards);
  }
}
