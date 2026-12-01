import 'dart:convert';

import '../../design_profiles/domain/profile_generation_snapshot.dart';
import '../domain/reference_document.dart';

String referenceGenerationSourceKey(
  ReferenceDocument doc,
  ReferenceBoard board, {
  ReferencePart? part,
}) => profileGenerationDigest(
  utf8.encode(
    jsonEncode({
      'boardId': board.id,
      'title': board.title,
      'prompt': board.prompt,
      'sourceScript': board.sourceScript,
      'narration': board.narration,
      'profile': board.profile?.artworkKey,
      'reference': board.profile?.references.isNotEmpty == true
          ? null
          : profileGenerationDigest(utf8.encode(doc.reference ?? '')),
      'image': profileGenerationDigest(
        utf8.encode(board.candidate ?? board.image ?? ''),
      ),
      'wholeSvg': board.wholeSvg,
      'approved': board.approved,
      'editable': board.editableScene?.toJson(),
      'editableCandidate': board.editableCandidate?.toJson(),
      if (part != null) 'part': part.toJson(),
    }),
  ),
);
String referenceBoardGenerationSubject(String id) => 'board:$id';
String referencePartGenerationSubject(String board, String part) =>
    'part:$board:$part';
