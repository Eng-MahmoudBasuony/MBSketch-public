import 'dart:convert';
import 'dart:ui';

import '../../../../../core/document/domain/project.dart';
import '../../../../technical_studio/domain/composition/technical_board_production.dart';
import '../../contracts/reference_image_ai.dart';
import '../../reference_document.dart';
import '../../reference_document_edits.dart';
import '../../reference_generation_identity.dart';
import '../../sessions/reference_generation_sessions.dart';
import 'reference_generation_prompt.dart';

/// Stage a technical or raster candidate. Image delivery must finish inside
/// the generation lease so a failed write remains resumable.
Future<void> generateReferenceBoard({
  required ReferenceDocument document,
  required String id,
  required String revision,
  required ReferenceGenerationSessions sessions,
  required Future<String> Function() resolveModel,
  required Future<void> Function(ReferenceDocument) save,
  required bool resumeOnly,
  required bool startNew,
  required bool recompose,
  required bool independent,
  TechnicalBoardProduction? technical,
  bool? knownTechnical,
  Size? canvas,
  String? providedMaterial,
  Future<void> Function(String, bool)? onClassified,
}) async {
  final board = document.boardById(id);
  if (board.parts.isNotEmpty) throw StateError('Edit selected parts instead');
  final model = await resolveModel();
  if (!sessions.active()) return;

  final editable =
      board.editableScene != null || board.editableCandidate != null;
  final preferTechnical =
      editable || (document.technicalStyle && board.image == null);
  if (technical != null &&
      board.profile?.references.isNotEmpty != true &&
      knownTechnical != false &&
      preferTechnical) {
    final source = board.sourceScript ?? document.script;
    final generated = await technical.generate(
      model: model,
      title: board.title,
      brief: board.prompt,
      source: source,
      narration: board.narration ?? board.sourceScript ?? board.prompt,
      direction: revision,
      providedSource: providedMaterial ?? '$source\n$revision',
      canvas: canvas ?? ProjectSettings().size,
      active: sessions.active,
    );
    if (!sessions.active()) return;
    if (generated != null) {
      await onClassified?.call(id, true);
      if (!sessions.active()) return;
      await save(
        document.editBoard(
          id,
          (item) => item.copyWith(
            candidate: base64Encode(generated.preview),
            editableCandidate: generated.scene,
          ),
        ),
      );
      return;
    }
    if (editable) {
      throw const FormatException(
        'Technical layout cannot fall back to image lettering',
      );
    }
  }

  await onClassified?.call(id, false);
  if (!sessions.active()) return;
  // A technical-only scene does not require an image provider.
  if (technical != null && !resumeOnly && !await sessions.images.available()) {
    throw ReferenceImageFailure(ReferenceImageFailureCode.unavailable);
  }
  if (!sessions.active()) return;
  final target = board.candidate ?? board.image;
  await sessions.generate(
    subject: referenceBoardGenerationSubject(id),
    sourceKey: referenceGenerationSourceKey(document, board),
    intent: revision,
    resumeOnly: resumeOnly,
    startNew: startNew,
    deliver: (png) async {
      if (!sessions.active()) return;
      await save(
        document.editBoard(
          id,
          (item) => item.copyWith(
            candidate: base64Encode(png),
            independentCandidate: independent,
          ),
        ),
      );
    },
    profile: board.profile,
    model: model,
    reference: base64Decode(document.reference!),
    target: recompose || target == null ? null : base64Decode(target),
    prompt: referenceBoardPrompt(
      board,
      revision,
      independent: independent,
      recompose: recompose,
    ),
  );
}
