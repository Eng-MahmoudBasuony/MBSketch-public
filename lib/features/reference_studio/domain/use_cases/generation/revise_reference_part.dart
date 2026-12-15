import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../reference_document.dart';
import '../../reference_document_edits.dart';
import '../../reference_generation_identity.dart';
import '../../sessions/reference_generation_sessions.dart';
import 'reference_generation_prompt.dart';

/// Prefer a pending candidate to the accepted part. Only crop the source
/// board for a part which has never had its own pixels.
Future<void> reviseReferencePart({
  required ReferenceDocument document,
  required String boardId,
  required String partId,
  required String instruction,
  required ReferenceGenerationSessions sessions,
  required Future<Uint8List> Function(String, Rect) crop,
  required Future<String> Function() resolveModel,
  required Future<void> Function(ReferenceDocument) save,
  required bool resumeOnly,
  required bool startNew,
}) async {
  if (instruction.trim().isEmpty) return;
  final board = document.boardById(boardId);
  final part = board.parts.firstWhere((item) => item.id == partId);
  final source = part.candidate ?? part.image;
  final target = source == null
      ? await crop(board.image!, part.crop)
      : base64Decode(source);
  if (!sessions.active()) return;
  final model = await resolveModel();
  if (!sessions.active()) return;
  await sessions.generate(
    subject: referencePartGenerationSubject(boardId, partId),
    sourceKey: referenceGenerationSourceKey(document, board, part: part),
    intent: instruction,
    resumeOnly: resumeOnly,
    startNew: startNew,
    deliver: (bytes) async {
      if (!sessions.active()) return;
      final png = base64Encode(bytes);
      await save(
        document.editPart(boardId, partId, (item) => item.propose(png)),
      );
    },
    profile: board.profile,
    model: model,
    reference: base64Decode(document.reference!),
    target: target,
    prompt: referencePartPrompt(board, part, instruction),
  );
}
